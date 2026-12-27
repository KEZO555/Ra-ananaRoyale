# The jump at the start of a match; run by game_rules.py after soldier.py.
#   Before it a lobby of 15 seconds: the big map with the flight line, where the player marks a landing place (Space = take off now).
#   BP_RaananaChute   one parachute over one bot: brings it down at 9 m/s and disappears when it lands
#   BP_RaananaDrop    the player: Stage 0 flies over the city in a straight line (Space = jump), 1 free fall (Space = parachute, opens by itself 75 m up),
#                     2 under the parachute, 3 landed. WASD steers. Lifts every bot into the air under its own parachute when the match begins.
import os, unreal
O = '/Game/Raanana/'; V = '/Game/Variant_Shooter/Blueprints/'; L = unreal.EditorAssetLibrary; B = unreal.BlueprintEditorLibrary; log = unreal.log_warning
D = unreal.get_default_object(unreal.BlueprintDslToolset); ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
HEIGHT = 28000; PLANE = 7000.0; HALF = 160000.0; FALL = 3800.0; GLIDE = 700.0     # cm and cm/s; HALF = half the flight line, which passes over the first circle
t = unreal.AssetImportTask()
for k, v in (('filename', os.path.join(ROOT, 'unreal', 'chute.glb')), ('destination_path', O + 'Chute'), ('automated', True), ('replace_existing', True), ('save', True)): t.set_editor_property(k, v)
if not L.does_directory_exist(O + 'Chute'): unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])   # to import it again delete the folder, then run nanite_usage.py
mesh = next(x for x in (unreal.load_asset(p) for p in L.list_assets(O + 'Chute', recursive=True)) if isinstance(x, unreal.StaticMesh))
ns = mesh.get_editor_property('nanite_settings'); ns.enabled = False; mesh.set_editor_property('nanite_settings', ns); L.save_loaded_asset(mesh)   # 350 triangles need no Nanite
def make(name, parent, members):
    p = O + name; z = unreal.load_asset(p) if L.does_asset_exist(p) else B.create_blueprint_asset_with_parent(p, parent); have = [str(x).split('.')[-1] for x in B.list_member_variable_names(z)]
    for n, t in members:
        if n not in have: B.add_member_variable(z, n, t)
    B.compile_blueprint(z); return z
def write(name, dsl): log('ZONE write %s: %s' % (name, str(D.call_method('Write', (O + name + '.' + name, dsl, 'EventGraph')))[-500:]))
def finish(name, z):
    log('ZONE %s compiled %s' % (name, B.compile_blueprint(z))); s = unreal.get_default_object(L.load_blueprint_class(O + name)).static_mesh_component
    s.set_editor_property('mobility', unreal.ComponentMobility.MOVABLE); s.set_static_mesh(mesh); s.set_collision_profile_name('NoCollision'); s.set_editor_property('can_ever_affect_navigation', False); L.save_asset(O + name, False)
T = B.get_basic_type_by_name; vec = B.get_struct_type(unreal.Vector.static_struct()); CHAR = B.get_object_reference_type(unreal.Character.static_class())
import sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from city_frame import CX, CZ, HX, HZ
c = make('BP_RaananaChute', unreal.StaticMeshActor, (('Rider', CHAR), ('Age', T('real'))))
write('BP_RaananaChute', '''(event `self.ReceiveTick`
  (params (DeltaSeconds))
  (set `self.Age` (+ (`self.Age`) DeltaSeconds))
  (`/Engine/EditorBlueprintResources/StandardMacros.IsValid` (`self.Rider`)
    (:`Is Valid`
      (bind _m (`Character.CharacterMovement` (`self.Rider`)))
      (`self.K2_SetActorLocation` (`Actor.K2_GetActorLocation` (`self.Rider`)) false false)
      (if (or (`NavMovementComponent.IsFalling` _m) (< (`self.Age`) 0.5))
        (set `MovementComponent.Velocity` _m (0 0 -900))
        (else (`self.K2_DestroyActor`))))
    (:`Is Not Valid` (`self.K2_DestroyActor`))))''')
