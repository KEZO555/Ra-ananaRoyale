# The shooter itself; run by game_rules.py after drop.py (needs a renderer: it compiles materials).
#   weapons    real ammunition, damage, recoil and spread per weapon; a pistol and a scoped rifle made from Poly Haven models (tools/guns.py); muzzle flash, sound, dust
#   BP_RaananaSoldier  the player (child of Epic's BP_ShooterCharacter): sprint, crouch, aim down the sights, recoil, reload, armour, bandages, footsteps
#   BP_RaananaLoot     things on the ground: weapons, chests and supplies on the ground: loot.py
#   bots               100 health, a head shot counts double, they see and fight each other as well as the player
import json, os, unreal
O = '/Game/Raanana/'; V = '/Game/Variant_Shooter/Blueprints/'; WR = V + 'Pickups/Weapons/BP_ShooterWeapon_'; L = unreal.EditorAssetLibrary; B = unreal.BlueprintEditorLibrary; mel = unreal.MaterialEditingLibrary; log = unreal.log_warning
D = unreal.get_default_object(unreal.BlueprintDslToolset); ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')); AT = unreal.AssetToolsHelpers.get_asset_tools()
import sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); from city_frame import CX, CZ, HALF
T = B.get_basic_type_by_name; VEC = B.get_struct_type(unreal.Vector.static_struct()); ref = lambda c: B.get_object_reference_type(c); cls = L.load_blueprint_class; cdo = lambda p: unreal.get_default_object(cls(p))
WB = V + 'Pickups/BP_ShooterWeaponBase'; CH = V + 'BP_ShooterCharacter'; NPC = V + 'AI/BP_ShooterNPC'; PB = V + 'Pickups/Projectiles/BP_ShooterProjectileBase'; HOLD = V + 'Pickups/BPI_WeaponHolder'; SOL = O + 'BP_RaananaSoldier'
MAC = '`/Engine/EditorBlueprintResources/StandardMacros.IsValid`'; NOW = '(`KismetSystemLibrary.GetGameTimeInSeconds`)'
def members(p, items):
    z = unreal.load_asset(p); have = [str(x).split('.')[-1] for x in B.list_member_variable_names(z)]
    for n, t in items:
        if n not in have: B.add_member_variable(z, n, t)
    B.compile_blueprint(z); return z
def make(name, parent, items): 
    p = O + name
    if not L.does_asset_exist(p): B.create_blueprint_asset_with_parent(p, parent)
    return members(p, items)
def write(p, dsl, scope='EventGraph'):
    try: r = str(D.call_method('Write', (p + '.' + p.split('/')[-1], dsl, scope)))
    except Exception as e: r = 'FAILED ' + str(e).replace('\n', ' | ')
    log('RULES write %s %s: %s' % (p.split('/')[-1], scope, r[:1800] if 'FAILED' in r or '[' in r[:60] else 'ok')); return r
def done(p): log('RULES %s compiled %s saved %s' % (p.split('/')[-1], B.compile_blueprint(unreal.load_asset(p)), L.save_asset(p, False)))
def bring(src, dest, name=None):
    t = unreal.AssetImportTask()
    for k, v in (('filename', os.path.join(ROOT, src)), ('destination_path', dest), ('automated', True), ('replace_existing', True), ('save', True)): t.set_editor_property(k, v)
    if name: t.set_editor_property('destination_name', name)
    AT.import_asset_tasks([t])
# --- sounds: heard further for shots than for the rest
SFX = O + 'Sfx/'
for f in sorted(os.listdir(ROOT + '/source-assets/sfx')):
    if not L.does_asset_exist(SFX + f[:-4]): bring('source-assets/sfx/' + f, SFX[:-1])
for n, near, far in (('A_Shot', 1500, 40000), ('A_Near', 300, 3000)):
    a = unreal.load_asset(SFX + n) if L.does_asset_exist(SFX + n) else AT.create_asset(n, SFX[:-1], unreal.SoundAttenuation, unreal.SoundAttenuationFactory())
    s = a.get_editor_property('attenuation'); s.set_editor_property('attenuation_shape_extents', unreal.Vector(near, 0, 0)); s.set_editor_property('falloff_distance', far)
    s.set_editor_property('distance_algorithm', unreal.AttenuationDistanceModel.NATURAL_SOUND); s.set_editor_property('attenuate_with_lpf', True); s.set_editor_property('lpf_radius_min', near * 2.0); s.set_editor_property('lpf_radius_max', far); a.set_editor_property('attenuation', s); L.save_loaded_asset(a)
snd = lambda n: '"%s%s.%s"' % (SFX, n, n); flat = lambda n, v=1.0: '(`GameplayStatics.PlaySound2D` %s %.2f)' % (snd(n), v)
# --- meshes
def mesh(folder, src):
    if not L.does_directory_exist(O + folder): bring(src, O + folder)
    m = next(x for x in (unreal.load_asset(p) for p in L.list_assets(O + folder, recursive=True)) if isinstance(x, unreal.StaticMesh)); ns = m.get_editor_property('nanite_settings')
    if ns.enabled: ns.enabled = False; m.set_editor_property('nanite_settings', ns); L.save_loaded_asset(m)
    return m
GUN = {k: mesh('Gun_' + k, 'unreal/guns/%s.glb' % k) for k in ('pistol', 'sniper', 'smg', 'shotgun', 'lmg', 'dmr')}; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import arms, importlib; importlib.reload(arms); PARTS = {k: mesh('Part_' + k, 'unreal/guns/%s.glb' % k) for k in ('reddot', 'suppressor', 'foregrip', 'bigmag')}; AMMO = mesh('Ammo_box', 'unreal/guns/ammo_box.glb'); CRATE = mesh('Armour_box', 'unreal/guns/crate.glb')
# --- what weapons are made of: dark steel and polymer with fine grain, scratches and worn, brighter patches; Epic's white toy rifle and launcher get the same finish over their own pictures
GUNFN = 'struct F { float h(float2 p) { return frac(sin(dot(p, float2(12.9, 78.2))) * 43758.5); } float n(float2 p) { float2 i = floor(p), f = frac(p); f = f * f * (3 - 2 * f); return lerp(lerp(h(i), h(i + float2(1, 0)), f.x), lerp(h(i + float2(0, 1)), h(i + 1), f.x), f.y); } } f; '
def gunmat(name, tex=None, nor=None, color=(.03, .031, .034), ro=.42, me=.7):
    m = unreal.load_asset(O + name) if L.does_asset_exist(O + name) else AT.create_asset(name, O[:-1], unreal.Material, unreal.MaterialFactoryNew()); mel.delete_all_material_expressions(m); mel.set_material_usage(m, unreal.MaterialUsage.MATUSAGE_SKELETAL_MESH); m.set_editor_property('used_with_nanite', True); MP = unreal.MaterialProperty
    c = mel.create_material_expression(m, unreal.MaterialExpressionCustom); c.set_editor_property('output_type', unreal.CustomMaterialOutputType.CMOT_FLOAT4); ins = []
    c.set_editor_property('code', GUNFN + 'float2 p = UV * %s; float g = f.n(p * 90) * .5 + f.n(p * 230) * .5; float w = f.n(p * 7) * .6 + f.n(p * 19) * .4; float sc = smoothstep(.93, .99, f.n(float2(p.x * 9 + p.y * 3, p.y * 260))) * step(.55, w); float3 c = float3(%f, %f, %f); float r = %f; %s c *= .8 + .4 * g; float wear = smoothstep(.66, .82, w); c = lerp(c, c * 1.9 + .012, wear * .5); c = lerp(c, float3(.22, .22, .21), sc * .55); r = saturate(r + .18 * (g - .5) - .1 * wear); return float4(c, r);' % ('1.0' if not tex else '4.0', *color, ro, 'float l = dot(Pic.rgb, float3(.3, .5, .2)); c = lerp(float3(.012, .012, .013), float3(.085, .078, .062), smoothstep(.12, .75, l)); r = lerp(.35, .6, l);' if tex else ''))
    for q in ('UV',) + (('Pic',) if tex else ()): i_ = unreal.CustomInput(); i_.set_editor_property('input_name', q); ins.append(i_)
    c.set_editor_property('inputs', ins); mel.connect_material_expressions(mel.create_material_expression(m, unreal.MaterialExpressionTextureCoordinate), '', c, 'UV')
    if tex: x = mel.create_material_expression(m, unreal.MaterialExpressionTextureSample); x.set_editor_property('texture', unreal.load_asset(tex)); mel.connect_material_expressions(x, 'RGB', c, 'Pic')
    if nor: x = mel.create_material_expression(m, unreal.MaterialExpressionTextureSample); x.set_editor_property('texture', unreal.load_asset(nor)); x.set_editor_property('sampler_type', unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL); mel.connect_material_property(x, 'RGB', MP.MP_NORMAL)
    for prop, on in ((MP.MP_BASE_COLOR, 'rgb'), (MP.MP_ROUGHNESS, 'a')): k = mel.create_material_expression(m, unreal.MaterialExpressionComponentMask); [k.set_editor_property(q, q in on) for q in 'rgba']; mel.connect_material_expressions(c, '', k, ''); mel.connect_material_property(k, '', prop)
    k = mel.create_material_expression(m, unreal.MaterialExpressionConstant); k.set_editor_property('r', me); mel.connect_material_property(k, '', MP.MP_METALLIC); mel.recompile_material(m); L.save_loaded_asset(m); return m
gunmat('M_Sleeve', color=(.040, .043, .030), ro=.88, me=0.0)
FIN = {'steel': gunmat('M_GunSteel', color=(.055, .057, .062), ro=.36, me=.9), 'black': gunmat('M_GunBlack', color=(.016, .016, .017), ro=.55, me=.1), 'green': gunmat('M_GunGreen', color=(.045, .055, .028), ro=.6, me=.1), 'tan': gunmat('M_GunTan', color=(.15, .112, .066), ro=.62, me=0.0)}
for m in [GUN[k] for k in ('smg', 'shotgun', 'lmg', 'dmr')] + list(PARTS.values()):
    for n_, s_ in enumerate(m.static_materials):
        q = str(s_.material_slot_name).split('_')[-1]
        if q in FIN: m.set_material(n_, FIN[q])
    L.save_loaded_asset(m)
