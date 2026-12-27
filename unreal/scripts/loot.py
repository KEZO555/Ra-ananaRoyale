# What lies on the ground; run by soldier.py (which gives it its names: O, V, SOL, material, write, make, ...), not alone.
#   BP_RaananaLoot   0 ammunition, 1 bandage, 2 armour, 3 two hand grenades
#   BP_RaananaGun    a weapon in a beam of light in the colour of its quality (Tier 0-4: grey, green, blue, purple, gold); stronger by 8 percent a step
#   BP_RaananaChest  E opens it: two better weapons, a bandage, armour, ammunition. Rich = supply drop: comes down under a parachute in the middle of each new circle, three weapons
#   BP_RaananaStash  about 7,100 places all over the city (data/loot-spots.json); puts things there when the player comes within 130 m and takes them away beyond 180 m
import json
KINDS = {0: '/Game/Weapons/Rifle/Meshes/SM_Rifle', 1: GUN['pistol'].get_path_name(), 2: GUN['sniper'].get_path_name(), 3: '/Game/Weapons/GrenadeLauncher/Meshes/SM_GrenadeLauncher', 4: GUN['smg'].get_path_name(), 5: GUN['shotgun'].get_path_name(), 7: GUN['lmg'].get_path_name(), 8: GUN['dmr'].get_path_name()}; KINDS[6] = KINDS[0]
CLASSES = {0: WR + 'Rifle.BP_ShooterWeapon_Rifle_C', 1: WR + 'Pistol.BP_ShooterWeapon_Pistol_C', 2: O + 'BP_RaananaWeapon_Sniper.BP_RaananaWeapon_Sniper_C', 3: WR + 'GrenadeLauncher.BP_ShooterWeapon_GrenadeLauncher_C', 4: O + 'BP_RaananaWeapon_Smg.BP_RaananaWeapon_Smg_C', 5: O + 'BP_RaananaWeapon_Shotgun.BP_RaananaWeapon_Shotgun_C', 7: O + 'BP_RaananaWeapon_Lmg.BP_RaananaWeapon_Lmg_C', 8: O + 'BP_RaananaWeapon_Dmr.BP_RaananaWeapon_Dmr_C'}; CLASSES[6] = CLASSES[0]
TIER = ((.75, .75, .72), (.18, .8, .16), (.08, .34, 1.0), (.55, .12, .95), (1.0, .55, .06))
full = lambda p: p if '.' in p.split('/')[-1] else p + '.' + p.split('/')[-1]
BEAM = material('M_Beam', 'float h = saturate((P.z - Floor) / 260.0); float a = pow(1 - h, 1.6) * smoothstep(.0, .22, h) * .16 + .22 * smoothstep(.03, 0, h); return float4(float3(Cr, Cg, Cb) * a * 3, a);', BM.BLEND_ADDITIVE, ('P', 'Floor', 'Cr', 'Cg', 'Cb'))
SDS = unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem); SLB = unreal.SubobjectDataBlueprintFunctionLibrary
def part(p, name, mesh, mat, profile):   # a second mesh under the root
    bp = unreal.load_asset(p); find = lambda: {str(SLB.get_variable_name(SLB.get_data(h))): h for h in SDS.k2_gather_subobject_data_for_blueprint(bp)}; hs = find()
    if name not in hs:
        a = unreal.AddNewSubobjectParams(); root = hs.get('StaticMeshComponent') or hs.get('StaticMeshComponent0') or list(hs.values())[1]; a.set_editor_property('parent_handle', root); a.set_editor_property('new_class', unreal.StaticMeshComponent); a.set_editor_property('blueprint_context', bp)
        h, why = SDS.add_new_subobject(a); SDS.rename_subobject(h, unreal.Text(name)); B.compile_blueprint(bp); hs = find(); log('RULES part %s %s of %s' % (name, why, list(hs)))
    c = SLB.get_object_for_blueprint(SLB.get_data(hs[name]), bp); c.set_static_mesh(mesh); mat and c.set_material(0, mat); c.set_collision_profile_name(profile); c.set_editor_property('generate_overlap_events', profile != 'NoCollision'); c.set_editor_property('cast_shadow', mat is None); c.set_editor_property('can_ever_affect_navigation', False); c.set_editor_property('mobility', unreal.ComponentMobility.MOVABLE); B.compile_blueprint(bp)
