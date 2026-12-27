# Re-import unreal/street-mid.glb over /Game/Street inside a running editor (console: py "<this file>").
import os, unreal
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
t = unreal.AssetImportTask()
for k, v in (('filename', os.path.join(ROOT, 'unreal', 'street-mid.glb')), ('destination_path', '/Game/Street'), ('automated', True), ('replace_existing', True), ('save', True)):
    t.set_editor_property(k, v)
unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
for p in unreal.EditorAssetLibrary.list_assets('/Game/Street', recursive=True):
    m = unreal.load_asset(p)
    if isinstance(m, unreal.StaticMesh):
        m.get_editor_property('body_setup').set_editor_property('collision_trace_flag', unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE)
        unreal.EditorAssetLibrary.save_loaded_asset(m)
# keep the level in step with the GLB: drop actors and assets of meshes it no longer has, place new ones
import json, struct
with open(os.path.join(ROOT, 'unreal', 'street-mid.glb'), 'rb') as fh:
    fh.read(12); n, _ = struct.unpack('<II', fh.read(8)); gl = json.loads(fh.read(n))
names = {m['name'] for m in gl['meshes']} | {m['name'] for m in gl['materials']}
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem); have = set()
for a in eas.get_all_level_actors():
    lab = a.get_actor_label()
    if lab.startswith('street_'):
        if lab[7:] in names: have.add(lab[7:])
        else: eas.destroy_actor(a)
for p in unreal.EditorAssetLibrary.list_assets('/Game/Street', recursive=True):
    m = unreal.load_asset(p)
    if isinstance(m, (unreal.StaticMesh, unreal.MaterialInstanceConstant)) and m.get_name() not in names:
        unreal.EditorAssetLibrary.delete_asset(p.split('.')[0])
    elif isinstance(m, unreal.StaticMesh) and m.get_name() not in have:
        a = eas.spawn_actor_from_class(unreal.StaticMeshActor, unreal.Vector(0, 0, 0), unreal.Rotator(0, 0, 0))
        a.set_actor_label('street_' + m.get_name()); a.set_folder_path('Street'); a.static_mesh_component.set_static_mesh(m)
unreal.log_warning('STREET REIMPORTED')
import runpy, sys
sys.argv = ['facade_materials.py', '0.7']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'facade_materials.py'))