for n_, sm, sk in (('Rifle', 'SM_Rifle', 'SKM_Rifle'), ('GrenadeLauncher', 'SM_GrenadeLauncher', 'SKM_GrenadeLauncher')):
    d_ = '/Game/Weapons/%s/' % n_; T_ = {str(x).split('.')[-1]: str(x) for x in L.list_assets(d_ + 'Textures')}; bc_ = next((v for k, v in T_.items() if k.endswith(('_BC', '_D', '_BaseColor'))), None); nn_ = next((v for k, v in T_.items() if k.endswith('_N')), None); g_ = gunmat('M_Dark' + n_, bc_, nn_, me=.45); log('RULES finish %s %s %s' % (n_, bc_, nn_))
    a_ = unreal.load_asset(d_ + 'Meshes/' + sm); [a_.set_material(q, g_) for q in range(len(a_.static_materials))]; L.save_loaded_asset(a_)
    b_ = unreal.load_asset(d_ + 'Meshes/' + sk)
    if b_: ms = b_.get_editor_property('materials'); out = []
    for q in (ms if b_ else []): q.set_editor_property('material_interface', g_); out.append(q)
    if b_: b_.set_editor_property('materials', out); L.save_loaded_asset(b_)
# --- small unlit materials
def material(name, code, blend, params=(), two=True, ui=False):
    m = unreal.load_asset(O + name) if L.does_asset_exist(O + name) else AT.create_asset(name, O[:-1], unreal.Material, unreal.MaterialFactoryNew()); mel.delete_all_material_expressions(m)
    m.set_editor_property('material_domain', unreal.MaterialDomain.MD_UI if ui else unreal.MaterialDomain.MD_SURFACE); m.set_editor_property('blend_mode', blend); m.set_editor_property('shading_model', unreal.MaterialShadingModel.MSM_UNLIT); m.set_editor_property('two_sided', two)
    c = mel.create_material_expression(m, unreal.MaterialExpressionCustom); c.set_editor_property('output_type', unreal.CustomMaterialOutputType.CMOT_FLOAT4); c.set_editor_property('code', code); ins = []
    for n in ('UV',) + tuple(params): i = unreal.CustomInput(); i.set_editor_property('input_name', n); ins.append(i)
    c.set_editor_property('inputs', ins); mel.connect_material_expressions(mel.create_material_expression(m, unreal.MaterialExpressionTextureCoordinate), '', c, 'UV')
    for n in params:
        e = mel.create_material_expression(m, unreal.MaterialExpressionWorldPosition if n == 'P' else unreal.MaterialExpressionScalarParameter); n == 'P' or e.set_editor_property('parameter_name', n); mel.connect_material_expressions(e, '', c, n)
    for prop, ch in ((unreal.MaterialProperty.MP_EMISSIVE_COLOR, 'rgb'), (unreal.MaterialProperty.MP_OPACITY, 'a')):
        if ch == 'a' and blend == unreal.BlendMode.BLEND_OPAQUE: continue
        k = mel.create_material_expression(m, unreal.MaterialExpressionComponentMask); [k.set_editor_property(q, q in ch) for q in 'rgba']; mel.connect_material_expressions(c, '', k, ''); mel.connect_material_property(k, '', prop)
    mel.recompile_material(m); L.save_loaded_asset(m); return m
BM = unreal.BlendMode
FLASH = material('M_Flash', 'float2 p = UV * 2 - 1; float r = length(p), a = atan2(p.y, p.x); float s = pow(abs(cos(a * 2.5)), 6) * .75 + .25; float k = saturate(1 - r / (0.18 + s * .8)); float3 c = lerp(float3(1, .32, .05), float3(1, .85, .5), k); return float4(c * 260 * k * k, k);', BM.BLEND_ADDITIVE)
PUFF = material('M_Puff', 'float2 p = UV * 2 - 1; float r = length(p) + .16 * sin(atan2(p.y, p.x) * 5 + Seed) + .1 * sin(atan2(p.y, p.x) * 11 + Seed * 2); float a = saturate(1 - r); return float4(lerp(float3(4.5, 3.6, 2.6), float3(.9, .12, .07), Red), a * a * .9 * saturate(1 - Age));', BM.BLEND_TRANSLUCENT, ('Age', 'Seed', 'Red'))
MED = material('M_Med', 'float2 p = abs(UV - .5); float k = (min(p.x, p.y) < .09 && max(p.x, p.y) < .32) ? 1 : 0; return float4(lerp(float3(.25, 2.2, .6), float3(5, 5, 4.6), k), 1);', BM.BLEND_OPAQUE, two=False)
RING = material('M_Ring', 'return float4(.9, .5, .12, .3);', BM.BLEND_TRANSLUCENT)
FRAGM = material('M_Frag', 'float g = frac(UV.x * 10) < .12 || frac(UV.y * 6) < .14 ? .35 : 1; return float4(float3(.42, .5, .2) * g, 1);', BM.BLEND_OPAQUE, two=False)
TRACE = material('M_Tracer', 'return float4(90, 42, 12, 1);', BM.BLEND_OPAQUE)
# drawn by the HUD: the scope of the long rifle; red at the side the bullet came from, and all round when health is low
material('M_Scope', 'float2 p = (UV * 2 - 1) * float2(Aspect, 1); float r = length(p); float px = 0.0022; float2 q = abs(p); float hair = (min(q.x, q.y) < px && r < .92) ? .9 : 0; float bar = (min(q.x, q.y) < px * 3.5 && max(q.x, q.y) > .34 && r < .92) ? 1 : 0; float tick = (q.x < .022 && p.y > .02 && abs(frac(p.y / .085 + .5) - .5) < .025 && p.y < .3) ? .9 : 0; return float4(0, 0, 0, max(max(hair, max(bar, tick)), max(smoothstep(.9, .925, r), .55 * smoothstep(.62, .92, r))));', BM.BLEND_TRANSLUCENT, ('Aspect',), ui=True)
material('M_Hurt', 'float2 p = (UV * 2 - 1) * float2(Aspect, 1); float r = length(p); float d = atan2(p.x, -p.y) - Dir; d = abs(atan2(sin(d), cos(d))); float arc = smoothstep(.62, .3, d) * smoothstep(.40, .47, r) * smoothstep(.62, .5, r) * Hit; float2 e = abs(UV * 2 - 1); float edge = smoothstep(.55, 1.15, max(e.x, e.y)) * (Low + .35 * Hit); return float4(.75, .03, .02, saturate(arc * .85 + edge * .45));', BM.BLEND_TRANSLUCENT, ('Aspect', 'Dir', 'Hit', 'Low'), ui=True)
# --- a picture that faces the player for a moment: the flash at the muzzle, the dust where a bullet lands
def sprite(name, mat, life, a, b):
    p = O + name; make(name, unreal.StaticMeshActor, (('Age', T('real')), ('Red', T('real')), ('Seed', T('real')), ('Look', ref(unreal.MaterialInstanceDynamic.static_class()))))
    write(p, '''(event `self.ReceiveBeginPlay`
  (set `self.Seed` (`KismetMathLibrary.RandomFloatInRange` 0.0 6.28))
  (set `self.Look` (`PrimitiveComponent.CreateDynamicMaterialInstance` :`self` (`self.StaticMeshComponent`) :`ElementIndex` 0)))
(event `self.ReceiveTick`
  (params (DeltaSeconds))
  (bind _k (/ (`self.Age`) %s))
  (bind _s (`KismetMathLibrary.Lerp` %s %s _k))
  (bind _eye (`PlayerCameraManager.GetCameraLocation` (`GameplayStatics.GetPlayerCameraManager` 0)))
  (`self.K2_SetActorRotation` (`KismetMathLibrary.MakeRotFromZX` (- _eye (`self.K2_GetActorLocation`)) (`KismetMathLibrary.MakeVector` (`KismetMathLibrary.Cos` (`self.Seed`)) 0.2 (`KismetMathLibrary.Sin` (`self.Seed`)))) false)
  (`self.SetActorScale3D` (`KismetMathLibrary.MakeVector` _s _s _s))
  (`MaterialInstanceDynamic.SetScalarParameterValue` (`self.Look`) "Age" _k)
  (`MaterialInstanceDynamic.SetScalarParameterValue` (`self.Look`) "Seed" (`self.Seed`))
  (`MaterialInstanceDynamic.SetScalarParameterValue` (`self.Look`) "Red" (`self.Red`))
  (set `self.Age` (+ (`self.Age`) DeltaSeconds))
  (if (> (`self.Age`) %s) (`self.K2_DestroyActor`)))''' % (life, a, b, life)); B.compile_blueprint(unreal.load_asset(p))
    s = cdo(p).static_mesh_component; s.set_editor_property('mobility', unreal.ComponentMobility.MOVABLE); s.set_static_mesh(unreal.load_asset('/Engine/BasicShapes/Plane')); s.set_material(0, mat)
    s.set_collision_profile_name('NoCollision'); s.set_editor_property('cast_shadow', False); s.set_editor_property('can_ever_affect_navigation', False); done(p)
sprite('BP_RaananaFlash', FLASH, 0.05, 0.26, 0.46); sprite('BP_RaananaPuff', PUFF, 0.55, 0.14, 0.95)
# the flash lights up the wall and the ground for a moment
SD = unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem); SL = unreal.SubobjectDataBlueprintFunctionLibrary; bf_ = unreal.load_asset(O + 'BP_RaananaFlash'); sf_ = lambda: {str(SL.get_variable_name(SL.get_data(h))): h for h in SD.k2_gather_subobject_data_for_blueprint(bf_)}
if 'Glow' not in sf_():
    a_ = unreal.AddNewSubobjectParams(); a_.set_editor_property('parent_handle', SD.k2_gather_subobject_data_for_blueprint(bf_)[1]); a_.set_editor_property('new_class', unreal.PointLightComponent); a_.set_editor_property('blueprint_context', bf_)
    h_, why_ = SD.add_new_subobject(a_); SD.rename_subobject(h_, unreal.Text('Glow')); B.compile_blueprint(bf_); log('RULES flash light %s' % why_)
