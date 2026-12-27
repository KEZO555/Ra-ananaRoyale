# Builds the shrinking zone; run by game_rules.py (not alone: the HUD and the game mode are written there).
#   /Game/Raanana/M_Zone            the see-through wall
#   /Game/Raanana/BP_RaananaZone    timing, position, damage (spawned by the game mode)
#   /Game/Raanana/BP_ZoneContext    where a bot looks for its next walk: around itself, or towards the next circle when it stands outside it
import unreal
O = '/Game/Raanana/'; V = '/Game/Variant_Shooter/Blueprints/'; L = unreal.EditorAssetLibrary; B = unreal.BlueprintEditorLibrary; mel = unreal.MaterialEditingLibrary
D = unreal.get_default_object(unreal.BlueprintDslToolset); log = unreal.log_warning
CENTRE = (-70600, -76900, 0); R = 350000.0                     # the middle of Raanana (city_frame.py); covers the whole city, corners included
RADII = [110000.0, 50000.0, 22000.0, 8000.0, 0.0]               # cm, after each step
WAIT = [135.0, 90.0, 50.0, 30.0, 20.0]; MOVE = [90.0, 100.0, 60.0, 35.0, 30.0]   # seconds; 10.7 minutes in all, 15 seconds of them the lobby
def make(name, parent):
    p = O + name
    return unreal.load_asset(p) if L.does_asset_exist(p) else B.create_blueprint_asset_with_parent(p, parent)
def write(name, dsl, scope='EventGraph'):
    r = D.call_method('Write', (O + name + '.' + name, dsl, scope)); log('ZONE write %s: %s' % (name, str(r)[-400:]))
pick = lambda values: '(select `int` (`self.Phase`) %s)' % ' '.join(':`%d` %s' % (i, v) for i, v in enumerate(values))
# --- wall material
if not L.does_asset_exist(O + 'M_Zone'):
    m = unreal.AssetToolsHelpers.get_asset_tools().create_asset('M_Zone', O[:-1], unreal.Material, unreal.MaterialFactoryNew())
else: m = unreal.load_asset(O + 'M_Zone'); mel.delete_all_material_expressions(m)
m.set_editor_property('blend_mode', unreal.BlendMode.BLEND_TRANSLUCENT); m.set_editor_property('shading_model', unreal.MaterialShadingModel.MSM_UNLIT); m.set_editor_property('two_sided', True)
wp = mel.create_material_expression(m, unreal.MaterialExpressionWorldPosition); tm = mel.create_material_expression(m, unreal.MaterialExpressionTime)
c = mel.create_material_expression(m, unreal.MaterialExpressionCustom)
c.set_editor_property('output_type', unreal.CustomMaterialOutputType.CMOT_FLOAT4)
ins = []
for n in ('P', 'T'): i = unreal.CustomInput(); i.set_editor_property('input_name', n); ins.append(i)
c.set_editor_property('inputs', ins)
c.set_editor_property('code', '''struct N { float h(float3 p){ return frac(sin(dot(p, float3(127.1, 311.7, 74.7))) * 43758.5); }
  float n(float3 p){ float3 i = floor(p), f = frac(p); f = f*f*(3-2*f); float2 o = float2(0,1);
    return lerp(lerp(lerp(h(i),h(i+o.yxx),f.x),lerp(h(i+o.xyx),h(i+o.yyx),f.x),f.y),lerp(lerp(h(i+o.xxy),h(i+o.yxy),f.x),lerp(h(i+o.xyy),h(i+o.yyy),f.x),f.y),f.z); } } q;
float3 w = P / 100.0; float s = q.n(float3(w.xy * .12, w.z * .09 - T * .5)) * .6 + q.n(float3(w.xy * .5, w.z * .3 - T * 1.1)) * .4;
float a = (.14 + .5 * s * s) * smoothstep(75., 10., w.z);
return float4(lerp(float3(.05,.22,.01), float3(.42,.75,.05), s), saturate(a * 1.15));''')
mel.connect_material_expressions(wp, '', c, 'P'); mel.connect_material_expressions(tm, '', c, 'T')
for prop, chans in ((unreal.MaterialProperty.MP_EMISSIVE_COLOR, 'rgb'), (unreal.MaterialProperty.MP_OPACITY, 'a')):
    k = mel.create_material_expression(m, unreal.MaterialExpressionComponentMask)
    for ch in 'rgba': k.set_editor_property(ch, ch in chans)
    mel.connect_material_expressions(c, '', k, ''); mel.connect_material_property(k, '', prop)
