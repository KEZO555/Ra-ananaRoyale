# Four soldiers (Microsoft Rocketbox, MIT, source-assets/chars) -> /Game/Raanana/Troops, with Epic's rifle and pistol animations moved onto their skeleton, and the bots dressed as them.
# Run by game_rules.py after soldier.py (needs a renderer). The import and the animations are made once; delete /Game/Raanana/Troops to make them again. Uniforms without flag and badges: tools/plain_uniform.py
import os, sys, unreal
L = unreal.EditorAssetLibrary; log = lambda s: unreal.log_warning('RULES troops ' + s); AT = unreal.AssetToolsHelpers.get_asset_tools(); mel = unreal.MaterialEditingLibrary
SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'source-assets', 'chars').replace('\\', '/'); O = '/Game/Raanana/Troops/'
MEN = {'Military_Male_01': 'sm002', 'Military_Male_03': 'sm004', 'Military_Male_04': 'sm005', 'Military_Female_01': 'sf003'}
def task(f, dest, name, ui=None):
    t = unreal.AssetImportTask()
    for p, v in (('filename', f), ('destination_path', dest), ('destination_name', name), ('replace_existing', True), ('automated', True), ('save', True)): t.set_editor_property(p, v)
    if ui: t.set_editor_property('options', ui)
    AT.import_asset_tasks([t]); return list(t.get_editor_property('imported_object_paths'))
# one material, dressed differently for each part
M = O + 'M_Troop'
if not L.does_asset_exist(M):
    m = AT.create_asset('M_Troop', O[:-1], unreal.Material, unreal.MaterialFactoryNew()); m.set_editor_property('used_with_skeletal_mesh', True)
    for n, prop, typ, y in (('Color', unreal.MaterialProperty.MP_BASE_COLOR, unreal.MaterialSamplerType.SAMPLERTYPE_COLOR, 0), ('Normal', unreal.MaterialProperty.MP_NORMAL, unreal.MaterialSamplerType.SAMPLERTYPE_NORMAL, 400)):
        e = mel.create_material_expression(m, unreal.MaterialExpressionTextureSampleParameter2D, -500, y); e.set_editor_property('parameter_name', n); e.set_editor_property('texture', unreal.load_asset('/Engine/EngineMaterials/DefaultNormal' if n == 'Normal' else '/Engine/EngineResources/DefaultTexture')); e.set_editor_property('sampler_type', typ); 
        if n == 'Normal': mel.connect_material_property(e, 'RGB', prop); continue
        t = mel.create_material_expression(m, unreal.MaterialExpressionVectorParameter, -500, 220); t.set_editor_property('parameter_name', 'Tint'); t.set_editor_property('default_value', unreal.LinearColor(1, 1, 1, 1))
        k = mel.create_material_expression(m, unreal.MaterialExpressionCustom, -250, 0); k.set_editor_property('code', 'float a = max(C.r, max(C.g, C.b)), b = min(C.r, min(C.g, C.b)); return lerp(C * T, C, smoothstep(.55, .7, (a - b) / max(a, .001)));'); k.set_editor_property('output_type', unreal.CustomMaterialOutputType.CMOT_FLOAT3)      # cloth takes the colour, skin does not
        ins = []
        for q in ('C', 'T'): z = unreal.CustomInput(); z.set_editor_property('input_name', q); ins.append(z)
        k.set_editor_property('inputs', ins); mel.connect_material_expressions(e, 'RGB', k, 'C'); mel.connect_material_expressions(t, '', k, 'T'); mel.connect_material_property(k, '', prop)
    c = mel.create_material_expression(m, unreal.MaterialExpressionConstant, -300, 250); c.set_editor_property('r', .8); mel.connect_material_property(c, '', unreal.MaterialProperty.MP_ROUGHNESS); mel.recompile_material(m); L.save_asset(M, False)