g_ = SL.get_object_for_blueprint(SL.get_data(sf_()['Glow']), bf_)
for k_, v_ in (('mobility', unreal.ComponentMobility.MOVABLE), ('intensity_units', unreal.LightUnits.LUMENS), ('intensity', 9000.0), ('attenuation_radius', 700.0), ('light_color', unreal.Color(r=255, g=170, b=86, a=255)), ('cast_shadows', False)): g_.set_editor_property(k_, v_)
done(O + 'BP_RaananaFlash')
members(NPC, (('Head', T('bool')), ('ShotAt', T('real')), ('No', T('int')), ('Hit', T('real')), ('Killer', T('int')), ('How', T('int'))))
# --- the weapon: Epic's base refills the magazine by itself; the player's weapons (Owned) run dry
members(WB, (('Owned', T('bool')), ('Busy', T('bool')), ('Reserve', T('int')), ('Kind', T('int')), ('Damage', T('real')), ('AdsFov', T('real')), ('ReloadTime', T('real')), ('KickUp', T('real')), ('KickSide', T('real')),
    ('SpreadHip', T('real')), ('SpreadAds', T('real')), ('Sight', VEC), ('Muzzle', VEC), ('Sound', ref(unreal.SoundBase.static_class())), ('Tier', T('int')), ('Pellets', T('int')), ('BaseMag', T('int')), ('Rail', VEC), *((n, T('bool')) for n in ('Scope', 'Supp', 'Mags', 'Grip'))))
write(WB, '''(fn `Fire Bullet`
  (params (`Target Position` :type "Vector Structure"))
  (bind _own (`self.GetOwner`))
  (bind _hot (`KismetMathLibrary.TransformLocation` (`SceneComponent.K2_GetComponentToWorld` (`self.FP_Weapon`)) (`self.Muzzle`)))
  (`|ExecutionSequence`
    (:`then_0`
      (bind _b (`|SpawnActorFromClass` (`self.Bullet Class`) (`self.Calculate Bullet Spawn Transform` `Target Position`) "Undefined" "OverrideRootScale" (`self.GetOwner`) (`self.Noise Tag`) (`self.Pawn Owner`)))
      (set `%(pb)s.Damage` _b (* (`self.Damage`) (+ 1.0 (* 0.08 (`KismetMathLibrary.Conv_IntToDouble` (`self.Tier`))))))
      ; a shotgun: the other pellets, each with its own spread
      (for _p (range (- (`self.Pellets`) 1))
        (bind _t (message `%(h)s.Get Weapon Target Location` _own))
        (bind _b2 (`|SpawnActorFromClass` (`self.Bullet Class`) (`self.Calculate Bullet Spawn Transform` _t) "Undefined" "OverrideRootScale" (`self.GetOwner`) (`self.Noise Tag`) (`self.Pawn Owner`)))
        (set `%(pb)s.Damage` _b2 (* (`self.Damage`) (+ 1.0 (* 0.08 (`KismetMathLibrary.Conv_IntToDouble` (`self.Tier`)))))))
      (bind (_shooter _bot) (cast `%(npc)s` _own :!pure true))
      (if _bot (set `%(npc)s.ShotAt` _shooter (`KismetSystemLibrary.GetGameTimeInSeconds`)))
      (if (`self.Supp`) (`GameplayStatics.PlaySoundAtLocation` :`Sound` "%(sfx)sshot_quiet.shot_quiet" :`Location` _hot :`PitchMultiplier` (`KismetMathLibrary.RandomFloatInRange` 0.94 1.06) :`AttenuationSettings` "%(sfx)sA_Near.A_Near")
        (else (`GameplayStatics.PlaySoundAtLocation` :`Sound` (`self.Sound`) :`Location` _hot :`PitchMultiplier` (`KismetMathLibrary.RandomFloatInRange` 0.95 1.05) :`AttenuationSettings` "%(sfx)sA_Shot.A_Shot")))
      (if (and (not (`self.Supp`)) (< (`KismetMathLibrary.Vector_Distance2D` _hot (`PlayerCameraManager.GetCameraLocation` (`GameplayStatics.GetPlayerCameraManager` 0))) 20000.0))
        (`|SpawnActorFromClass` "%(o)sBP_RaananaFlash.BP_RaananaFlash_C" (`KismetMathLibrary.MakeTransform` _hot) "AlwaysSpawn")))
    (:`then_1`
      (message `%(h)s.Play Firing Montage` _own (`self.Firing Montage`))
      (message `%(h)s.Add Weapon Recoil` _own (`self.Firing Recoil`)))
    (:`then_2`
      (set `self.Current Bullets` (- (`self.Current Bullets`) 1))
      (if (and (<= (`self.Current Bullets`) 0) (not (`self.Owned`)))
        (set `self.Current Bullets` (`self.Mag Size`))))))''' % dict(pb=PB, h=HOLD, o=O, sfx=SFX, npc=NPC), 'Fire Bullet')
write(WB, '''(fn `Calculate Bullet Spawn Transform`
  (params (`Target Position` :type "Vector Structure"))
  (returns (NewParam :type "Transform Structure"))
  (bind _from (`KismetMathLibrary.TransformLocation` (`SceneComponent.K2_GetComponentToWorld` (`self.FP_Weapon`)) (`self.Muzzle`)))
  (return (`KismetMathLibrary.MakeTransform` _from (`KismetMathLibrary.FindLookAtRotation` _from (+ `Target Position` (* (`KismetMathLibrary.RandomUnitVector`) (`self.Aim Variance`)))))))''', 'Calculate Bullet Spawn Transform')
write(WB, '''(event `Fire`
  (if (and (`self.Is Firing`) (and (not (`self.Busy`)) (> (`self.Current Bullets`) 0)))
    (bind _target (message `%(h)s.Get Weapon Target Location` (`self.GetOwner`)))
    (`self.Fire Bullet` _target)
    (set `self.Time of Last Shot` (`KismetSystemLibrary.GetGameTimeInSeconds`))
    (`self.MakeNoise` (`self.Shot Loudness`) (`self.Pawn Owner`) (`self.K2_GetActorLocation` (`self.GetOwner`)) (* (`self.Shot Noise Range`) (select `bool` (`self.Supp`) :`true` 0.2 :`false` 1.0)) (`self.Noise Tag`))
    (if (`self.Full Auto`)
      (bind _t1 (`KismetSystemLibrary.K2_SetTimerDelegate` (`|CreateDelegate` :!event `Fire`) (`self.Refire Rate`)))
      (set `self.Refire Timer` _t1)
      (else
        (bind _t2 (`KismetSystemLibrary.K2_SetTimerDelegate` (`|CreateDelegate` :!event `Fire Cooldown Expired`) (`self.Refire Rate`)))
        (set `self.Refire Timer` _t2)))))''' % dict(h=HOLD)); B.set_blueprint_variable_instance_editable(unreal.load_asset(WB), 'Reserve', True); done(WB)
SN, SM, SH, LM, DM = (O + 'BP_RaananaWeapon_' + n for n in ('Sniper', 'Smg', 'Shotgun', 'Lmg', 'Dmr'))
for n in (SN, SM, SH, LM, DM):
    if not L.does_asset_exist(n): L.duplicate_asset(V + 'Pickups/Weapons/BP_ShooterWeapon_Rifle', n)
SD = unreal.get_engine_subsystem(unreal.SubobjectDataSubsystem); SL = unreal.SubobjectDataBlueprintFunctionLibrary; FP = unreal.FirstPersonPrimitiveType
def dress(p, m):   # a static mesh over each of the two (hidden) skeletal weapon meshes
    bp = unreal.load_asset(p); hs = {}
    find = lambda: {str(SL.get_variable_name(SL.get_data(h))): h for h in SD.k2_gather_subobject_data_for_blueprint(bp)}
    hs = find()
    for n, par, kind in (('FP_Body', 'FP_Weapon', FP.FIRST_PERSON), ('TP_Body', 'TP_Weapon', FP.WORLD_SPACE_REPRESENTATION)):
        if n not in hs:
            a = unreal.AddNewSubobjectParams(); a.set_editor_property('parent_handle', hs[par]); a.set_editor_property('new_class', unreal.StaticMeshComponent); a.set_editor_property('blueprint_context', bp)
            h, why = SD.add_new_subobject(a); SD.rename_subobject(h, unreal.Text(n)); log('RULES part %s %s' % (n, why))
    B.compile_blueprint(bp); hs = find(); own = unreal.SubobjectDataBlueprintFunctionLibrary
    for n, par, kind in (('FP_Body', 'FP_Weapon', FP.FIRST_PERSON), ('TP_Body', 'TP_Weapon', FP.WORLD_SPACE_REPRESENTATION)):
        s = own.get_object_for_blueprint(own.get_data(hs[n]), bp); k = own.get_object_for_blueprint(own.get_data(hs[par]), bp)
        s.set_static_mesh(m); s.set_collision_profile_name('NoCollision'); s.set_editor_property('can_ever_affect_navigation', False); s.set_editor_property('first_person_primitive_type', kind)
        s.set_editor_property('only_owner_see', k.get_editor_property('only_owner_see')); s.set_editor_property('owner_no_see', k.get_editor_property('owner_no_see')); s.set_editor_property('cast_shadow', k.get_editor_property('cast_shadow')); k.set_editor_property('visible', False)
    B.compile_blueprint(bp)
