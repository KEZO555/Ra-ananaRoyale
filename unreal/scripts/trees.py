# Import unreal/trees/*.glb (tools/facade/build_trees.py) and plant data/trees-placed.json (plant_list.py) as instanced foliage.
# Console: py "<this file>" [plant] [save]     plant = only plant again (models already imported)
import os, sys, json, glob, unreal
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import ground   # real heights
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..')); SRC = os.path.join(ROOT, 'unreal', 'trees'); DST = '/Game/Trees'
EAL = unreal.EditorAssetLibrary; AT = unreal.AssetToolsHelpers.get_asset_tools(); MEL = unreal.MaterialEditingLibrary; MP = unreal.MaterialProperty
NAMES = ['palm', 'palm_dry', 'cypress', 'ficus', 'street', 'hedge', 'bush']
TRUNK = {'palm': (24, 420), 'palm_dry': (24, 420), 'cypress': (38, 420), 'ficus': (45, 330), 'street': (16, 420)}   # radius, height in cm
def task(f, dst, name=None):
    t = unreal.AssetImportTask()
    for k, v in (('filename', f), ('destination_path', dst), ('automated', True), ('replace_existing', True), ('save', True)): t.set_editor_property(k, v)
    if name: t.set_editor_property('destination_name', name)
    AT.import_asset_tasks([t])
def master(name, leaf):
    p = DST + '/' + name
    if EAL.does_asset_exist(p): return unreal.load_asset(p)
    m = AT.create_asset(name, DST, unreal.Material, unreal.MaterialFactoryNew()); m.set_editor_property('two_sided', leaf)
    tx = MEL.create_material_expression(m, unreal.MaterialExpressionTextureSampleParameter2D, -500, 0); tx.set_editor_property('parameter_name', 'Color')
    MEL.connect_material_property(tx, 'RGB', MP.MP_BASE_COLOR)
    r = MEL.create_material_expression(m, unreal.MaterialExpressionConstant, -300, 300); r.set_editor_property('r', .85); MEL.connect_material_property(r, '', MP.MP_ROUGHNESS)
    q = MEL.create_material_expression(m, unreal.MaterialExpressionConstant, -300, 380); q.set_editor_property('r', .2); MEL.connect_material_property(q, '', MP.MP_SPECULAR)
    if leaf:
        m.set_editor_property('blend_mode', unreal.BlendMode.BLEND_MASKED); m.set_editor_property('shading_model', unreal.MaterialShadingModel.MSM_TWO_SIDED_FOLIAGE); m.set_editor_property('opacity_mask_clip_value', .35)
        MEL.connect_material_property(tx, 'A', MP.MP_OPACITY_MASK)
        k = MEL.create_material_expression(m, unreal.MaterialExpressionMultiply, -300, 180); k.set_editor_property('const_b', .6); MEL.connect_material_expressions(tx, 'RGB', k, 'A'); MEL.connect_material_property(k, '', MP.MP_SUBSURFACE_COLOR)
    for u in (unreal.MaterialUsage.MATUSAGE_INSTANCED_STATIC_MESHES, unreal.MaterialUsage.MATUSAGE_NANITE): MEL.set_material_usage(m, u)
    MEL.recompile_material(m); EAL.save_loaded_asset(m); return m