skel = None; meshes = []
for man, code in MEN.items():
    d = O + man; inst = {}
    for part in ('body', 'head', 'helmet', 'equipment'):
        for kind, f in (('Color', {'head': 'color', 'body': 'color_plain'}.get(part, 'color_acu')), ('Normal', 'normal')): 
            n = 'T_%s_%s_%s' % (man, part, kind)
            if not L.does_asset_exist(d + '/' + n):
                task('%s/%s/%s_%s_%s.tga' % (SRC, man, code, part, f), d, n); x = unreal.load_asset(d + '/' + n)
                if kind == 'Normal': x.set_editor_property('srgb', False); x.set_editor_property('compression_settings', unreal.TextureCompressionSettings.TC_NORMALMAP); x.set_editor_property('flip_green_channel', True)
                L.save_loaded_asset(x)
        i = unreal.load_asset(d + '/MI_' + part) or AT.create_asset('MI_' + part, d, unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew()); mel.set_material_instance_parent(i, unreal.load_asset(M))
        for kind in ('Color', 'Normal'): mel.set_material_instance_texture_parameter_value(i, kind, unreal.load_asset('%s/T_%s_%s_%s' % (d, man, part, kind)))
        mel.update_material_instance(i); L.save_loaded_asset(i); inst[part] = i
    if not L.does_asset_exist(d + '/SK_' + man):
        ui = unreal.FbxImportUI()
        for p, v in (('import_mesh', True), ('import_as_skeletal', True), ('mesh_type_to_import', unreal.FBXImportType.FBXIT_SKELETAL_MESH), ('import_materials', False), ('import_textures', False), ('import_animations', False), ('create_physics_asset', True), ('skeleton', skel)): ui.set_editor_property(p, v)
        log('import %s %s' % (man, task('%s/%s/%s.fbx' % (SRC, man, man), d, 'SK_' + man, ui)))
    k = unreal.load_asset(d + '/SK_' + man); mats = list(k.materials); names = [str(x.material_slot_name) for x in mats]
    for j, x in enumerate(mats):
        hit = next((p for p in inst if p in names[j].lower()), 'equipment')      # knife and pistol lie on the equipment's picture
        if hit: x.material_interface = inst[hit]; mats[j] = x
    k.set_editor_property('materials', mats); L.save_loaded_asset(k); skel = skel or k.skeleton; meshes.append(k)
    b = k.get_bounds(); log('%s slots %s skeleton %s height %.0f cm bottom %.0f' % (man, names, k.skeleton.get_name(), b.box_extent.z * 2, b.origin.z - b.box_extent.z))
# animations: Epic's skeleton -> theirs
ABP = {k: O + 'Anims/TR_ABP_TP_' + k for k in ('Rifle', 'Pistol')}
def rig(name, mesh):
    r = unreal.load_asset(O + name) or AT.create_asset(name, O[:-1], unreal.IKRigDefinition, unreal.IKRigDefinitionFactory()); c = unreal.IKRigController.get_controller(r); c.set_skeletal_mesh(mesh)
    log('rig %s auto %s, chains %s, root %s' % (name, c.apply_auto_generated_retarget_definition(), [str(x.chain_name) for x in c.get_retarget_chains()], c.get_retarget_root())); L.save_loaded_asset(r); return r
def biped(name, mesh):      # 3ds Max Biped bones, which Unreal does not recognise by itself
    r = unreal.load_asset(O + name) or AT.create_asset(name, O[:-1], unreal.IKRigDefinition, unreal.IKRigDefinitionFactory()); c = unreal.IKRigController.get_controller(r); c.set_skeletal_mesh(mesh)
    B = [str(x) for x in unreal.SkeletalMeshActor.static_class() and mesh.skeleton.get_reference_pose().get_bone_names()]; sq = lambda x: x.lower().replace('-', '').replace('_', '').replace(' ', ''); have = {sq(x): x for x in B}; bone = lambda x: have.get('bip01' + sq(x)); log('bones %s' % B[:14])
    [c.remove_retarget_chain(x.chain_name) for x in list(c.get_retarget_chains())]; c.set_retarget_root(bone('Pelvis')); top = max((x for x in ('Spine', 'Spine1', 'Spine2', 'Spine3') if bone(x)))
    C = [('Spine', 'Spine', top), ('Neck', 'Neck', 'Neck'), ('Head', 'Head', 'Head')]
    for side, k in (('Left', 'L '), ('Right', 'R ')):
        C += [(side + 'Clavicle', k + 'Clavicle', k + 'Clavicle'), (side + 'Arm', k + 'UpperArm', k + 'Hand'), (side + 'Leg', k + 'Thigh', k + 'Foot'), (side + 'Foot', k + 'Toe0', k + 'Toe0')]
        C += [(side + f, k + 'Finger%d' % j, k + 'Finger%d2' % j) for j, f in enumerate(('Thumb', 'Index', 'Middle', 'Ring', 'Pinky'))]
    for n, x, y in C:
        if bone(x) and bone(y): c.add_retarget_chain(n, bone(x), bone(y), '')
        else: log('no bones for %s' % n)
    log('biped chains %d root %s' % (len(c.get_retarget_chains()), c.get_retarget_root())); L.save_loaded_asset(r); return r