def root(p, mesh, scale, profile='NoCollision'):
    s = cdo(p).static_mesh_component; s.set_editor_property('mobility', unreal.ComponentMobility.MOVABLE); s.set_static_mesh(mesh); s.set_editor_property('relative_scale3d', P3(scale, scale, scale)); s.set_collision_profile_name(profile); s.set_editor_property('generate_overlap_events', profile != 'NoCollision'); s.set_editor_property('can_ever_affect_navigation', False)
CYL = unreal.load_asset('/Engine/BasicShapes/Cylinder'); LT = O + 'BP_RaananaLoot'; GP = O + 'BP_RaananaGun'; CP = O + 'BP_RaananaChest'; SP = O + 'BP_RaananaStash'; r, b, i = T('real'), T('bool'), T('int')
pick = lambda v, items, kind='': '(select `int` %s %s%s)' % (v, ' '.join(':`%d` %s' % (k, x) for k, x in enumerate(items)), ' :!type "%s"' % kind if kind else '')
FLOOR = '''(bind _at (`self.K2_GetActorLocation`))
  (bind (_ray _did) (`KismetSystemLibrary.LineTraceSingle` (+ _at (0 0 70)) (- _at (0 0 500)) "TraceTypeQuery1" false (`|MakeArray` self)))
  (bind (_bblockinghit _binitialoverlap _time _distance _location _impactpoint) (`GameplayStatics.BreakHitResult` _ray))
  (set `self.Floor` (select `bool` _did :`true` (.z _impactpoint) :`false` (.z _at)))'''
def beam(c, w, h): return '''(`SceneComponent.K2_SetWorldLocationAndRotation` (`self.Glow`) (`KismetMathLibrary.MakeVector` (.x _at) (.y _at) (+ (`self.Floor`) %d.0)) (`KismetMathLibrary.MakeRotator` 0.0 0.0 0.0) false false)
  (`SceneComponent.SetWorldScale3D` (`self.Glow`) (%s %s %s))
  (set `self.Look` (`PrimitiveComponent.CreateDynamicMaterialInstance` :`self` (`self.Glow`) :`ElementIndex` 0))
  (`MaterialInstanceDynamic.SetScalarParameterValue` (`self.Look`) "Floor" (`self.Floor`))
  %s''' % (h * 50, w, w, h, '\n  '.join('(`MaterialInstanceDynamic.SetScalarParameterValue` (`self.Look`) "%s" %s)' % (n, v) for n, v in zip(('Cr', 'Cg', 'Cb'), c)))
MID = ref(unreal.MaterialInstanceDynamic.static_class()); SPAWN = lambda c, at: '(`|SpawnActorFromClass` "%s.%s_C" (`KismetMathLibrary.MakeTransform` %s) "AlwaysSpawn")' % (c, c.split('/')[-1], at)
# --- supplies
make('BP_RaananaLoot', unreal.StaticMeshActor, (('Kind', i), ('Floor', r)))
write(LT, '''(event `Dress`
  (params (What :type Integer))
  (set `self.Kind` What)
  (bind _c (`self.StaticMeshComponent`))
  %s
  (`self.K2_SetActorLocation` (`KismetMathLibrary.MakeVector` (.x _at) (.y _at) (+ (`self.Floor`) (select `bool` (or (== What 1) (== What 3)) :`true` 8.0 :`false` 0.5))) false true)
  (if (== What 1)
    (`StaticMeshComponent.SetStaticMesh` _c "%s")
    (`PrimitiveComponent.SetMaterial` _c 0 "%s")
    (`self.SetActorScale3D` (0.36 0.28 0.16))
    (elif (== What 2)
      (`StaticMeshComponent.SetStaticMesh` _c "%s")
      (`self.SetActorScale3D` (0.9 0.9 0.9))
      (elif (== What 3)
        (`StaticMeshComponent.SetStaticMesh` _c "/Engine/BasicShapes/Sphere.Sphere")
        (`PrimitiveComponent.SetMaterial` _c 0 "%s")
        (`self.SetActorScale3D` (0.17 0.17 0.2))))))
(event `self.ReceiveActorBeginOverlap`
  (params (OtherActor))
  (bind (_me _ok) (cast `%s` OtherActor :!pure true))
  (if _ok (`%s.Take` _me (`self.Kind`)) (`self.K2_DestroyActor`)))
(event `self.ReceiveTick`
  (params (DeltaSeconds))
  ; far away it goes, like the weapon it lay beside; both are laid out again when the player returns
  (bind _p (`GameplayStatics.GetPlayerPawn` 0))
  (if (`KismetSystemLibrary.IsValid` _p) (if (> (`KismetMathLibrary.Vector_Distance` (`self.K2_GetActorLocation`) (`Actor.K2_GetActorLocation` _p)) 18000.0) (`self.K2_DestroyActor`))))''' % (FLOOR, '/Engine/BasicShapes/Cube.Cube', MED.get_path_name(), CRATE.get_path_name(), FRAGM.get_path_name(), SOL, SOL)); B.compile_blueprint(unreal.load_asset(LT)); root(LT, AMMO, 1.5, 'OverlapAllDynamic'); k = cdo(LT).get_editor_property('primary_actor_tick'); k.set_editor_property('start_with_tick_enabled', True); k.set_editor_property('tick_interval', 1.5); cdo(LT).set_editor_property('primary_actor_tick', k); done(LT)