dress(V + 'Pickups/Weapons/BP_ShooterWeapon_Pistol', GUN['pistol']); dress(SN, GUN['sniper']); dress(SM, GUN['smg']); dress(SH, GUN['shotgun']); dress(LM, GUN['lmg']); dress(DM, GUN['dmr'])
P3 = unreal.Vector
#        kind mag  dmg  s/shot auto  adsfov reload kick up/side  spread hip/ads  sight (behind, up)      muzzle                 sound
SPEC = {V + 'Pickups/Weapons/BP_ShooterWeapon_Rifle': (0, 30, 27, .088, True, 58, 2.2, .42, .20, 2.2, .12, P3(0, -14, 17.0), P3(0, 52, 9.9), 'shot_rifle'),
        V + 'Pickups/Weapons/BP_ShooterWeapon_Pistol': (1, 15, 24, .15, False, 70, 1.6, .75, .25, 1.6, .25, P3(0, -26, 8.0), P3(0, 18, 6.2), 'shot_pistol'),
        SN: (2, 5, 98, 1.35, False, 16, 3.0, 2.6, .5, 5.0, .01, P3(0, -8, 13.0), P3(0, 96, 5.0), 'shot_sniper'),
        V + 'Pickups/Weapons/BP_ShooterWeapon_GrenadeLauncher': (3, 5, 80, .9, False, 72, 3.0, 2.2, .4, 2.5, .8, P3(0, -14, 20.0), P3(0, 53, 11.3), 'shot_launcher'),
        SM: (4, 32, 17, .062, True, 66, 1.8, .30, .22, 2.8, .45, P3(0, -20, 13.6), P3(0, 47, 6.4), 'shot_smg'),
        SH: (5, 6, 13, .8, False, 74, 2.8, 3.0, .6, 4.2, 2.6, P3(0, -20, 11.4), P3(0, 72, 7.8), 'shot_shotgun'),     # 9 pellets
        LM: (7, 75, 26, .098, True, 60, 4.2, .46, .30, 3.4, .22, P3(0, -20, 14.2), P3(0, 73, 7.2), 'shot_lmg'),
        DM: (8, 12, 52, .30, False, 40, 2.4, 1.3, .25, 3.0, .03, P3(0, -16, 14.9), P3(0, 79, 6.6), 'shot_dmr')}
for p, (kind, mag, dmg, rate, auto, fov, rel, up, side, hip, ads, sight, muz, so) in SPEC.items():
    c = cdo(p)
    for k, v in (('Kind', kind), ('Mag Size', mag), ('Current Bullets', mag), ('Damage', dmg), ('Refire Rate', rate), ('Full Auto', auto), ('AdsFov', fov), ('ReloadTime', rel), ('KickUp', up), ('KickSide', side), ('SpreadHip', hip), ('SpreadAds', ads), ('Sight', sight), ('Muzzle', muz), ('Sound', unreal.load_asset(SFX + so)), ('Shot Noise Range', 6000.0), ('Pellets', 9 if kind == 5 else 1), ('BaseMag', mag), ('Rail', P3(0, *arms.SPOTS[kind][0]) if arms.SPOTS[kind][0] else sight), ('Scope', kind == 8)): c.set_editor_property(k, v)
    done(p)
# the scoped rifle in Epic's weapon list, for the pickups
dt = unreal.load_asset(V + 'Pickups/DT_WeaponList'); F = unreal.DataTableFunctionLibrary; rows = json.loads(F.export_data_table_to_json_string(dt)); rows = rows[1] if isinstance(rows, list) and len(rows) == 2 and isinstance(rows[0], bool) else rows
if 'Sniper' not in [r['Name'] for r in rows]:
    r = dict(next(r for r in rows if r['Name'] == 'Rifle')); r['Name'] = 'Sniper'; m = GUN['sniper'].get_path_name()
    for k, v in r.items():
        if 'SM_Rifle' in str(v): r[k] = m
        elif 'BP_ShooterWeapon_Rifle' in str(v): r[k] = SN + '.BP_RaananaWeapon_Sniper_C'
    rows.append(r)
for r in rows:
    if r['Name'] == 'Pistol':
        for k, v in r.items():
            if 'SM_Pistol' in str(v): r[k] = GUN['pistol'].get_path_name()
log('RULES weapon list %s %s saved %s' % (F.fill_data_table_from_json_string(dt, json.dumps(rows)), [str(x) for x in F.get_data_table_row_names(dt)], L.save_asset(V + 'Pickups/DT_WeaponList', False)))
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'parts.py'), encoding='utf8').read(), 'parts.py', 'exec'), globals())   # scope, suppressor, magazine and grip on every weapon
# --- bullets: fast, a short glowing streak, dust and no bouncing dart
BU = V + 'Pickups/Projectiles/BP_ShooterProjectile_Bullet'
write(BU, '''(event `self.On Projectile Hit`
  (params (Hit))
  (bind (_bblockinghit _binitialoverlap _time _distance _location _impactpoint _normal _impactnormal _physmat _hitactor _hitcomponent) (`GameplayStatics.BreakHitResult` Hit))
  (`self.SetActorHiddenInGame` true)
  (bind (_flesh _isflesh) (cast `Character` _hitactor :!pure true))
  (bind _far (`KismetMathLibrary.Vector_Distance2D` _impactpoint (`PlayerCameraManager.GetCameraLocation` (`GameplayStatics.GetPlayerCameraManager` 0))))
  (if (and (< _far 15000.0) (> _far 150.0))
    (bind _p (`|SpawnActorFromClass` "%sBP_RaananaPuff.BP_RaananaPuff_C" (`KismetMathLibrary.MakeTransform` (+ _impactpoint (* _impactnormal 12.0))) "AlwaysSpawn"))
    (set `%sBP_RaananaPuff.Red` _p (select `bool` _isflesh :`true` 1.0 :`false` 0.0))))''' % (O, O)); B.compile_blueprint(unreal.load_asset(BU)); cls(BU)
for x in unreal.ObjectIterator(unreal.ProjectileMovementComponent):
    if 'BP_ShooterProjectile_Bullet_C:' in x.get_path_name(): x.set_editor_property('initial_speed', 38000.0); x.set_editor_property('max_speed', 38000.0); x.set_editor_property('projectile_gravity_scale', .6)
done(BU)
# --- hand grenade: Epic's launcher grenade, thrown; explodes where it lands
FR = O + 'BP_RaananaFrag'; GR = V + 'Pickups/Projectiles/BP_ShooterProjectile_Grenade'
if not L.does_asset_exist(FR): L.duplicate_asset(GR, FR)
for p in (GR, FR):
    write(p, '''(event `self.On Projectile Hit`
  (params (Hit))
  (`GameplayStatics.PlaySoundAtLocation` :`Sound` %s :`Location` (`self.K2_GetActorLocation`) :`AttenuationSettings` "%sA_Shot.A_Shot")
  (`|SpawnActorFromClass` "%sPickups/Projectiles/BP_Shooter_GrenadeExplosion.BP_Shooter_GrenadeExplosion_C" (`self.GetTransform`) "AlwaysSpawn" "MultiplyWithRoot" null null))''' % (snd('boom'), SFX, V))
B.compile_blueprint(unreal.load_asset(FR)); c = cdo(FR)
for k, v in (('Damage', 95.0), ('Explosion Radius', 600.0), ('Explode on Hit', True), ('Damage Owner', True)): c.set_editor_property(k, v)
for x in unreal.ObjectIterator(unreal.ProjectileMovementComponent):
    if 'BP_RaananaFrag_C:' in x.get_path_name(): x.set_editor_property('initial_speed', 1900.0); x.set_editor_property('max_speed', 6000.0); x.set_editor_property('projectile_gravity_scale', 1.0)
done(GR); done(FR)
# --- the player
r, b, i = T('real'), T('bool'), T('int')
make('BP_RaananaSoldier', cls(CH), (('Sens', r), ('Cash', i), ('Shop', b), ('BenchAt', r), ('Gun', i), ('Extra', i), ('Used', b), ('Pay', i), ('Nope', r), ('Paid', r), ('Lob', b), ('Press', T('string')), ('Ads', r), ('Run', r), ('Duck', r), ('Low', b), ('Running', b), ('Reloading', b), ('ReloadLeft', r), ('Healing', b), ('HealLeft', r), ('Armor', r), ('Meds', i), ('Kills', i), ('Spread', r), ('Bloom', r),
    ('KickP', r), ('KickY', r), ('Climb', r), ('ShotAt', r), ('HitAt', r), ('KillAt', r), ('HitHead', b), ('HurtAt', r), ('HurtFrom', VEC), ('TookAt', r), ('Took', i), ('Stride', r), ('Eye', VEC), ('Slide', r), ('Vault', r), ('VFrom', VEC), ('VTo', VEC), ('Nades', i), ('MapOpen', b), ('Cursor', VEC), ('Mark', VEC), ('Marked', b), ('Dealt', r), ('HitSum', r), ('HitSpot', VEC), ('KilledBy', i), ('KilledHow', i), ('ChestAt', r), ('GotTier', i), ('GotKind', i), ('GotAt', r), ('FeedA', B.get_array_type(i)), ('FeedB', B.get_array_type(i)), ('FeedK', B.get_array_type(i)), ('FeedT', B.get_array_type(r)), ('Last', B.get_object_reference_type(cls(WB))), ('Wanted', i)))
sol = unreal.load_asset(SOL)
for n in ('Press', 'Current HP', 'Max HP', 'Cash', 'Lob'):
    try: B.set_blueprint_variable_instance_editable(sol, n, True)
    except Exception as e: log('RULES editable %s %s' % (n, e))
for f in ('Get Weapon Target Location', 'Aim'):
    n = f if f != 'Aim' else 'Aim'
    if n not in [str(g).split('.')[-1] for g in B.list_graph_names(sol)]: log('RULES override %s %s' % (f, B.add_function_override(sol, f)))
W = lambda n: '(`%s.%s` (`self.Current Weapon`))' % (WB, n); setw = lambda n, v: '(set `%s.%s` (`self.Current Weapon`) %s)' % (WB, n, v); key = lambda k: '(or (`PlayerController.IsInputKeyDown` _pc "%s") (`KismetStringLibrary.Contains` (`self.Press`) "%s;"))' % (k, k); hit = lambda k: '(or (`PlayerController.WasInputKeyJustPressed` _pc "%s") (`KismetStringLibrary.Contains` (`self.Press`) "%s;"))' % (k, k)   # Press: keys held by the tests (unreal/tests), empty in the game
write(SOL, '''(fn `Get Weapon Target Location`
  (bind _cam (`self.FirstPersonCamera`))
  (bind _from (`SceneComponent.K2_GetComponentLocation` _cam))
  (bind _way (`KismetMathLibrary.RandomUnitVectorInConeInDegrees` (`SceneComponent.GetForwardVector` _cam) (`self.Spread`) :!pure false))
  (bind _outhit (`KismetSystemLibrary.LineTraceSingle` _from (+ _from (* _way 60000.0))))
  (bind (_bblockinghit _binitialoverlap _time _distance _location _impactpoint _normal _impactnormal _physmat _hitactor _hitcomponent _hitbonename _bonename _hititem _elementindex _faceindex _tracestart _traceend) (`GameplayStatics.BreakHitResult` _outhit))
  (return (`KismetMathLibrary.SelectVector` _impactpoint _traceend _bblockinghit)))''', 'Get Weapon Target Location')
