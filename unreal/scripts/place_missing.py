# Place every /Game/CityModel mesh that has no actor in the open level (no re-import), then save. Console: py "<this file>".
import os, runpy, sys, unreal
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
have = {a.get_actor_label() for a in eas.get_all_level_actors()}; new = []
for p in unreal.EditorAssetLibrary.list_assets('/Game/CityModel', recursive=True):
    if '/cm_' not in p or p.split('.')[-1] in have: continue
    m = unreal.load_asset(p)
    if not isinstance(m, unreal.StaticMesh): continue
    a = eas.spawn_actor_from_class(unreal.StaticMeshActor, unreal.Vector(0, 0, 0), unreal.Rotator(0, 0, 0))
    a.set_actor_label(m.get_name()); a.set_folder_path('CityModel'); a.static_mesh_component.set_static_mesh(m); new.append(m.get_name())
sys.argv = ['no_df.py']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'no_df.py'))
unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).save_current_level()
unreal.log_warning('PLACED MISSING: %d %s' % (len(new), new))