def mesh_of(n): return next((x for x in (unreal.load_asset(p) for p in EAL.list_assets(f'{DST}/{n}', recursive=True)) if isinstance(x, unreal.StaticMesh)), None)
def bring():
    ML = {'leaf': master('M_Leaf', True), 'bark': master('M_Bark', False)}; mi = {}
    for f in sorted(glob.glob(os.path.join(SRC, 'tex', '*_c.png'))):
        b = os.path.basename(f)[:-6]; kind = b.rsplit('_', 1)[1]; task(f, DST + '/Tex', 'T_' + b); t = unreal.load_asset(f'{DST}/Tex/T_{b}')
        if kind == 'leaf': t.set_editor_property('do_scale_mips_for_alpha_coverage', True); t.set_editor_property('alpha_coverage_thresholds', unreal.Vector4(0, 0, 0, .35)); EAL.save_loaded_asset(t)
        p = f'{DST}/Mat/MI_{b}'; i = unreal.load_asset(p) if EAL.does_asset_exist(p) else AT.create_asset('MI_' + b, DST + '/Mat', unreal.MaterialInstanceConstant, unreal.MaterialInstanceConstantFactoryNew())
        MEL.set_material_instance_parent(i, ML[kind]); MEL.set_material_instance_texture_parameter_value(i, 'Color', t); EAL.save_loaded_asset(i); mi[b.rsplit('_', 1)[0]] = i
    sms = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
    for n in [x for x in NAMES if x in sys.argv[1:]] or NAMES:
        task(os.path.join(SRC, n + '.glb'), f'{DST}/{n}'); m = mesh_of(n); slots = [str(s.material_slot_name) for s in m.static_materials]; miss = [s for s in slots if s not in mi]
        for k, s in enumerate(slots):
            if s in mi: m.set_material(k, mi[s])
        ns = m.get_editor_property('nanite_settings'); ns.enabled = True
        try: ns.set_editor_property('shape_preservation', unreal.NaniteShapePreservation.PRESERVE_AREA if n.startswith('palm') else unreal.NaniteShapePreservation.VOXELIZE)   # voxels gave the palms blocky shadows
        except Exception as e: unreal.log_warning('TREES shape preservation: %s' % e)
        sms.set_nanite_settings(m, ns, apply_changes=True); sms.remove_collisions(m)
        b = m.get_editor_property('body_setup'); g = b.get_editor_property('agg_geom')
        if n in TRUNK:
            r, h = TRUNK[n]; e = unreal.KSphylElem(); e.set_editor_property('center', unreal.Vector(0, 0, h / 2)); e.set_editor_property('radius', r); e.set_editor_property('length', h - 2 * r); g.set_editor_property('sphyl_elems', [e])
        elif n == 'hedge':
            e = unreal.KBoxElem(); e.set_editor_property('center', unreal.Vector(0, 0, 55)); [e.set_editor_property(k, v) for k, v in (('x', 100), ('y', 90), ('z', 110))]; g.set_editor_property('box_elems', [e])
        b.set_editor_property('agg_geom', g); b.set_editor_property('collision_trace_flag', unreal.CollisionTraceFlag.CTF_USE_SIMPLE_AS_COMPLEX); EAL.save_loaded_asset(m)
        unreal.log_warning('TREES %s: %d slots, unmatched %s, nanite %s, half size %s, simple shapes %d' % (n, len(slots), miss, m.get_editor_property('nanite_settings').enabled, [round(v) for v in m.get_bounds().box_extent.to_tuple()], sms.get_simple_collision_count(m)))
def plant():
    w = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world(); L = json.load(open(os.path.join(ROOT, 'data', 'trees-placed.json'))); o = os.path.join(ROOT, 'data', 'trees-outer.json')
    for k, v in (json.load(open(o)) if os.path.exists(o) else {}).items(): L[k] = L.get(k, []) + v   # the rest of the city (build_outer.py)
    for n in NAMES:
        p = f'{DST}/FT_{n}'; f = unreal.load_asset(p) if EAL.does_asset_exist(p) else AT.create_asset('FT_' + n, DST, unreal.FoliageType_InstancedStaticMesh, unreal.FoliageType_InstancedStaticMeshFactory())
        f.set_editor_property('mesh', mesh_of(n)); f.set_editor_property('affect_distance_field_lighting', False)
        b = f.get_editor_property('body_instance'); b.set_editor_property('collision_profile_name', 'NoCollision' if n == 'bush' else 'BlockAll'); f.set_editor_property('body_instance', b); EAL.save_loaded_asset(f)
        T = [unreal.Transform(unreal.Vector(q[0] * 100, q[1] * 100, ground.z(q[0] * 100, q[1] * 100) - 3), unreal.Rotator(0, 0, q[2]), unreal.Vector(q[3], q[5] if len(q) > 5 else q[3], q[4])) for q in L[n]]
        unreal.InstancedFoliageActor.remove_all_instances(w, f); unreal.InstancedFoliageActor.add_instances(w, f, T)
    c = {}
    for a in unreal.GameplayStatics.get_all_actors_of_class(w, unreal.InstancedFoliageActor):
        for k in a.get_components_by_class(unreal.InstancedStaticMeshComponent): c[k.static_mesh.get_name()] = c.get(k.static_mesh.get_name(), 0) + k.get_instance_count()
    unreal.log_warning('TREES planted %s' % c)
if 'plant' not in sys.argv[1:]: bring()
plant()
if 'save' in sys.argv[1:]: unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).save_current_level()
unreal.log_warning('TREES done')