write(SOL, '''(fn `Aim`
  (bind _s (* (select `bool` (> (`self.Sens`) 0.0) :`true` (`self.Sens`) :`false` 1.0) (/ (`CameraComponent.FieldOfView` (`self.FirstPersonCamera`)) 90.0)))
  (`parent.Aim` (* Yaw _s) (* Pitch _s)))''', 'Aim')
SOLDIER = '''(event `self.ReceiveBeginPlay`
  (`parent.ReceiveBeginPlay`)
  (set `self.Eye` (`SceneComponent.RelativeLocation` (`self.FirstPersonCamera`)))
  (for _mi (range 3) (`PrimitiveComponent.SetMaterial` :`self` (`self.FirstPersonMesh`) :`ElementIndex` _mi :`Material` "%(o)sM_Sleeve.M_Sleeve"))
  (set `self.Cash` %(start)d) (set `self.BenchAt` -9.0) (set `self.Nope` -9.0) (set `self.Paid` -9.0)
  (if (`GameplayStatics.DoesSaveGameExist` "Raanana" 0)
    (bind (_sv _svok) (cast `%(save)s` (`GameplayStatics.LoadGameFromSlot` "Raanana" 0) :!pure true))
    (if _svok (set `self.Gun` (`%(save)s.Gun` _sv)) (set `self.Extra` (`%(save)s.Extra` _sv))))
  (set `self.HitAt` -9.0) (set `self.KillAt` -9.0) (set `self.HurtAt` -9.0) (set `self.TookAt` -9.0) (set `self.ShotAt` -9.0) (set `self.Wanted` -1) (set `self.ChestAt` -9.0) (set `self.GotAt` -9.0) (set `self.KilledBy` -1)
  (`KismetSystemLibrary.Delay` 0.3)
  (bind (_epc _epok) (cast `%(v)sBP_ShooterPlayerController` (`self.Player Controller`) :!pure true))
  ; Epic's own bullet counter: ours is drawn by the HUD
  (if _epok (bind _ui (`%(v)sBP_ShooterPlayerController.Bullet Counter UI` _epc)) (%(mac)s _ui (:`Is Valid` (`Widget.RemoveFromParent` _ui)))))
(event `Landed Hit`
  (params (Killed :type Boolean) (Head :type Boolean) (Amount :type "Float (double-precision)") (Spot :type "Vector Structure"))
  (set `self.Dealt` (+ (`self.Dealt`) Amount))
  (set `self.HitSum` (+ Amount (select `bool` (< (- %(now)s (`self.HitAt`)) 0.9) :`true` (`self.HitSum`) :`false` 0.0))) (set `self.HitSpot` Spot)
  (set `self.HitAt` %(now)s) (set `self.HitHead` Head)
  (if Killed (set `self.Cash` (+ (`self.Cash`) %(kpay)d)) (set `self.Kills` (+ (`self.Kills`) 1)) (set `self.KillAt` %(now)s) %(kill)s
    (else %(hit)s)))
(event `Show Map`
  (params (On :type Boolean))
  (if (!= On (`self.MapOpen`))
    (set `self.MapOpen` On)
    (bind _pcm (`GameplayStatics.GetPlayerController` 0))
    (if On
      (`Controller.SetIgnoreLookInput` _pcm true)
      (set `self.Cursor` (`KismetMathLibrary.MakeVector` (/ (- (.x (`self.K2_GetActorLocation`)) %(cx)s) %(half)s) (/ (- (.y (`self.K2_GetActorLocation`)) %(cz)s) %(half)s) 0.0))
      (else (`Controller.ResetIgnoreLookInput` _pcm)))))
(event `Set Mark`
  (params (Where :type "Vector Structure"))
  ; a second click on the same place takes the mark away
  (if (and (`self.Marked`) (< (`KismetMathLibrary.Vector_Distance2D` Where (`self.Mark`)) (select `bool` (`self.MapOpen`) :`true` 9000.0 :`false` 600.0)))
    (set `self.Marked` false)
    (else (set `self.Mark` Where) (set `self.Marked` true)))
  %(ping)s)
(event `Take`
  (params (Kind :type Integer))
  (set `self.Took` Kind) (set `self.TookAt` %(now)s) %(pick)s
  (if (== Kind 0)
    (for _g (`self.Owned Weapons`) (set `%(wb)s.Reserve` _g (+ (`%(wb)s.Reserve` _g) (`%(wb)s.Mag Size` _g))))
    (elif (== Kind 1) (set `self.Meds` (+ (`self.Meds`) 1))
      (elif (== Kind 2) (set `self.Armor` (`KismetMathLibrary.FMin` 100.0 (+ (`self.Armor`) 50.0)))
        (else (set `self.Nades` (+ (`self.Nades`) 2)))))))
(event `Take Gun`
  (params (Class :type "%(wb)s Class Reference") (Level :type Integer))
  (message `%(h)s.Add Weapon Class` self Class)
  (bind (_got _gun) (`self.Is Weapon Already Owned` Class))
  (if _got
    (set `%(wb)s.Tier` _gun (`KismetMathLibrary.Max` Level (`%(wb)s.Tier` _gun)))
    (if (>= Level 1) (set `%(wb)s.Scope` _gun true)) (if (>= Level 2) (set `%(wb)s.Mags` _gun true)) (if (>= Level 3) (set `%(wb)s.Grip` _gun true)) (if (>= Level 4) (set `%(wb)s.Supp` _gun true))
    ; the weapon chosen in the lobby comes once with the extra chosen there
    (if (and (not (`self.Used`)) (== (`%(wb)s.Kind` _gun) (`self.Gun`)))
      (set `self.Used` true)
      (if (== (`self.Extra`) 0) (set `%(wb)s.Scope` _gun true)) (if (== (`self.Extra`) 1) (set `%(wb)s.Supp` _gun true)) (if (== (`self.Extra`) 2) (set `%(wb)s.Mags` _gun true)) (if (== (`self.Extra`) 3) (set `%(wb)s.Grip` _gun true)))
    (`%(wb)s.Fit` _gun)
    (set `self.GotKind` (`%(wb)s.Kind` _gun)) (set `self.GotTier` (`%(wb)s.Tier` _gun)) (set `self.GotAt` %(now)s)))
(event `Buy`
  (params (Key :type Integer))
  (set `self.Pay` -1)
  (bind _bw (`self.Current Weapon`))
  %(prices)s
  (if (or (< (`self.Pay`) 0) (> (`self.Pay`) (`self.Cash`)))
    (set `self.Nope` %(now)s) %(no)s
    (else
      (set `self.Cash` (- (`self.Cash`) (`self.Pay`))) (set `self.Paid` %(now)s) %(buy)s
      (if (== Key 0) (set `%(wb)s.Tier` _bw (+ (`%(wb)s.Tier` _bw) 1)))
      (if (== Key 1) (set `%(wb)s.Scope` _bw true)) (if (== Key 2) (set `%(wb)s.Supp` _bw true)) (if (== Key 3) (set `%(wb)s.Mags` _bw true)) (if (== Key 4) (set `%(wb)s.Grip` _bw true))
      (if (< Key 5) (`%(wb)s.Fit` _bw))
      (if (== Key 5) (`self.Take` 0)) (if (== Key 6) (`self.Take` 2)) (if (== Key 7) (`self.Take` 1))
      (if (== Key 8) (set `self.Used` false) (`self.Take Gun` %(mine)s 1)))))
(event `Choose`
  (params (Kind :type Integer) (What :type Integer))
  (set `self.Gun` Kind) (set `self.Extra` What) %(ping2)s
  (bind (_sg _sgok) (cast `%(save)s` (`GameplayStatics.CreateSaveGameObject` "%(save)s.BP_RaananaSave_C") :!pure true))
  (if _sgok (set `%(save)s.Gun` _sg Kind) (set `%(save)s.Extra` _sg What) (`GameplayStatics.SaveGameToSlot` _sg "Raanana" 0)))
(event `%(h)s.Add Weapon Class`
  (params (`Weapon Class`))
  (bind (_had _old) (`self.Is Weapon Already Owned` `Weapon Class`))
  %(pick2)s
  (if _had (set `%(wb)s.Reserve` _old (+ (`%(wb)s.Reserve` _old) (* 2 (`%(wb)s.Mag Size` _old))))
    (else (`parent.Add Weapon Class` `Weapon Class`))))
(event `%(h)s.Add Weapon Recoil`
  (params (Recoil))
  (set `self.KickP` (+ (`self.KickP`) (* (* %(KickUp)s (select `bool` %(Grip)s :`true` 0.62 :`false` 1.0)) (* (`KismetMathLibrary.RandomFloatInRange` 0.8 1.2) (- 1.0 (+ (* 0.25 (`self.Ads`)) (* 0.2 (`self.Duck`))))))))
  (set `self.KickY` (+ (`self.KickY`) (* (* %(KickSide)s (select `bool` %(Grip)s :`true` 0.7 :`false` 1.0)) (`KismetMathLibrary.RandomFloatInRange` -1.0 1.0))))
  (set `self.Bloom` (`KismetMathLibrary.FMin` 1.0 (+ (`self.Bloom`) 0.16)))
  (set `self.ShotAt` %(now)s))
(event `self.ReceiveAnyDamage`
  (params (Damage) (DamageType) (InstigatedBy) (DamageCauser))
  (if (`KismetSystemLibrary.IsValid` InstigatedBy)
    ; a bot's bullet does less than the player's, and armour takes most of it
    (bind _d (* 0.45 Damage))
    (bind _a (`KismetMathLibrary.FMin` (`self.Armor`) (* 0.6 _d)) )
    (bind _left (`KismetMathLibrary.FMax` 0.0 (- _d (`KismetMathLibrary.FMin` (`self.Armor`) (* 0.6 _d)))) )
    (set `self.HurtAt` %(now)s)
    (set `self.HurtFrom` (`Actor.K2_GetActorLocation` (`Controller.K2_GetPawn` InstigatedBy)))
    (bind (_foe _fok) (cast `%(npc)s` (`Controller.K2_GetPawn` InstigatedBy) :!pure true))
    (if _fok (set `self.KilledBy` (`%(npc)s.No` _foe)) (set `self.KilledHow` (`%(wb)s.Kind` (`%(npc)s.Weapon` _foe))))
    %(hurt)s
    (`parent.ReceiveAnyDamage` _left DamageType InstigatedBy DamageCauser)
    (set `self.Armor` (`KismetMathLibrary.FMax` 0.0 (- (`self.Armor`) (* 0.6 _d))))
    (else (set `self.KilledBy` -1) (`parent.ReceiveAnyDamage` Damage DamageType InstigatedBy DamageCauser))))
(event `self.ReceiveTick`
  (params (DeltaSeconds))
  (bind _pc (`GameplayStatics.GetPlayerController` 0))
  (bind _m (`self.CharacterMovement`))
  (bind _armed (`KismetSystemLibrary.IsValid` (`self.Current Weapon`)))
  (bind _speed (`KismetMathLibrary.VSizeXY` (`self.GetVelocity`)))
  (if (not (`self.Is Dead`))
    ; --- the big map: M; the mouse moves a cursor on it, a click puts a mark there. Without the map the wheel button marks the place looked at.
    (if %(mk)s (`self.Show Map` (not (`self.MapOpen`))))
    (if (`self.MapOpen`)
      (bind (_dx _dy) (`PlayerController.GetInputMouseDelta` _pc))
      (set `self.Cursor` (`KismetMathLibrary.MakeVector` (`KismetMathLibrary.FClamp` (+ (.x (`self.Cursor`)) (* 0.006 _dx)) -1.0 1.0) (`KismetMathLibrary.FClamp` (- (.y (`self.Cursor`)) (* 0.006 _dy)) -1.0 1.0) 0.0))
      (if (or %(lmbhit)s %(mmb)s) (`self.Set Mark` (`KismetMathLibrary.MakeVector` (+ %(cx)s (* %(half)s (.x (`self.Cursor`)))) (+ %(cz)s (* %(half)s (.y (`self.Cursor`)))) 0.0)))
      (elif %(mmb)s
        (bind _eye0 (`PlayerCameraManager.GetCameraLocation` (`GameplayStatics.GetPlayerCameraManager` 0)))
        (bind (_far _farok) (`KismetSystemLibrary.LineTraceSingle` _eye0 (+ _eye0 (* (`KismetMathLibrary.GetForwardVector` (`self.GetControlRotation`)) 150000.0))))
        (bind (_bh _io _ti _di _lo _spot) (`GameplayStatics.BreakHitResult` _far))
        (if _farok (`self.Set Mark` _spot))))
    ; --- hand grenade
    (if (and %(g)s (and (> (`self.Nades`) 0) (not (`self.MapOpen`))))
      (set `self.Nades` (- (`self.Nades`) 1)) %(throw)s
      (bind _rot0 (`self.GetControlRotation`))
      (bind _throw (`KismetMathLibrary.MakeRotator` 0.0 (+ 7.0 (.pitch _rot0)) (.yaw _rot0)))
      (`|SpawnActorFromClass` "%(frag)s.BP_RaananaFrag_C" (`KismetMathLibrary.MakeTransform` (+ (`SceneComponent.K2_GetComponentLocation` (`self.FirstPersonCamera`)) (* (`KismetMathLibrary.GetForwardVector` _rot0) 90.0)) _throw) "AlwaysSpawn" "MultiplyWithRoot" self (`self.Player Tag`) self))
    ; --- over a low wall: Space in front of something 50 to 240 cm high
    (if (and %(space)s (and (<= (`self.Vault`) 0.0) (not (`self.MapOpen`))))
      (bind _me0 (`self.K2_GetActorLocation`))
      (bind _fw (`self.GetActorForwardVector`))
      (bind (_front _frontok) (`KismetSystemLibrary.LineTraceSingle` (- _me0 (0 0 35)) (+ (- _me0 (0 0 35)) (* _fw 105.0)) "TraceTypeQuery1" false (`|MakeArray` self)))
      (if _frontok
        (bind _over (+ (+ _me0 (* _fw 115.0)) (0 0 150)))
        (bind (_tophit _topok) (`KismetSystemLibrary.LineTraceSingle` _over (- _over (0 0 205)) "TraceTypeQuery1" false (`|MakeArray` self)))
        (bind (_bh2 _inside _ti2 _di2 _lo2 _top) (`GameplayStatics.BreakHitResult` _tophit))
        (if (and _topok (not _inside))
          (set `self.VFrom` _me0) (set `self.VTo` (+ _top (0 0 100))) (set `self.Vault` 0.001))))
    (if (> (`self.Vault`) 0.0)
      (set `self.Vault` (+ (`self.Vault`) (/ DeltaSeconds 0.45)))
      (bind _up (`KismetMathLibrary.FMin` 1.0 (* 1.7 (`self.Vault`))))
      (bind _on (`KismetMathLibrary.FClamp` (/ (- (`self.Vault`) 0.5) 0.5) 0.0 1.0))
      (set `MovementComponent.Velocity` _m (0 0 0))
      (`self.K2_SetActorLocation` (`KismetMathLibrary.MakeVector` (`KismetMathLibrary.Lerp` (.x (`self.VFrom`)) (.x (`self.VTo`)) _on) (`KismetMathLibrary.Lerp` (.y (`self.VFrom`)) (.y (`self.VTo`)) _on) (`KismetMathLibrary.Lerp` (.z (`self.VFrom`)) (.z (`self.VTo`)) _up)) false true)
      (if (>= (`self.Vault`) 1.0) (set `self.Vault` 0.0)))
    ; --- the lobby: 1 to 8 choose the weapon that will wait at the landing, 9 what comes with it
    (if (`self.Lob`)
      %(pickgun)s
      (if %(k9)s (`self.Choose` (`self.Gun`) (`KismetMathLibrary.Percent_IntInt` (+ (`self.Extra`) 1) 4))))
    ; --- the upgrade bench (halls.py says when the player stands at one): E opens and closes it, 1 to 9 buy
    (if (> (- %(now)s (`self.BenchAt`)) 0.3) (set `self.Shop` false)
      (elif (and %(ek)s (not (`self.MapOpen`))) (set `self.Shop` (not (`self.Shop`)))
        (elif (`self.Shop`) %(buys)s)))
    ; --- which weapon: 1 to 6
    (set `self.Wanted` -1)
    (if (not (or (`self.Shop`) (`self.Lob`)))
    (if %(k1)s (set `self.Wanted` 0) (elif %(k2)s (set `self.Wanted` 1) (elif %(k3)s (set `self.Wanted` 2) (elif %(k4)s (set `self.Wanted` 3) (elif %(k5)s (set `self.Wanted` 4) (elif %(k6)s (set `self.Wanted` 5) (elif %(k7)s (set `self.Wanted` 6) (elif %(k8)s (set `self.Wanted` 7))))))))))
    (if (and (>= (`self.Wanted`) 0) (< (`self.Wanted`) (`KismetArrayLibrary.Array_Length` (`self.Owned Weapons`))))
      (if (!= (`|GetArrayItem` (`self.Owned Weapons`) (`self.Wanted`)) (`self.Current Weapon`))
        (`%(wb)s.Deactivate Weapon` (`self.Current Weapon`))
        (set `self.Current Weapon` (`|GetArrayItem` (`self.Owned Weapons`) (`self.Wanted`)))
        (`%(wb)s.Activate Weapon` (`self.Current Weapon`) (`self.Player Tag`))))
    ; a weapon just taken in hand
    (if (and _armed (!= (`self.Current Weapon`) (`self.Last`)))
      (set `self.Last` (`self.Current Weapon`)) (set `self.Reloading` false) %(busy0)s
      (if (not %(Owned)s) (`%(wb)s.Fit` (`self.Current Weapon`)) %(full)s %(owned1)s %(res)s (set `%(wb)s.Aim Variance` (`self.Current Weapon`) 0.0)))
    ; --- body
    (set `self.Running` (and %(shift)s (and %(w)s (and (not %(rmb)s) (and (not %(lmb)s) (and (not (`self.Healing`)) (> _speed 50.0)))))))
    (if %(c)s
      (if (and (`self.Running`) (<= (`self.Slide`) 0.0)) (set `self.Slide` 0.9) %(slide)s
        (else (set `self.Low` (not (`self.Low`))))))
    (if (> (`self.Slide`) 0.0) (set `self.Slide` (- (`self.Slide`) DeltaSeconds)) (`self.AddMovementInput` (`self.GetActorForwardVector`) 1.0 false))
    (if %(space)s (set `self.Slide` 0.0))
    (if (or (`self.Running`) %(space)s) (set `self.Low` false))
    (if (or (`self.Low`) (or %(ctrl)s (> (`self.Slide`) 0.0))) (`self.Crouch`) (else (`self.UnCrouch`)))
    (set `CharacterMovementComponent.MaxWalkSpeed` _m (select `bool` (`self.Running`) :`true` 720.0 :`false` (* (- 480.0 (* 180.0 (`self.Ads`))) (select `bool` (`self.Healing`) :`true` 0.5 :`false` 1.0))))
    (set `CharacterMovementComponent.MaxWalkSpeedCrouched` _m (select `bool` (> (`self.Slide`) 0.0) :`true` (+ 320.0 (* 750.0 (`self.Slide`))) :`false` (- 240.0 (* 80.0 (`self.Ads`)))))
    (set `self.Run` (`KismetMathLibrary.FInterpTo` (`self.Run`) (select `bool` (`self.Running`) :`true` 1.0 :`false` 0.0) DeltaSeconds 9.0))
    (set `self.Duck` (`KismetMathLibrary.FInterpTo` (`self.Duck`) (select `bool` (`self.bIsCrouched`) :`true` 1.0 :`false` 0.0) DeltaSeconds 11.0))
    (set `self.Ads` (`KismetMathLibrary.FInterpTo_Constant` (`self.Ads`) (select `bool` (and (and _armed %(rmb)s) (and (not (`self.Reloading`)) (and (not (`self.Healing`)) (not (`NavMovementComponent.IsFalling` _m))))) :`true` 1.0 :`false` 0.0) DeltaSeconds 6.0))
    ; --- footsteps
    (if (and (> _speed 60.0) (and (<= (`self.Slide`) 0.0) (not (`NavMovementComponent.IsFalling` _m)))) (set `self.Stride` (+ (`self.Stride`) (* _speed DeltaSeconds))))
    (if (> (`self.Stride`) (+ 165.0 (* 75.0 (`self.Run`))))
      (set `self.Stride` 0.0)
      (`GameplayStatics.PlaySound2D` (select `int` (`KismetMathLibrary.RandomInteger` 4) :`0` %(s0)s :`1` %(s1)s :`2` %(s2)s :`3` %(s3)s :!type "SoundBase Object Reference") (- 0.5 (* 0.35 (`self.Duck`)))))
    ; --- magazine
    (if _armed
      (if (and (not (`self.Reloading`)) (and (not (`self.Healing`)) (and (> %(Reserve)s 0) (or (and %(r)s (< %(bul)s %(mag)s)) (and (<= %(bul)s 0) (> (- %(now)s (`self.ShotAt`)) 0.25))))))
        (set `self.Reloading` true) (set `self.ReloadLeft` %(ReloadTime)s) %(busy1)s
        (`GameplayStatics.PlaySound2D` %(rel)s 0.8 (/ 1.9 %(ReloadTime)s))
        (`AnimInstance.PlaySlotAnimationAsDynamicMontage` :`self` (`SkeletalMeshComponent.GetAnimInstance` (`self.FirstPersonMesh`)) :`Asset` (select `bool` (== %(Kind)s 1) :`true` "/Game/Characters/Mannequins/Anims/Pistol/MM_Pistol_Reload.MM_Pistol_Reload" :`false` "/Game/Characters/Mannequins/Anims/Rifle/MM_Rifle_Reload.MM_Rifle_Reload" :!type "AnimSequenceBase Object Reference") :`SlotNodeName` "Arms" :`BlendInTime` 0.2 :`BlendOutTime` 0.25 :`InPlayRate` (/ (select `bool` (== %(Kind)s 1) :`true` 2.0 :`false` 2.2) %(ReloadTime)s)))
      (if (and (<= %(bul)s 0) (and %(lmbhit)s (<= %(Reserve)s 0))) %(empty)s)
      (if (`self.Reloading`)
        (set `self.ReloadLeft` (- (`self.ReloadLeft`) DeltaSeconds))
        (if (<= (`self.ReloadLeft`) 0.0)
          (set `self.Reloading` false) %(busy0b)s
          (set `self.Wanted` (`KismetMathLibrary.Min` (- %(mag)s %(bul)s) %(Reserve)s))
          %(fill)s %(drain)s
          (if %(lmb)s (`%(wb)s.Start Firing` (`self.Current Weapon`))))))
    ; --- bandage: 3 seconds, 60 health
    (if (and %(hk)s (and (> (`self.Meds`) 0) (and (not (`self.Healing`)) (and (not (`self.Reloading`)) (< (`self.Current HP`) (`self.Max HP`))))))
      (set `self.Healing` true) (set `self.HealLeft` 3.0) %(heal)s (if _armed %(busy1b)s))
    (if (`self.Healing`)
      (set `self.HealLeft` (- (`self.HealLeft`) DeltaSeconds))
      (if (<= (`self.HealLeft`) 0.0)
        (set `self.Healing` false) (set `self.Meds` (- (`self.Meds`) 1)) (set `self.Current HP` (`KismetMathLibrary.FMin` (`self.Max HP`) (+ (`self.Current HP`) 60.0)))
        (if _armed %(busy0c)s)))
    ; --- recoil: a quick kick, most of it comes back when the finger is off the trigger
    (bind _q (`KismetMathLibrary.FMin` 1.0 (* 20.0 DeltaSeconds)))
    (bind _back (select `bool` (> (- %(now)s (`self.ShotAt`)) 0.16) :`true` (* (`self.Climb`) (`KismetMathLibrary.FMin` 1.0 (* 7.0 DeltaSeconds))) :`false` 0.0))
    (bind _rot (`self.GetControlRotation`))
    (if (> (+ (`KismetMathLibrary.Abs` (`self.KickP`)) (+ (`KismetMathLibrary.Abs` (`self.KickY`)) (`self.Climb`))) 0.002)
      (`Controller.SetControlRotation` _pc (`KismetMathLibrary.MakeRotator` 0.0 (`KismetMathLibrary.FClamp` (- (+ (`KismetMathLibrary.NormalizeAxis` (.pitch _rot)) (* (`self.KickP`) _q)) _back) -88.0 88.0) (+ (.yaw _rot) (* (`self.KickY`) _q))))
      (set `self.Climb` (* (- 1.0 (select `bool` (> (- %(now)s (`self.ShotAt`)) 0.16) :`true` (`KismetMathLibrary.FMin` 1.0 (* 7.0 DeltaSeconds)) :`false` 0.0)) (`self.Climb`)))
      (set `self.Climb` (+ (`self.Climb`) (* 0.6 (* (`self.KickP`) _q))))
      (set `self.KickP` (* (`self.KickP`) (- 1.0 _q))) (set `self.KickY` (* (`self.KickY`) (- 1.0 _q))))
    (set `self.Bloom` (`KismetMathLibrary.FMax` 0.0 (- (`self.Bloom`) (* 1.6 DeltaSeconds))))
    (if _armed
      (bind _shake (+ 1.0 (+ (`self.Bloom`) (+ (* 0.0022 _speed) (- (select `bool` (`NavMovementComponent.IsFalling` _m) :`true` 2.0 :`false` 0.0) (* 0.35 (`self.Duck`)))))))
      (set `self.Spread` (* _shake (`KismetMathLibrary.Lerp` (* %(SpreadHip)s (select `bool` %(Grip)s :`true` 0.75 :`false` 1.0)) (* %(SpreadAds)s (select `bool` %(Scope)s :`true` 0.6 :`false` 1.0)) (`self.Ads`)))))
    (if _armed (set `%(wb)s.Busy` (`self.Current Weapon`) (or (`self.Reloading`) (or (`self.Healing`) (or (or (`self.Shop`) (`self.MapOpen`)) (> (`self.Vault`) 0.0))))))
    ; --- eyes: down when crouching, onto the sight line when aiming, up a little when running (the weapon sinks)
    (`SceneComponent.K2_SetRelativeLocation` (`self.FirstPersonMesh`) (`KismetMathLibrary.MakeVector` 0.0 0.0 (* -52.0 (`self.Duck`))) false false)
    (`SceneComponent.K2_SetRelativeLocation` (`self.FirstPersonCamera`) (`self.Eye`) false false)
    (bind _eye (+ (`SceneComponent.K2_GetComponentLocation` (`self.FirstPersonCamera`)) (`KismetMathLibrary.MakeVector` 0.0 0.0 (* 7.0 (`self.Run`)))) )
    (if _armed
      (bind _sight (`KismetMathLibrary.TransformLocation` (`SceneComponent.K2_GetComponentToWorld` (`%(wb)s.FP_Weapon` (`self.Current Weapon`))) (`KismetMathLibrary.SelectVector` (+ %(Rail)s (0 -24 3.8)) %(Sight)s (and %(Scope)s (and (!= %(Kind)s 2) (!= %(Kind)s 3))))))
      (bind _e (* (* (`self.Ads`) (`self.Ads`)) (- 3.0 (* 2.0 (`self.Ads`)))))
      (bind _to (`KismetMathLibrary.VLerp` _eye _sight _e))
      (`SceneComponent.K2_SetWorldLocation` (`self.FirstPersonCamera`) _to false false)
      (`CameraComponent.SetFieldOfView` (`self.FirstPersonCamera`) (`KismetMathLibrary.Lerp` (+ 90.0 (* 6.0 (`self.Run`))) (* %(AdsFov)s (select `bool` (and %(Scope)s (and (!= %(Kind)s 2) (!= %(Kind)s 8))) :`true` 0.8 :`false` 1.0)) _e))
      ; through the scope only the picture is seen
      (bind _glass (and (== %(Kind)s 2) (> (`self.Ads`) 0.9)))
      (`self.SetActorHiddenInGame` (`self.Current Weapon`) _glass)
      (`SceneComponent.SetHiddenInGame` (`self.FirstPersonMesh`) _glass false)
      (else (`SceneComponent.SetHiddenInGame` (`self.FirstPersonMesh`) false false)))))'''