finish('BP_RaananaChute', c)
d = make('BP_RaananaDrop', unreal.StaticMeshActor, (('Stage', T('int')), ('Age', T('real')), ('High', T('real')), ('From', vec), ('Way', vec), ('Move', vec), ('Pick', vec), ('Wait', T('real'))))
write('BP_RaananaDrop', '''(event `self.ReceiveBeginPlay`
  (set `self.Way` (`KismetMathLibrary.GetForwardVector` (`KismetMathLibrary.MakeRotator` 0.0 0.0 (`KismetMathLibrary.RandomFloatInRange` 0.0 360.0))))
  (bind (_z _zok) (cast `%(o)sBP_RaananaZone` (`GameplayStatics.GetActorOfClass` "%(o)sBP_RaananaZone.BP_RaananaZone_C") :!pure true))
  (set `self.Pick` (`%(o)sBP_RaananaZone.C2` _z))
  (set `self.From` (+ (* (`self.Way`) -%(half)s) (`KismetMathLibrary.MakeVector` (+ (.x (`self.Pick`)) (`KismetMathLibrary.RandomFloatInRange` -50000.0 50000.0)) (+ (.y (`self.Pick`)) (`KismetMathLibrary.RandomFloatInRange` -50000.0 50000.0)) %(height)d.0)))
  (`self.SetActorHiddenInGame` true) (set `self.Wait` 25.0)
  (bind _all (`GameplayStatics.GetAllActorsOfClass` "%(v)sAI/BP_ShooterNPC.BP_ShooterNPC_C"))
  (bind (_stash _sok) (cast `%(o)sBP_RaananaStash` (`GameplayStatics.GetActorOfClass` "%(o)sBP_RaananaStash.BP_RaananaStash_C") :!pure true))
  (for _b _all
    (bind (_bot _ok) (cast `Character` _b :!pure true))
    (if _ok
      ; most bots choose to land inside the first circle, next to a weapon
      (for _i (range 40)
        (if (> (`KismetMathLibrary.Vector_Distance2D` (`Actor.K2_GetActorLocation` _bot) (`%(o)sBP_RaananaZone.C2` _z)) (`%(o)sBP_RaananaZone.R2` _z))
          (set `self.Pick` (`|GetArrayItem` (`%(o)sBP_RaananaStash.Spots` _stash) (`KismetMathLibrary.RandomInteger` (`%(o)sBP_RaananaStash.Outside` _stash))))
          (`Actor.K2_SetActorLocation` _bot (+ (`self.Pick`) (`KismetMathLibrary.MakeVector` (`KismetMathLibrary.RandomFloatInRange` -300.0 300.0) (`KismetMathLibrary.RandomFloatInRange` -300.0 300.0) 110.0)) false true)))
      (`Actor.K2_SetActorLocation` _bot (+ (`Actor.K2_GetActorLocation` _bot) (`KismetMathLibrary.MakeVector` 0.0 0.0 (`KismetMathLibrary.RandomFloatInRange` 20000.0 42000.0))) false true)
      (bind _bm (`Character.CharacterMovement` _bot))
      (`CharacterMovementComponent.SetMovementMode` :`self` _bm :`NewMovementMode` "MOVE_Falling")
      (bind _c (`|SpawnActorFromClass` "%(o)sBP_RaananaChute.BP_RaananaChute_C" (`Actor.GetTransform` _bot) "AlwaysSpawn"))
      (set `%(o)sBP_RaananaChute.Rider` _c _bot))))
(event `self.ReceiveTick`
  (params (DeltaSeconds))
  (bind (_me _ok) (cast `Character` (`GameplayStatics.GetPlayerPawn` 0) :!pure true))
  (bind (_sol _solok) (cast `%(o)sBP_RaananaSoldier` _me :!pure true))
  (if (and _solok (> (`self.Wait`) 0.0))
    ; the lobby
    (if (== (`self.Age`) 0.0) (`%(o)sBP_RaananaSoldier.Show Map` _sol true))
    (set `%(o)sBP_RaananaSoldier.Lob` _sol true)
    (set `self.Age` 0.0001)
    (set `self.Wait` (- (`self.Wait`) DeltaSeconds))
    (`CharacterMovementComponent.SetMovementMode` :`self` (`Character.CharacterMovement` _me) :`NewMovementMode` "MOVE_Falling")
    (set `MovementComponent.Velocity` (`Character.CharacterMovement` _me) (0 0 0))
    (`Actor.K2_SetActorLocation` _me (`self.From`) false true)
    (if (or (<= (`self.Wait`) 0.0) (or (`PlayerController.WasInputKeyJustPressed` (`GameplayStatics.GetPlayerController` 0) "SpaceBar") (`KismetStringLibrary.Contains` (`%(o)sBP_RaananaSoldier.Press` _sol) "SpaceBar;")))
      (set `self.Wait` 0.0) (set `self.Age` 0.0) (set `%(o)sBP_RaananaSoldier.Lob` _sol false) (`%(o)sBP_RaananaSoldier.Show Map` _sol false)))
  (if (and _ok (and (<= (`self.Wait`) 0.0) (< (`self.Stage`) 3)))
    (set `self.Age` (+ (`self.Age`) DeltaSeconds))
    (bind _pc (`GameplayStatics.GetPlayerController` 0))
    (bind _space (and (`PlayerController.WasInputKeyJustPressed` _pc "SpaceBar") (> (`self.Age`) 0.6)))
    (bind _m (`Character.CharacterMovement` _me))
    ; the haze is made for the street: thinner from high up, back to normal (mood.py) near the ground
    (bind (_fog _fok) (cast `ExponentialHeightFog` (`GameplayStatics.GetActorOfClass` "/Script/Engine.ExponentialHeightFog") :!pure true))
    (if _fok (`ExponentialHeightFogComponent.SetFogDensity` :`self` (`ExponentialHeightFog.Component` _fog) :`Value` (`KismetMathLibrary.MapRangeClamped` (.z (`Actor.K2_GetActorLocation` _me)) 2500.0 16000.0 0.035 0.007)))
    (if (== (`self.Stage`) 0)
      (if (< (- (`self.Age`) DeltaSeconds) 0.01) (`Controller.SetControlRotation` _pc (`KismetMathLibrary.MakeRotator` 0.0 -25.0 (.yaw (`KismetMathLibrary.Conv_VectorToRotator` (`self.Way`))))))
      (`CharacterMovementComponent.SetMovementMode` :`self` _m :`NewMovementMode` "MOVE_Falling")
      (`Actor.K2_SetActorLocation` _me (+ (`self.From`) (* (`self.Way`) (* %(plane)s (`self.Age`)))) false true)
      (set `MovementComponent.Velocity` _m (0 0 0))
      (if (or _space (> (* %(plane)s (`self.Age`)) (* 1.35 %(half)s)))
        (set `self.Move` (* (`self.Way`) 2500.0)) (set `self.Stage` 1) (set `self.Age` 0.0))
      (else
        (bind _here (`Actor.K2_GetActorLocation` _me))
        (bind _in (`Pawn.GetLastMovementInputVector` _me))
        ; at the end of the map the wind carries the player back in
        (bind _home (`KismetMathLibrary.MakeVector` (select `bool` (> (`KismetMathLibrary.Abs` (- (.x _here) %(cx)s)) %(hx)s) :`true` (* -1.5 (`KismetMathLibrary.SignOfFloat` (- (.x _here) %(cx)s))) :`false` 0.0) (select `bool` (> (`KismetMathLibrary.Abs` (- (.y _here) %(cz)s)) %(hz)s) :`true` (* -1.5 (`KismetMathLibrary.SignOfFloat` (- (.y _here) %(cz)s))) :`false` 0.0) 0.0))
        (set `self.Move` (`KismetMathLibrary.VInterpTo` (`self.Move`) (* (+ _in _home) (select `bool` (== (`self.Stage`) 1) :`true` 2800.0 :`false` 1300.0)) DeltaSeconds 1.5))
        (bind _hit (`KismetSystemLibrary.LineTraceSingle` (- _here (0 0 120)) (- _here (0 0 60000))))
        (bind (_blocked _i _t _dist) (`GameplayStatics.BreakHitResult` _hit))
        (set `self.High` (select `bool` _blocked :`true` _dist :`false` 60000.0))
        (set `MovementComponent.Velocity` _m (`KismetMathLibrary.MakeVector` (.x (`self.Move`)) (.y (`self.Move`)) (select `bool` (== (`self.Stage`) 1) :`true` (* -1.0 (`KismetMathLibrary.FMin` %(fall)s (+ 300.0 (* 1200.0 (`self.Age`))))) :`false` -%(glide)s)))
        (if (and (== (`self.Stage`) 1) (or _space (< (`self.High`) 7500.0)))
          (set `self.Stage` 2) (set `self.Age` 0.0) (`self.SetActorHiddenInGame` false)
          (elif (and (not (`NavMovementComponent.IsFalling` _m)) (> (`self.Age`) 0.3))
            (set `self.Stage` 3) (`self.SetActorHiddenInGame` true)
            ; there is always a weapon within a few steps of the landing, on a roof too, and a chest close by
            (for _j (range 3)
              (bind (_spot _found) (`NavigationSystemV1.K2_GetRandomReachablePointInRadius` _here :`Radius` 1300.0))
              (set `self.Pick` (select `bool` (and _found (> _j 0)) :`true` _spot :`false` (+ _here (* (`KismetMathLibrary.GetForwardVector` (`Actor.K2_GetActorRotation` _me)) 320.0))))
              (if (== _j 1)
                (bind _box (`|SpawnActorFromClass` "%(o)sBP_RaananaChest.BP_RaananaChest_C" (`KismetMathLibrary.MakeTransform` (+ (`self.Pick`) (0 0 40))) "AlwaysSpawn")) (`%(o)sBP_RaananaChest.Dress` _box false)
                (else (bind _gun (`|SpawnActorFromClass` "%(o)sBP_RaananaGun.BP_RaananaGun_C" (`KismetMathLibrary.MakeTransform` (+ (`self.Pick`) (0 0 40))) "AlwaysSpawn")) (`%(o)sBP_RaananaGun.Dress` _gun (select `bool` (and _solok (== _j 0)) :`true` (`%(o)sBP_RaananaSoldier.Gun` _sol) :`false` (select `int` (`KismetMathLibrary.RandomInteger` 3) :`0` 0 :`1` 4 :`2` 5)) 0))))))
        ; above the eyes: the lines meet over the head
        (`self.K2_SetActorLocation` (+ _here (0 0 170)) false false)))))''' % dict(half=HALF, height=HEIGHT, plane=PLANE, fall=FALL, glide=GLIDE, cx=CX * 100, cz=CZ * 100, hx=HX * 100, hz=HZ * 100, v=V, o=O))
finish('BP_RaananaDrop', d)
# The player may land on a roof: the jump must clear a parapet of 0.95 m
p = V + 'BP_ShooterCharacter'; m = unreal.get_default_object(L.load_blueprint_class(p)).get_editor_property('character_movement'); was = (m.jump_z_velocity, m.gravity_scale, m.max_walk_speed)
if m.jump_z_velocity ** 2 / (1960 * m.gravity_scale) < 130: m.set_editor_property('jump_z_velocity', (1960 * m.gravity_scale * 140) ** .5); L.save_asset(p, False)
b = unreal.get_default_object(L.load_blueprint_class(V + 'AI/BP_ShooterNPC')).get_editor_property('character_movement')
log('ZONE jump speed, gravity, walk %s -> %s; bots walk %s' % (was, m.jump_z_velocity, b.max_walk_speed))