# --- weapons
make('BP_RaananaGun', unreal.StaticMeshActor, (('Kind', i), ('Tier', i), ('Floor', r), ('Look', MID))); part(GP, 'Glow', CYL, BEAM, 'OverlapAllDynamic')
write(GP, '''(event `Dress`
  (params (What :type Integer) (Level :type Integer))
  (set `self.Kind` What) (set `self.Tier` (`KismetMathLibrary.Clamp` Level 0 4))
  %s
  (`StaticMeshComponent.SetStaticMesh` (`self.StaticMeshComponent`) %s)
  (`self.K2_SetActorLocationAndRotation` (`KismetMathLibrary.MakeVector` (.x _at) (.y _at) (+ (`self.Floor`) 22.0)) (`KismetMathLibrary.MakeRotator` 78.0 0.0 (`KismetMathLibrary.RandomFloatInRange` 0.0 360.0)) false true)
  %s)
(event `self.ReceiveActorBeginOverlap`
  (params (OtherActor))
  (bind (_me _ok) (cast `%s` OtherActor :!pure true))
  (if _ok (`%s.Take Gun` _me %s (`self.Tier`)) (`self.K2_DestroyActor`)))''' % (FLOOR, pick('What', ['"%s"' % full(KINDS[k]) for k in range(9)], 'StaticMesh Object Reference'), beam([pick('(`self.Tier`)', ['%.2f' % c[k] for c in TIER]) for k in range(3)], 1.1, 2.8), SOL, SOL,
    pick('(`self.Kind`)', ['"%s"' % CLASSES[k] for k in range(9)], WB + ' Class Reference'))); B.compile_blueprint(unreal.load_asset(GP)); root(GP, unreal.load_asset(KINDS[0]), 1.3); done(GP)