KEYS_ = ('One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven', 'Eight', 'Nine'); CLS = {v[0]: k for k, v in SPEC.items()}; CLS[6] = CLS[0]
make('BP_RaananaSave', unreal.SaveGame, (('Gun', i), ('Extra', i))); done(O + 'BP_RaananaSave')
fill = dict(v=V, o=O, wb=WB, h=HOLD, mac=MAC, now=NOW, kill=flat('kill', .8), hit=flat('hit', .8), pick=flat('pick', .7), pick2=flat('pick', .7), hurt=flat('hurt', .8), ping=flat('ping', .7), empty=flat('empty', .8), heal=flat('heal', .7), rel=snd('reload'),
    bul=W('Current Bullets'), mag=W('Mag Size'), busy0=setw('Busy', 'false'), full=setw('Current Bullets', W('Mag Size')), busy0b=setw('Busy', 'false'), busy0c=setw('Busy', 'false'), busy1=setw('Busy', 'true'), busy1b=setw('Busy', 'true'), owned1=setw('Owned', 'true'), res=setw('Reserve', '(* 2 %s)' % W('Mag Size')),
    fill=setw('Current Bullets', '(+ %s (`self.Wanted`))' % W('Current Bullets')), drain=setw('Reserve', '(- %s (`self.Wanted`))' % W('Reserve')),
    k1=hit('One'), k2=hit('Two'), k3=hit('Three'), k4=hit('Four'), k5=hit('Five'), k6=hit('Six'), k7=hit('Seven'), k8=hit('Eight'), k9=hit('Nine'), ek='(or (`PlayerController.WasInputKeyJustPressed` _pc "E") (`KismetStringLibrary.Contains` (`self.Press`) "Open;"))', start=arms.START, kpay=arms.KILL, save=O + 'BP_RaananaSave', no=flat('no', .7), buy=flat('buy', .8), ping2=flat('ping', .5),
    pickgun=' '.join('(if %s (`self.Choose` %d (`self.Extra`)))' % (hit(k), v) for k, v in zip(KEYS_, arms.KINDS)), buys=' '.join('(if %s (`self.Buy` %d))' % (hit(k), n) for n, k in enumerate(KEYS_)),
    mine='(select `int` (`self.Gun`) %s :!type "%s Class Reference")' % (' '.join(':`%d` "%s.%s_C"' % (n, q, q.split('/')[-1]) for n, q in sorted(CLS.items())), WB),
    prices='\n  '.join('(if (== Key %d) (if %s (set `self.Pay` %s)))' % (n, ok, pr) if '_bw' not in ok else '(if (== Key %d) (if (`KismetSystemLibrary.IsValid` _bw) (if %s (set `self.Pay` %s))))' % (n, ok, pr) for n, (kk, w_, p_, pr, ok) in enumerate(arms.shop(lambda n: '(`self.%s`)' % n, lambda n: '(`%s.%s` _bw)' % (WB, n), '(`KismetSystemLibrary.IsValid` _bw)'))),
    mk=hit('M'), g=hit('G'), mmb=hit('MiddleMouseButton'), slide=flat('slide', .7), throw=flat('throw', .8), frag=O + 'BP_RaananaFrag', npc=NPC, cx='%.1f' % (CX * 100), cz='%.1f' % (CZ * 100), half='%.1f' % (HALF * 100), hk=hit('H'), r=hit('R'), c=hit('C'), space=hit('SpaceBar'), ctrl=key('LeftControl'), shift=key('LeftShift'), w=key('W'), rmb=key('RightMouseButton'), lmb=key('LeftMouseButton'), lmbhit=hit('LeftMouseButton'),
    **{'s%d' % k: snd('step%d' % k) for k in range(4)}, **{k: W(k) for k in ('KickUp', 'KickSide', 'Owned', 'Reserve', 'ReloadTime', 'Kind', 'SpreadHip', 'SpreadAds', 'Sight', 'AdsFov', 'Grip', 'Scope', 'Rail')})