mel.recompile_material(m); L.save_loaded_asset(m)
# --- the zone itself
z = make('BP_RaananaZone', unreal.StaticMeshActor); have = [str(x).split('.')[-1] for x in B.list_member_variable_names(z)]
real, vec = B.get_basic_type_by_name('real'), B.get_struct_type(unreal.Vector.static_struct())
for n, t in (('Phase', B.get_basic_type_by_name('int')), ('Moving', B.get_basic_type_by_name('bool')), ('Left', real), ('Dur', real), ('R', real), ('R0', real), ('R2', real), ('C', vec), ('C0', vec), ('C2', vec)):
    if n not in have: B.add_member_variable(z, n, t)
for n in ('Phase', 'Left'): B.set_blueprint_variable_instance_editable(z, n, True)      # the tests set them
B.compile_blueprint(z)
BOTS = '(`GameplayStatics.GetAllActorsOfClass` "%sAI/BP_ShooterNPC.BP_ShooterNPC_C")' % V
write('BP_RaananaZone', '''(event `Next Circle`
  (set `self.C0` (`self.C`)) (set `self.R0` (`self.R`)) (set `self.C2` (`self.C`))
  (if (< (`self.Phase`) %(n)d)
    (set `self.R2` %(radii)s) (set `self.Left` %(wait)s) (set `self.Moving` false)
    (if (== (`self.Phase`) 0)
      ; First circle: a walkable place in the built-up part, so that the circle is full of streets and not of fields
      (for _i (range 8)
        (set `self.C0` (`KismetMathLibrary.MakeVector` (`KismetMathLibrary.RandomFloatInRange` -170000.0 40000.0) (`KismetMathLibrary.RandomFloatInRange` -90000.0 10000.0) 0.0))
        (bind (_p0 _ok0) (`NavigationSystemV1.K2_ProjectPointToNavigation` (`self.C0`) :`QueryExtent` (2000 2000 8000)))
        (if _ok0 (set `self.C2` _p0)))
      (set `self.C0` (`self.C`))
      (else
        ; anywhere inside the present circle where one can walk (Unreal's own "random reachable point" stays close to the middle on a map this size)
        (for _j (range 8)
          (set `self.C0` (+ (`self.C`) (* (`KismetMathLibrary.GetForwardVector` (`KismetMathLibrary.MakeRotator` 0.0 0.0 (`KismetMathLibrary.RandomFloatInRange` 0.0 360.0))) (* (* 0.9 (- (`self.R`) (`self.R2`))) (`KismetMathLibrary.Sqrt` (`KismetMathLibrary.RandomFloat`))))))
          (bind (_p _ok) (`NavigationSystemV1.K2_ProjectPointToNavigation` (`self.C0`) :`QueryExtent` (2000 2000 8000)))
          (if _ok (set `self.C2` _p)))
        (set `self.C0` (`self.C`))))))
(event `Hurt`
  (bind _me (`GameplayStatics.GetPlayerPawn` 0))
  (`/Engine/EditorBlueprintResources/StandardMacros.IsValid` _me
    (:`Is Valid`
      (if (> (`KismetMathLibrary.Vector_Distance2D` (`Actor.K2_GetActorLocation` _me) (`self.C`)) (- (`self.R`) 1.0))
        (`GameplayStatics.ApplyDamage` _me (* 1.0 (+ 2.0 (* 2.5 (`KismetMathLibrary.Conv_IntToDouble` (`self.Phase`))))) null self null))))
  (bind _all %(bots)s)
  (for _bot _all
    ; more than 150 m from the player a bot is updated 10 times a second instead of every frame
    (bind _slow (select `bool` (> (`KismetMathLibrary.Vector_Distance2D` (`Actor.K2_GetActorLocation` _bot) (`Actor.K2_GetActorLocation` (`GameplayStatics.GetPlayerPawn` 0))) 15000.0) :`true` 0.1 :`false` 0.0))
    (`Actor.SetActorTickInterval` _bot _slow)
    (bind _parts (`Actor.K2_GetComponentsByClass` _bot "/Script/Engine.ActorComponent"))
    (for _part _parts (`ActorComponent.SetComponentTickInterval` _part _slow))
    ; they stroll at 3 m/s; one that is outside the next circle runs
    (bind (_ch _chok) (cast `Character` _bot :!pure true))
    (if (and _chok (> (`KismetMathLibrary.Vector_Distance2D` (`Actor.K2_GetActorLocation` _bot) (`self.C2`)) (* 0.8 (`self.R2`))))
      (set `CharacterMovementComponent.MaxWalkSpeed` (`Character.CharacterMovement` _ch) 600.0))
    (if (> (`KismetMathLibrary.Vector_Distance2D` (`Actor.K2_GetActorLocation` _bot) (`self.C`)) (- (`self.R`) 1.0))
      (`GameplayStatics.ApplyDamage` _bot (+ 2.0 (* 2.5 (`KismetMathLibrary.Conv_IntToDouble` (`self.Phase`)))) null self null))))
(event `self.ReceiveBeginPlay`
  (set `self.C` %(centre)s) (set `self.R` %(r)s) (set `self.Phase` 0)
  (`self.Next Circle`)
  (`KismetSystemLibrary.K2_SetTimerDelegate` (delegate `Hurt`) 1.0 true))
(event `self.ReceiveTick`
  (params (DeltaSeconds))
  (if (< (`self.Phase`) %(n)d)
    (set `self.Left` (- (`self.Left`) DeltaSeconds))
    (if (`self.Moving`)
      (bind _k (`KismetMathLibrary.FClamp` (- 1.0 (/ (`self.Left`) (`self.Dur`))) 0.0 1.0))
      (set `self.C` (`KismetMathLibrary.VLerp` (`self.C0`) (`self.C2`) _k))
      (set `self.R` (`KismetMathLibrary.Lerp` (`self.R0`) (`self.R2`) _k))
      (if (<= (`self.Left`) 0.0)
        (set `self.Phase` (+ (`self.Phase`) 1)) (set `self.Moving` false) (`self.Next Circle`))
      (elif (<= (`self.Left`) 0.0)
        (set `self.Moving` true) (set `self.Dur` %(move)s) (set `self.Left` (`self.Dur`)))))
  ; The wall: the engine's cylinder is 1 m wide and high
  (bind _w (`KismetMathLibrary.FMax` 0.1 (/ (`self.R`) 50.0)))
  (`self.K2_SetActorLocation` (+ (`self.C`) (0 0 3000)) false false)
  (`self.SetActorScale3D` (`KismetMathLibrary.MakeVector` _w _w 130.0)))''' % dict(n=len(RADII), radii=pick(RADII), wait=pick(WAIT), move=pick(MOVE), bots=BOTS, centre='(%d %d %d)' % CENTRE, r=R))
