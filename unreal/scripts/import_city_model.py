# Import unreal/city-model.glb (tools/facade/build_city.py: every building of the city, modelled) to /Game/CityModel and place it.
# Console: py "<this file>"; works in the commandlet too. Run cut_city.py afterwards so the old city model loses its buildings.
import os, json, struct, sys, unreal
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import lobby_mats; SLOTS = lobby_mats.lobby_slots(); sms = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
# before a second import delete Content/CityModel on disk with the editor closed (importing over old meshes is much slower)
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
GLB = os.path.join(ROOT, 'unreal', 'city-model.glb'); DST = '/Game/CityModel'
t = unreal.AssetImportTask()
for k, v in (('filename', GLB), ('destination_path', DST), ('automated', True), ('replace_existing', True), ('save', False)):
    t.set_editor_property(k, v)
unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
with open(GLB, 'rb') as fh:
    fh.read(12); n, _ = struct.unpack('<II', fh.read(8)); gl = json.loads(fh.read(n))
names = {m['name'] for m in gl['meshes']} | {m['name'] for m in gl['materials']}
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem); have = set()
for a in eas.get_all_level_actors():
    lab = a.get_actor_label()
    if lab.startswith('cm_'):
        eas.destroy_actor(a)
for p in unreal.EditorAssetLibrary.list_assets(DST, recursive=True):
    m = unreal.load_asset(p)
    if isinstance(m, (unreal.StaticMesh, unreal.MaterialInstanceConstant)) and m.get_name() not in names:
        unreal.EditorAssetLibrary.delete_asset(p.split('.')[0]); continue
    if isinstance(m, unreal.StaticMesh):
        m.get_editor_property('body_setup').set_editor_property('collision_trace_flag', unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE)
        for i, s in enumerate(m.static_materials):
            if str(s.material_slot_name) in SLOTS: m.set_material(i, SLOTS[str(s.material_slot_name)])
        ns = m.get_editor_property('nanite_settings'); ns.enabled = True; ns.fallback_target = unreal.NaniteFallbackTarget.PERCENT_TRIANGLES; ns.fallback_percent_triangles = 1.0; sms.set_nanite_settings(m, ns, apply_changes=False); bs = sms.get_lod_build_settings(m, 0); bs.distance_field_resolution_scale = 0.0; sms.set_lod_build_settings(m, 0, bs)
        if m.get_name() not in have:
            a = eas.spawn_actor_from_class(unreal.StaticMeshActor, unreal.Vector(0, 0, 0), unreal.Rotator(0, 0, 0))
            a.set_actor_label(m.get_name()); a.set_folder_path('CityModel'); a.static_mesh_component.set_static_mesh(m)
unreal.EditorAssetLibrary.save_directory(DST, only_if_is_dirty=True)
unreal.log_warning('CITY MODEL IMPORTED: %d meshes' % len(gl['meshes']))
import runpy, sys
sys.argv = ['facade_materials.py', '0.7']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'facade_materials.py'))
if 'fix' in sys.argv: sys.argv = ['city_model_fix.py']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'city_model_fix.py'))   # Nanite on, full fallback
sys.argv = ['no_df.py']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'no_df.py'))   # no dark distance-field blotches