write(SOL, SOLDIER % fill); B.compile_blueprint(sol)
c = cdo(SOL); c.set_editor_property('Max HP', 100.0); c.set_editor_property('Current HP', 100.0); k = c.get_editor_property('primary_actor_tick'); k.set_editor_property('start_with_tick_enabled', True); k.set_editor_property('can_ever_tick', True) if hasattr(k, 'can_ever_tick') else None; k.set_editor_property('tick_group', unreal.TickingGroup.TG_POST_PHYSICS); c.set_editor_property('primary_actor_tick', k)
m = c.get_editor_property('character_movement'); n = m.get_editor_property('nav_agent_props'); n.set_editor_property('can_crouch', True); m.set_editor_property('nav_agent_props', n); m.set_editor_property('max_acceleration', 3600.0); m.set_editor_property('max_step_height', 40.0); m.set_editor_property('crouched_half_height', 60.0); done(SOL)
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'loot.py'), encoding='utf8').read(), 'loot.py', 'exec'), globals())   # weapons, chests and supplies on the ground
# --- bots
write(NPC, '''(event `self.ReceiveAnyDamage`
  (params (Damage) (DamageType) (InstigatedBy) (DamageCauser))
  (if (> (`self.Current HP`) 0.0)
    (bind (_ball _bok) (cast `%(pb)s` DamageCauser :!pure true))
    (set `self.Head` false)
    (if _bok (set `self.Head` (and (not (`%(pb)s.Explode on Hit` _ball)) (> (- (.z (`Actor.K2_GetActorLocation` DamageCauser)) (.z (`self.K2_GetActorLocation`))) 58.0))))
    ; bots hurt each other half as much, so that some are left for the end
    (bind _mine (or (not _bok) (== InstigatedBy (`GameplayStatics.GetPlayerController` 0))))
    (set `self.Hit` (* Damage (* (select `bool` (`self.Head`) :`true` 2.0 :`false` 1.0) (select `bool` _mine :`true` 1.0 :`false` 0.5))))
    (set `self.Current HP` (- (`self.Current HP`) (`self.Hit`)))
    (bind (_me _mok) (cast `%(sol)s` (`GameplayStatics.GetPlayerPawn` 0) :!pure true))
    (if (and _mok (and (`KismetSystemLibrary.IsValid` InstigatedBy) (== InstigatedBy (`GameplayStatics.GetPlayerController` 0))))
      (`%(sol)s.Landed Hit` _me (<= (`self.Current HP`) 0.0) (`self.Head`) (`self.Hit`) (+ (`self.K2_GetActorLocation`) (0 0 95))))
    (if (<= (`self.Current HP`) 0.0)
      (`KismetArrayLibrary.Array_RemoveItem` (`self.Tags`) "Player")
      ; who did it, for the list on the screen: 0 the player, -1 the zone, otherwise the number of a bot
      (set `self.Killer` -1) (set `self.How` 0)
      (if (and _mok (`KismetSystemLibrary.IsValid` InstigatedBy))
        (if (== InstigatedBy (`GameplayStatics.GetPlayerController` 0))
          (set `self.Killer` 0)
          (if (`KismetSystemLibrary.IsValid` (`%(sol)s.Current Weapon` _me)) (set `self.How` (`%(wb)s.Kind` (`%(sol)s.Current Weapon` _me))))
          (if _bok (if (`%(pb)s.Explode on Hit` _ball) (set `self.How` 6)))
          (else
            (bind (_foe _fok) (cast `%(npc)s` (`Controller.K2_GetPawn` InstigatedBy) :!pure true))
            (if _fok (set `self.Killer` (`%(npc)s.No` _foe)) (set `self.How` (`%(wb)s.Kind` (`%(npc)s.Weapon` _foe)))))))
      (if _mok
        (`KismetArrayLibrary.Array_Add` (`%(sol)s.FeedA` _me) (`self.Killer`)) (`KismetArrayLibrary.Array_Add` (`%(sol)s.FeedB` _me) (`self.No`))
        (`KismetArrayLibrary.Array_Add` (`%(sol)s.FeedK` _me) (`self.How`)) (`KismetArrayLibrary.Array_Add` (`%(sol)s.FeedT` _me) %(now)s))
      ; it leaves its weapon and ammunition, sometimes a bandage
      (bind _left %(gun)s) (`%(gp)s.Dress` _left (`%(wb)s.Kind` (`self.Weapon`)) %(level)s)
      (bind _left2 %(loot)s) (`%(lt)s.Dress` _left2 (`KismetMathLibrary.RandomInteger` 2))
      ; whoever was shooting at this bot looks for someone else
      (for _x (`GameplayStatics.GetAllActorsOfClass` "%(ai)s.BP_ShooterAIController_C")
        (bind (_ctl _cok) (cast `%(ai)s` _x :!pure true))
        (if _cok (if (== (`%(ai)s.Current Target Enemy` _ctl) self)
          (`%(ai)s.Clear Current Target` _ctl) (`AIController.K2_ClearFocus` _ctl) (`BrainComponent.RestartLogic` (`%(ai)s.StateTreeAI` _ctl)))))
      (`self.Die`))))''' % dict(ai=V + 'AI/BP_ShooterAIController', pb=PB, sol=SOL, o=O, npc=NPC, wb=WB, gp=GP, lt=LT, now=NOW, level='(select `int` (`KismetMathLibrary.RandomInteger` 5) :`0` 0 :`1` 0 :`2` 1 :`3` 1 :`4` 2)', gun=SPAWN(GP, '(`self.K2_GetActorLocation`)'), loot=SPAWN(LT, '(+ (`self.K2_GetActorLocation`) (120 40 0))')))