log('ZONE compiled %s' % B.compile_blueprint(z))
cdo = unreal.get_default_object(L.load_blueprint_class(O + 'BP_RaananaZone')); s = cdo.static_mesh_component
s.set_editor_property('mobility', unreal.ComponentMobility.MOVABLE); s.set_static_mesh(unreal.load_asset('/Engine/BasicShapes/Cylinder')); s.set_material(0, m)
s.set_collision_profile_name('NoCollision'); s.set_editor_property('cast_shadow', False); s.set_editor_property('can_ever_affect_navigation', False); L.save_asset(O + 'BP_RaananaZone', False)
# --- bots head for the next circle
x = make('BP_ZoneContext', unreal.EnvQueryContext_BlueprintBase)
if 'ProvideSingleLocation' not in [str(g).split('.')[-1] for g in B.list_graph_names(x)]: log('ZONE override %s' % B.add_function_override(x, 'ProvideSingleLocation'))
write('BP_ZoneContext', '''(fn `ProvideSingleLocation`
  (bind _q (`Actor.K2_GetActorLocation` QuerierActor))
  (bind (_z _ok) (cast `%sBP_RaananaZone` (`GameplayStatics.GetActorOfClass` "%sBP_RaananaZone.BP_RaananaZone_C") :!pure true))
  (if _ok
    (bind _d (`KismetMathLibrary.Vector_Distance2D` _q (`%sBP_RaananaZone.C2` _z)))
    (if (> _d (* 0.8 (`%sBP_RaananaZone.R2` _z)))
      ; 40 to 90 m towards the next circle (8 to 30 m was too slow for circles of this size), a little to the side each time so that a building in the way is walked around
      (bind _yaw (.yaw (`KismetMathLibrary.FindLookAtRotation` _q (`%sBP_RaananaZone.C2` _z))))
      (bind _f (`KismetMathLibrary.GetForwardVector` (`KismetMathLibrary.MakeRotator` 0.0 0.0 (+ _yaw (`KismetMathLibrary.RandomFloatInRange` -35.0 35.0)))))
      (return (+ _q (* _f (`KismetMathLibrary.FMin` _d (`KismetMathLibrary.RandomFloatInRange` 4000.0 9000.0)))))))
  (return _q))''' % ((O,) * 5), 'ProvideSingleLocation')
log('ZONE context compiled %s' % B.compile_blueprint(x)); L.save_asset(O + 'BP_ZoneContext', False)
p = V + 'AI/EQS/EQS_FindRoamLocation'; q = L.load_asset(p); k = 0
for g in unreal.ObjectIterator(unreal.EnvQueryGenerator_SimpleGrid):
    if 'EQS_FindRoamLocation' in g.get_path_name(): g.set_editor_property('generate_around', L.load_blueprint_class(O + 'BP_ZoneContext')); k += 1
q.modify(); log('ZONE roam grids %d, saved %s' % (k, L.save_asset(p, False)))
