# Turn off distance-field lighting on the level's static meshes in the given folders (default: all).
# Thin wall quads gave bad distance fields: dark blotches on the walls (Lumen/DF AO). Console: py "<this file>" [folder...]
import sys, unreal
pref = sys.argv[1:] or ['']
n = 0
for a in unreal.get_editor_subsystem(unreal.EditorActorSubsystem).get_all_level_actors():
    if isinstance(a, unreal.StaticMeshActor) and any(str(a.get_folder_path()).startswith(p) for p in pref):
        c = a.static_mesh_component
        c.set_editor_property('affect_distance_field_lighting', False)
        n += 1
unreal.log_warning('NODF %d' % n)