c = cdo(NPC); c.set_editor_property('Aim Variance Half Angle', 3.5); done(NPC)
AI = V + 'AI/BP_ShooterAIController'; cdo(AI).set_editor_property('Team Tag', 'Player'); done(AI)   # the bots look for whatever carries this tag: now each other too
LOS = V + 'AI/StateTree/StateTreeCondition_HasLineOfSightToTarget'; t = str(D.call_method('Read', (LOS + '.' + LOS.split('/')[-1], 'ReceiveTestCondition')).get_editor_property('dsl')); a = '(if (not (`KismetSystemLibrary.IsValid` (`self.Target`)))'
if 'Dead' not in t: assert a in t, t[:600]; write(LOS, t.replace(a, '(if (or (not (`KismetSystemLibrary.IsValid` (`self.Target`))) (`Actor.ActorHasTag` (`self.Target`) "Dead"))'), 'ReceiveTestCondition'); done(LOS)
# --- keys: Q changes weapon (Shift runs)
im = unreal.load_asset('/Game/Variant_Shooter/Input/IMC_Weapons'); q = unreal.load_asset('/Game/Variant_Shooter/Input/Actions/IA_SwapWeapon'); K = unreal.Key()
def keyed(n): k = unreal.Key(); k.import_text(n); return k
im.unmap_key(q, keyed('LeftShift')); im.unmap_key(q, keyed('Q')); im.map_key(q, keyed('Q')); log('RULES keys saved %s' % L.save_loaded_asset(im))
gm = cdo(O + 'BP_RaananaGameMode') if L.does_asset_exist(O + 'BP_RaananaGameMode') else None
if gm: gm.set_editor_property('default_pawn_class', cls(SOL)); L.save_asset(O + 'BP_RaananaGameMode', False)
log('RULES soldier done')
