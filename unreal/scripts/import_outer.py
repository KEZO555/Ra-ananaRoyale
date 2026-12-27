# Raanana outside the centre: unreal/city-outer.glb (streets, ground) and city-outer-b0..3.glb (buildings) -> /Game/CityOuter/<name>, placed in folder CityOuter.
# Made by tools/facade/build_outer.py and build_city.py (RR_OUTER=k/4). Arguments: g b0 b1 b2 b3 (default all), save.
import os, sys, time, unreal
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')); EAL = unreal.EditorAssetLibrary; EA = unreal.get_editor_subsystem(unreal.EditorActorSubsystem); sms = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
# Memory: one part takes about 15 GB, so `only` imports the files of one part without touching the level (several can run side by side, each in its own process),
# and `place` then puts parts that are already imported into the level. c = the centre (unreal/city-model.glb -> /Game/CityModel).
ONLY, PLACE = 'only' in sys.argv, 'place' in sys.argv; A = [a for a in sys.argv[1:] if a not in ('save', 'only', 'place')] or ['g', 'b0', 'b1', 'b2', 'b3']
# the centre's own textured materials for the same surfaces
MAT = {}
for p in EAL.list_assets('/Game/City', recursive=True):
    n = p.split('.')[-1]
    if n in ('walk', 'road', 'curb', 'mark', 'stone', 'soil'):
        m = unreal.load_asset(p)
        if isinstance(m, unreal.MaterialInterface): MAT['o_' + n] = m
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import lobby_mats; MAT.update(lobby_mats.lobby_slots())
if 'o_soil' in MAT: MAT['o_ground'] = MAT['o_soil']; MAT['o_green'] = MAT['o_soil']; MAT['o_far'] = MAT['o_soil']
unreal.log_warning('GAME outer materials %s' % sorted(MAT))
for a in ([] if ONLY else EA.get_all_level_actors()):
    if str(a.get_folder_path()) in ['CityModel' if k == 'c' else 'CityOuter/' + k for k in A] or (isinstance(a, unreal.StaticMeshActor) and a.static_mesh_component.static_mesh and a.static_mesh_component.static_mesh.get_name() == 'mesh_105'): EA.destroy_actor(a)   # mesh_105: the old flat 5 km sheet
for k in A:
    t0 = time.time(); d = '/Game/CityModel' if k == 'c' else '/Game/CityOuter/' + k; t = unreal.AssetImportTask()   # for a second import first delete Content/CityOuter/<k> on disk, with the editor closed: importing over old meshes takes six times longer
    for q, v in (('filename', os.path.join(ROOT, 'unreal', 'city-outer.glb' if k == 'g' else 'city-model.glb' if k == 'c' else 'city-outer-%s.glb' % k)), ('destination_path', d), ('automated', True), ('replace_existing', True), ('save', False)): t.set_editor_property(q, v)
    if not PLACE: unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
    n = 0
    for p in EAL.list_assets(d, recursive=True):
        m = unreal.load_asset(p)
        if not isinstance(m, unreal.StaticMesh): continue
        for i, s in enumerate([] if PLACE else m.static_materials):
            if str(s.material_slot_name) in MAT: m.set_material(i, MAT[str(s.material_slot_name)])
        if not PLACE: m.get_editor_property('body_setup').set_editor_property('collision_trace_flag', unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE)
        if not PLACE: ns = m.get_editor_property('nanite_settings'); ns.enabled = True; ns.fallback_target = unreal.NaniteFallbackTarget.PERCENT_TRIANGLES; ns.fallback_percent_triangles = 1.0; sms.set_nanite_settings(m, ns, apply_changes=False); b = sms.get_lod_build_settings(m, 0); b.distance_field_resolution_scale = 0.0; sms.set_lod_build_settings(m, 0, b)   # see df_off.py
        n += 1
        if ONLY: continue
        a = EA.spawn_actor_from_class(unreal.StaticMeshActor, unreal.Vector(0, 0, 0), unreal.Rotator(0, 0, 0)); a.set_actor_label(m.get_name()); a.set_folder_path('CityModel' if k == 'c' else 'CityOuter/' + k); c = a.static_mesh_component; c.set_static_mesh(m); c.set_editor_property('affect_distance_field_lighting', False); c.set_editor_property('can_ever_affect_navigation', not m.get_name().startswith(('og_far', 'og_mark', 'og_blue', 'og_curb')))
    EAL.save_directory(d, only_if_is_dirty=True); unreal.log_warning('GAME outer %s: %d meshes, %.0f s' % (k, n, time.time() - t0))
if 'save' in sys.argv[1:]: unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).save_current_level()