MN = unreal.load_asset('/Game/Characters/Mannequins/Meshes/SKM_Manny_Simple')
if not all(L.does_asset_exist(p) for p in ABP.values()):
    a, b = rig('IK_Manny', MN), biped('IK_Troop', meshes[0])
    R = unreal.load_asset(O + 'RTG_Troop') or AT.create_asset('RTG_Troop', O[:-1], unreal.IKRetargeter, unreal.IKRetargetFactory()); c = unreal.IKRetargeterController.get_controller(R); S_, T_ = unreal.RetargetSourceOrTarget.SOURCE, unreal.RetargetSourceOrTarget.TARGET
    c.set_ik_rig(S_, a); c.set_ik_rig(T_, b); c.set_preview_mesh(S_, MN); c.set_preview_mesh(T_, meshes[0]); c.get_num_retarget_ops() or c.add_default_ops(); c.assign_ik_rig_to_all_ops(S_, a); c.assign_ik_rig_to_all_ops(T_, b)
    c.auto_map_chains(unreal.AutoMapChainType.EXACT, True); c.auto_align_all_bones(T_); L.save_loaded_asset(R)
    out = unreal.IKRetargetBatchOperation.duplicate_and_retarget([L.find_asset_data('/Game/Variant_Shooter/Anims/ABP_TP_' + k) for k in ABP], MN, meshes[0], R, prefix='TR_', target_path=O + 'Anims', include_referenced_assets=True, overwrite_existing_files=True)
    log('retargeted %s' % [str(x.asset_name) for x in out])
    for x in out:      # the root of a Biped is at the hips: locked to its resting place it lifts the body off the ground
        q = unreal.load_asset(str(x.package_name))
        if isinstance(q, unreal.AnimSequence): q.set_editor_property('root_motion_root_lock', unreal.RootMotionRootLock.ANIM_FIRST_FRAME)
        if isinstance(q, unreal.AnimBlueprint): unreal.BlueprintEditorLibrary.compile_blueprint(q)
        L.save_asset(str(x.package_name), False)
    for q in ABP.values(): unreal.BlueprintEditorLibrary.compile_blueprint(unreal.load_asset(q)); log('%s saved %s' % (q, L.save_asset(q, False)))      # the list above leaves these two out
for p in ABP.values():      # the weapon pose covers the body from the spine up: Epic's name for that bone does not exist here; measured against the whole body, so the weapon points forward whatever the hips do
    q = unreal.load_asset(p)
    for gr in q.get_animation_graphs():
        for x in gr.get_graph_nodes_of_class(unreal.AnimGraphNode_LayeredBoneBlend, True):
            nd = x.get_editor_property('node'); t = nd.export_text()
            if 'Spine_01' in t or 'bMeshSpaceRotationBlend=False' in t: nd.import_text(t.replace('Spine_01', 'Bip01-Spine1').replace('bMeshSpaceRotationBlend=False', 'bMeshSpaceRotationBlend=True')); x.set_editor_property('node', nd); log('spine of %s: %s' % (p, 'Bip01-Spine1' in x.get_editor_property('node').export_text()))
    unreal.BlueprintEditorLibrary.compile_blueprint(q); L.save_asset(p, False)
# where the weapon sits: the same place against the hand as on Epic's body, measured in the aiming pose
X = unreal.AnimPoseExtensions; WS = unreal.AnimPoseSpaces.WORLD; e = unreal.AnimPoseEvaluationOptions(); ep = X.get_anim_pose_at_time(unreal.load_asset('/Game/Characters/Mannequins/Anims/Rifle/MF_Rifle_Idle_ADS'), .4, e); tp = X.get_anim_pose_at_time(unreal.load_asset(O + 'Anims/TR_MF_Rifle_Idle_ADS'), .4, e)
g = next(MN.get_socket_by_index(k) for k in range(MN.num_sockets()) if str(MN.get_socket_by_index(k).socket_name) == 'HandGrip_R'); h, t = X.get_bone_pose(ep, 'hand_r', WS), X.get_bone_pose(tp, 'Bip01-R-Hand', WS); ML = unreal.MathLibrary
grip = ML.compose_transforms(unreal.Transform(g.relative_location, g.relative_rotation, unreal.Vector(1, 1, 1)), h); grip = unreal.Transform(grip.translation - h.translation + t.translation, grip.rotation.rotator(), unreal.Vector(1, 1, 1)); rel = ML.make_relative_transform(grip, unreal.Transform(t.translation, t.rotation.rotator(), unreal.Vector(1, 1, 1)))
SM = unreal.get_editor_subsystem(unreal.SkeletalMeshEditorSubsystem)
for k in meshes:
    if k.find_socket('HandGrip_R'): SM.remove_socket(k, 'HandGrip_R')
    if not k.physics_asset: q = SM.create_physics_asset(k); L.save_loaded_asset(q); log('body for falling: %s' % q.get_path_name())
    SM.add_socket(k, 'HandGrip_R', 'Bip01-R-Hand', rel, False); L.save_loaded_asset(k, False); log('%s grip %s physics %s' % (k.get_name(), rel.translation, k.physics_asset and k.physics_asset.get_name()))