rnd = lambda n: '(`KismetMathLibrary.RandomInteger` %d)' % n
KIND = lambda v: __import__('functools').reduce(lambda e, q: '(select `bool` (< %s %d) :`true` %d :`false` %s)' % (v, q[0], q[1], e), ((96, 7), (87, 8), (77, 2), (67, 1), (54, 5), (40, 4), (22, 0)), '3')
LEVEL = lambda v: '(select `bool` (< %s 42) :`true` 0 :`false` (select `bool` (< %s 70) :`true` 1 :`false` (select `bool` (< %s 87) :`true` 2 :`false` (select `bool` (< %s 96) :`true` 3 :`false` 4))))' % ((v,) * 4)
# --- chests
make('BP_RaananaChest', unreal.StaticMeshActor, (('Rich', b), ('Fall', b), ('Ready', b), ('Age', r), ('Floor', r), ('Roll', i), ('Roll2', i), ('Look', MID)))
part(CP, 'Glow', CYL, BEAM, 'NoCollision'); CHUTE = next((x for x in (unreal.load_asset(p) for p in L.list_assets(O + 'Chute', recursive=True)) if isinstance(x, unreal.StaticMesh)), None); part(CP, 'Canopy', CHUTE, CHUTE.get_material(0), 'NoCollision')
LIGHT = beam(('1.0', '0.6', '0.08'), 1.5, 2.8)
write(CP, '''(event `Dress`
  (params (Supply :type Boolean))
  (set `self.Rich` Supply) (set `self.Fall` Supply)
  (`SceneComponent.SetVisibility` :`self` (`self.Canopy`) :`bNewVisibility` Supply)
  (`SceneComponent.K2_SetRelativeLocation` (`self.Canopy`) (0 0 40) false false)
  (if Supply (`self.SetActorScale3D` (1.7 1.7 1.7)))
  (`SceneComponent.SetVisibility` :`self` (`self.Glow`) :`bNewVisibility` (not Supply))
  (if (not Supply) (`self.Settle`)))
(event `Settle`
  %(floor)s
  (`self.K2_SetActorLocation` (`KismetMathLibrary.MakeVector` (.x _at) (.y _at) (+ (`self.Floor`) 0.5)) false true)
  (`SceneComponent.SetVisibility` :`self` (`self.Glow`) :`bNewVisibility` true)
  %(light)s
  (set `self.Fall` false) (set `self.Ready` true))
(event `Open`
  (if (`self.Ready`)
    (set `self.Ready` false)
    (bind (_rm _rmok) (cast `%(sol)s` (`GameplayStatics.GetPlayerPawn` 0) :!pure true)) (if _rmok (set `%(sol)s.Cash` _rm (+ (`%(sol)s.Cash` _rm) (select `bool` (`self.Rich`) :`true` %(rich)d :`false` %(cash)d))))
    (`GameplayStatics.PlaySound2D` %(snd)s 0.9)
    (bind _c (`self.K2_GetActorLocation`))
    (for _k (range (select `bool` (`self.Rich`) :`true` 3 :`false` 2))
      (set `self.Roll` %(r100)s) (set `self.Roll2` %(r100b)s)
      (bind _way (`KismetMathLibrary.GetForwardVector` (`KismetMathLibrary.MakeRotator` 0.0 0.0 (* 120.0 (`KismetMathLibrary.Conv_IntToDouble` _k)))))
      (bind _g %(gun)s)
      (`%(gp)s.Dress` _g %(kind)s (+ %(level)s (select `bool` (`self.Rich`) :`true` 2 :`false` 1))))
    (for _j (range 4)
      (bind _way2 (`KismetMathLibrary.GetForwardVector` (`KismetMathLibrary.MakeRotator` 0.0 0.0 (+ 45.0 (* 90.0 (`KismetMathLibrary.Conv_IntToDouble` _j))))))
      (bind _l %(loot)s)
      (`%(lt)s.Dress` _l _j))
    (`self.K2_DestroyActor`)))
(event `self.ReceiveTick`
  (params (DeltaSeconds))
  (set `self.Age` (+ (`self.Age`) DeltaSeconds))
  (if (`self.Fall`)
    (bind _here (`self.K2_GetActorLocation`))
    (bind (_down _landed) (`KismetSystemLibrary.LineTraceSingle` _here (- _here (`KismetMathLibrary.MakeVector` 0.0 0.0 (+ 60.0 (* 1500.0 DeltaSeconds)))) "TraceTypeQuery1" false (`|MakeArray` self)))
    (if (or _landed (> (`self.Age`) 90.0))
      (`SceneComponent.SetVisibility` :`self` (`self.Canopy`) :`bNewVisibility` false) (`self.Settle`)
      (else (`self.K2_SetActorLocation` (- _here (`KismetMathLibrary.MakeVector` 0.0 0.0 (* 700.0 DeltaSeconds))) false true))))
  (if (`self.Ready`)
    (bind (_me _ok) (cast `%(sol)s` (`GameplayStatics.GetPlayerPawn` 0) :!pure true))
    (if _ok
      (if (< (`KismetMathLibrary.Vector_Distance` (`self.K2_GetActorLocation`) (`Actor.K2_GetActorLocation` _me)) 260.0)
        (set `%(sol)s.ChestAt` _me %(now)s)
        (if (or (`PlayerController.WasInputKeyJustPressed` (`GameplayStatics.GetPlayerController` 0) "E") (`KismetStringLibrary.Contains` (`%(sol)s.Press` _me) "E;")) (`self.Open`))))))''' % dict(rich=3 * arms.CHEST, cash=arms.CHEST, floor=FLOOR, light=LIGHT, snd=snd('chest'), r100=rnd(100), r100b=rnd(100), gun=SPAWN(GP, '(+ (+ _c (* _way 115.0)) (0 0 40))'), loot=SPAWN(LT, '(+ (+ _c (* _way2 190.0)) (0 0 40))'), gp=GP, lt=LT, sol=SOL, now=NOW, kind=KIND('(`self.Roll`)'), level=LEVEL('(`self.Roll2`)')))
