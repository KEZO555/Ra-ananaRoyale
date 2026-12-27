# Console: py "<this file>". What blocks the PlayerStart (capsule overlap), and which placed meshes do not use complex collision.
import unreal
from collections import Counter
ew = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()
O = [unreal.ObjectTypeQuery.OBJECT_TYPE_QUERY1, unreal.ObjectTypeQuery.OBJECT_TYPE_QUERY2]
for a in unreal.GameplayStatics.get_all_actors_of_class(ew, unreal.PlayerStart):
    r = unreal.SystemLibrary.capsule_overlap_actors(ew, a.get_actor_location(), 40, 92, O, None, [])
    unreal.log_warning('WHERE start %s blocked by %s' % (a.get_actor_location(), [x.get_actor_label() for x in (r or [])]))
c = Counter()
for a in unreal.get_editor_subsystem(unreal.EditorActorSubsystem).get_all_level_actors():
    if isinstance(a, unreal.StaticMeshActor):
        m = a.static_mesh_component.static_mesh; b = m and m.get_editor_property('body_setup')
        g = b and b.get_editor_property('agg_geom')
        n = sum(len(g.get_editor_property(k)) for k in ('box_elems', 'convex_elems', 'sphere_elems', 'sphyl_elems')) if g else 0
        c[(m.get_path_name().split('/')[2] if m else None, str(b and b.get_editor_property('collision_trace_flag')).split('.')[-1], 'simple' if n else 'none')] += 1
for k, v in c.items(): unreal.log_warning('WHERE %s %d' % (k, v))