# --- the bots (feet on the ground; with a rifle the body turns 15 degrees, so that the barrel points forward): one of the four, in one of four shades
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); V = '/Game/Variant_Shooter/Blueprints/'; NPC = V + 'AI/BP_ShooterNPC'; WB = V + 'Pickups/BP_ShooterWeaponBase'; D = unreal.get_default_object(unreal.BlueprintDslToolset)
B = unreal.BlueprintEditorLibrary; full = lambda p: '"%s.%s"' % (p, p.split('/')[-1]); npc = unreal.load_asset(NPC)
SHADE = ((1, 1, 1), (1.25, 1.02, .7), (.62, .66, .42), (.5, .5, .52))
DSL = '''(event `self.ReceiveBeginPlay`
  (`parent.ReceiveBeginPlay`)
  (bind _body (`self.Mesh`))
  (`SkinnedMeshComponent.SetSkinnedAssetAndUpdate` _body (select `int` (`KismetMathLibrary.RandomInteger` 4) %s :!type "SkinnedAsset Object Reference") true)
  (set `self.Shade` (select `int` (`KismetMathLibrary.RandomInteger` 4) %s))
  %s
  (bind _gun (`|SpawnActorFromClass` (`self.Weapon Class`) (`self.GetTransform`) "Undefined" "MultiplyWithRoot" self self))
  (set `self.Weapon` _gun))
(event `%s.Attach Weapon Meshes`
  (params (Weapon :type "%s Object Reference") (`First Person Mesh` :type "SkeletalMeshComponent Object Reference") (`Third Person Mesh` :type "SkeletalMeshComponent Object Reference"))
  (bind _mesh (`self.Mesh`))
  (`self.K2_AttachToActor` Weapon self "None" "SnapToTarget" "SnapToTarget" "SnapToTarget" true)
  (`SceneComponent.K2_AttachToComponent` `First Person Mesh` (`self.FirstPersonMesh`) "HandGrip_R" "SnapToTarget" "SnapToTarget" "SnapToTarget" true)
  (`SceneComponent.K2_AttachToComponent` `Third Person Mesh` _mesh "HandGrip_R" "SnapToTarget" "SnapToTarget" "KeepRelative" true)
  (bind _yaw (select `bool` (== (`%s.Kind` Weapon) 1) :`true` -90.0 :`false` -105.0))
  (`SceneComponent.K2_SetRelativeLocationAndRotation` _mesh (`KismetMathLibrary.MakeVector` 0.0 0.0 -96.0) (`KismetMathLibrary.MakeRotator` 0.0 0.0 _yaw) false true)
  (`SkeletalMeshComponent.SetAnimInstanceClass` _mesh (select `bool` (== (`%s.Kind` Weapon) 1) :`true` "%s_C" :`false` "%s_C" :!type "AnimInstance Class Reference")))''' % (
    ' '.join(':`%d` %s' % (k, full(m.get_path_name().split('.')[0])) for k, m in enumerate(meshes)), ' '.join(':`%d` (`KismetMathLibrary.MakeVector` %s %s %s)' % (k, *map(float, c)) for k, c in enumerate(SHADE)),
    '\n  '.join('(bind _m%d (`PrimitiveComponent.CreateDynamicMaterialInstance` :`self` _body :`ElementIndex` %d)) (`MaterialInstanceDynamic.SetVectorParameterValue` _m%d "Tint" (`KismetMathLibrary.Conv_VectorToLinearColor` (`self.Shade`)))' % (k, k, k) for k in (0, 2, 3)),
    V + 'Pickups/BPI_WeaponHolder', WB, WB, WB, full(ABP['Pistol'])[1:-1], full(ABP['Rifle'])[1:-1])
if 'Shade' not in [str(x).split('.')[-1] for x in B.list_member_variable_names(npc)]: B.add_member_variable(npc, 'Shade', B.get_struct_type(unreal.Vector.static_struct())); B.compile_blueprint(npc)
cd = unreal.get_default_object(L.load_blueprint_class(NPC)); cd.mesh.set_editor_property('anim_class', L.load_blueprint_class(ABP['Rifle'])); cd.mesh.set_skinned_asset_and_update(meshes[0])
try: r = D.call_method('Write', (NPC + '.BP_ShooterNPC', DSL, 'EventGraph')); log('write bots: %s' % str(r)[:300])
except Exception as e: log('write bots: FAILED %s' % str(e)[:900].replace('\n', ' | '))
log('bots compiled %s' % B.compile_blueprint(npc)); L.save_asset(NPC, False)