B.compile_blueprint(unreal.load_asset(CP)); root(CP, CRATE, 1.35); done(CP)
# --- all the places
ACT = ref(unreal.Actor.static_class()); arr = B.get_array_type
make('BP_RaananaStash', unreal.Actor, (('Spots', arr(VEC)), ('State', arr(i)), ('Outside', i), ('Things', arr(ACT)), ('At', i), ('Now', i), ('Roll', r), ('Best', r), ('BestAt', VEC), ('Near', VEC), ('NearD', r), ('Seed', r), ('Phase', i), ('Here', VEC), ('Spot', VEC), ('D', r), ('DropAt', r)))
H = lambda k: '(* 100.0 (`KismetMathLibrary.Fraction` (`KismetMathLibrary.Abs` (* 43758.5 (`KismetMathLibrary.Sin` (+ (`self.Seed`) (* %s (`KismetMathLibrary.Conv_IntToDouble` (+ (`self.At`) 1)))))))))' % k      # the same things lie there when the player comes back
FL = lambda x: '(`KismetMathLibrary.FTrunc` %s)' % x; ZN = O + 'BP_RaananaZone'
write(SP, '''(event `self.ReceiveBeginPlay`
  (set `self.Seed` (`KismetMathLibrary.RandomFloatInRange` 0.0 1000.0)) (set `self.DropAt` -99.0) (set `self.NearD` 999999.0) (set `self.Best` 999999.0)
  (`KismetArrayLibrary.Array_Resize` (`self.State`) (`KismetArrayLibrary.Array_Length` (`self.Spots`)))
  (`KismetArrayLibrary.Array_Resize` (`self.Things`) (`KismetArrayLibrary.Array_Length` (`self.Spots`))))
(event `Lay Out`
  ; one place: a weapon (with something beside it every second time), a chest, or supplies
  (if (< (`self.Roll`) 60.0)
    (bind _g %(gun)s) (`%(gp)s.Dress` _g %(kind)s %(level)s)
    (`KismetArrayLibrary.Array_Set` (`self.Things`) (`self.At`) _g true)
    (if (< %(h4)s 55.0) (bind _l %(loot)s) (`%(lt)s.Dress` _l (`KismetMathLibrary.Percent_IntInt` %(h2)s 4)))
    (elif (< (`self.Roll`) 74.0)
      (bind _c %(chest)s) (`%(cp)s.Dress` _c false) (`KismetArrayLibrary.Array_Set` (`self.Things`) (`self.At`) _c true)
      (else (bind _l2 %(loot2)s) (`%(lt)s.Dress` _l2 (`KismetMathLibrary.Percent_IntInt` %(h2)s 4)) (`KismetArrayLibrary.Array_Set` (`self.Things`) (`self.At`) _l2 true)))))
(event `self.ReceiveTick`
  (params (DeltaSeconds))
  (bind _p (`GameplayStatics.GetPlayerPawn` 0))
  (if (`KismetSystemLibrary.IsValid` _p)
    (set `self.Here` (`Actor.K2_GetActorLocation` _p))
    (for _n (range 360)
      (set `self.At` (+ (`self.At`) 1))
      (if (>= (`self.At`) (`KismetArrayLibrary.Array_Length` (`self.Spots`)))
        ; weapons that no place knows of: by the landing, out of a chest, from a dead bot
        (for _lying (`GameplayStatics.GetAllActorsOfClass` "%(gp)s.BP_RaananaGun_C")
          (bind _far (`KismetMathLibrary.Vector_Distance` (`Actor.K2_GetActorLocation` _lying) (`self.Here`)))
          (if (< _far (`self.Best`)) (set `self.Best` _far) (set `self.BestAt` (`Actor.K2_GetActorLocation` _lying))))
        (set `self.At` 0) (set `self.Near` (`self.BestAt`)) (set `self.NearD` (`self.Best`)) (set `self.Best` 999999.0))
      (set `self.Spot` (`|GetArrayItem` (`self.Spots`) (`self.At`)))
      (set `self.D` (`KismetMathLibrary.Vector_Distance` (`self.Spot`) (`self.Here`)))
      (set `self.Now` (`|GetArrayItem` (`self.State`) (`self.At`)))
      (if (or (< (`self.D`) 60000.0) (== (`self.Now`) 1))
        (set `self.Roll` %(h1)s)
        (if (>= (`self.At`) (`self.Outside`)) (if (> (`self.Roll`) 38.0) (set `self.Roll` 65.0)))
        (if (and (!= (`self.Now`) 2) (< (`self.Roll`) 74.0))
          (if (< (`self.D`) (`self.Best`)) (set `self.Best` (`self.D`)) (set `self.BestAt` (`self.Spot`))))
        (if (== (`self.Now`) 0)
          (if (< (`self.D`) 13000.0)
            (`KismetArrayLibrary.Array_Set` (`self.State`) (`self.At`) 1 true) (`self.Lay Out`))
          (elif (== (`self.Now`) 1)
            (if (not (`KismetSystemLibrary.IsValid` (`|GetArrayItem` (`self.Things`) (`self.At`))))
              (`KismetArrayLibrary.Array_Set` (`self.State`) (`self.At`) 2 true)
              (elif (> (`self.D`) 18000.0)
                (`Actor.K2_DestroyActor` (`|GetArrayItem` (`self.Things`) (`self.At`)))
                (`KismetArrayLibrary.Array_Set` (`self.State`) (`self.At`) 0 true)))))))
    ; a supply drop in the middle of every new circle
    (bind (_z _zok) (cast `%(z)s` (`GameplayStatics.GetActorOfClass` "%(z)s.BP_RaananaZone_C") :!pure true))
    (if _zok
      (if (> (`%(z)s.Phase` _z) (`self.Phase`))
        (set `self.Phase` (`%(z)s.Phase` _z))
        (if (< (`self.Phase`) 4)
          (set `self.DropAt` %(now)s)
          (bind _s %(supply)s) (`%(cp)s.Dress` _s true))))))''' % dict(gun=SPAWN(GP, '(+ (`self.Spot`) (0 0 40))'), loot=SPAWN(LT, '(+ (`self.Spot`) (70 30 40))'), loot2=SPAWN(LT, '(+ (`self.Spot`) (0 0 40))'), chest=SPAWN(CP, '(+ (`self.Spot`) (0 0 40))'), supply=SPAWN(CP, '(+ (`%s.C2` _z) (0 0 16000))' % ZN),
    kind=KIND(FL(H('7.13'))), level=LEVEL(FL(H('3.71'))), h1=H('12.9898'), h2=FL(H('5.77')), h4=H('9.31'), gp=GP, lt=LT, cp=CP, z=ZN, now=NOW))
B.compile_blueprint(unreal.load_asset(SP)); c = cdo(SP); spots = json.load(open(ROOT + '/data/loot-spots.json')); out_ = len(spots); spots += [[h['chest'][0] * 100, h['chest'][1] * 100, h['y'] * 100 + 5] for f_ in ('m', 'c', '0', '1', '2', '3') for h in json.load(open(ROOT + '/data/lobbies-%s.json' % f_)).values()]; c.set_editor_property('Outside', out_); c.set_editor_property('Spots', [P3(*q) for q in spots]); k = c.get_editor_property('primary_actor_tick'); k.set_editor_property('start_with_tick_enabled', True); c.set_editor_property('primary_actor_tick', k); done(SP); log('RULES %d places for loot' % len(spots))
