# The old city's ground, pavements, kerbs, roads and markings all lie at height 0 (the browser game sorted them by draw
# order), so in Unreal they flicker into each other as blotches. Raise each layer by its own whole height (cm).
# Sets absolute heights, so it can be run again. Console: py "<this file>" [save]
import re, sys, unreal
Z = {'walk': 1.0, 'curb': 2.0, 'road': 3.0, 'mark': 4.0}
n = dict.fromkeys(Z, 0)
for a in unreal.get_editor_subsystem(unreal.EditorActorSubsystem).get_all_level_actors():
    if not isinstance(a, unreal.StaticMeshActor): continue
    m = a.static_mesh_component.static_mesh
    if not m or not m.get_path_name().startswith(('/Game/City/', '/Game/CityCut/')): continue
    k = re.sub(r'_\d+$', '', m.get_name())
    if k not in Z: continue
    p = a.get_actor_location()
    a.set_actor_location(unreal.Vector(p.x, p.y, Z[k]), False, False); n[k] += 1
if 'save' in sys.argv[1:]: unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).save_current_level()
unreal.log_warning('GROUND LAYERS: %s' % n)
