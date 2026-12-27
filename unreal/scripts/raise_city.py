# Lays the old city's ground, pavements, kerbs, roads, garden walls and street furniture on the real heights (ground.py).
# Works on copies in /Game/CityHill, made from the flat /Game/City and /Game/CityCut meshes, so it can be run again after cut_city.py.
# Flat triangles are first cut along the 10 m height grid. Pieces that lost all their triangles leave the level. Argument save: saves the level.
import math, os, sys, unreal
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import ground
EAL = unreal.EditorAssetLibrary; EA = unreal.get_editor_subsystem(unreal.EditorActorSubsystem); GA = unreal.GeometryScript_AssetUtils; GL = unreal.GeometryScript_List; DST = '/Game/CityHill'
src = {}
for p in EAL.list_assets('/Game/City', recursive=True): src[p.split('.')[-1]] = p
for p in EAL.list_assets('/Game/CityCut', recursive=True): src[p.split('.')[-1]] = p      # the cut copy wins
done = {}; gone = 0; tris = 0
def hill(name):
    global tris
    m = unreal.load_asset(src[name]); dm = unreal.DynamicMesh(); dm, _ = GA.copy_mesh_from_static_mesh(m, dm, unreal.GeometryScriptCopyMeshFromAssetOptions(), unreal.GeometryScriptMeshReadLOD())
    Q = unreal.GeometryScript_MeshQueries
    if dm.get_triangle_count() < 1: return None
    b = Q.get_mesh_bounding_box(dm); o = unreal.GeometryScriptMeshPlaneSliceOptions(); o.set_editor_property('fill_holes', False)
    for ax, lo, hi, g0 in ((0, b.min.x, b.max.x, ground.X0), (1, b.min.y, b.max.y, ground.Z0)):
        k = math.floor((lo - g0) / ground.S) + 1
        while g0 + k * ground.S < hi:
            c = g0 + k * ground.S; k += 1
            if abs(c) > 78000 and k % 10: continue      # beyond the map the 5 km ground sheet only needs a coarse grid
            f = unreal.Transform(unreal.Vector(c if ax == 0 else 0, c if ax else 0, 0), unreal.MathLibrary.make_rot_from_z(unreal.Vector(1.0 - ax, float(ax), 0.0)), unreal.Vector(1, 1, 1))
            dm = unreal.GeometryScript_MeshBooleans.apply_mesh_plane_slice(dm, f, o)
    r = Q.get_all_vertex_positions(dm, False); vl = next(x for x in (r if isinstance(r, tuple) else (r,)) if isinstance(x, unreal.GeometryScriptVectorList)); V = GL.convert_vector_list_to_array(vl)
    out = [unreal.Vector(v.x, v.y, v.z + ground.z(v.x, v.y)) for v in V]
    dm = unreal.GeometryScript_MeshEdits.set_all_mesh_vertex_positions(dm, GL.convert_array_to_vector_list(out)); dm = dm[0] if isinstance(dm, tuple) else dm
    d = '%s/%s' % (DST, name); a = unreal.load_asset(d) if EAL.does_asset_exist(d) else EAL.duplicate_asset(src[name].split('.')[0], d)
    GA.copy_mesh_to_static_mesh(dm, a, unreal.GeometryScriptCopyMeshToAssetOptions(), unreal.GeometryScriptMeshWriteLOD())
    a.get_editor_property('body_setup').set_editor_property('collision_trace_flag', unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE); EAL.save_loaded_asset(a); tris += dm.get_triangle_count(); return a
for a in EA.get_all_level_actors():
    m = a.static_mesh_component.static_mesh if isinstance(a, unreal.StaticMeshActor) else None
    if not m or not m.get_path_name().startswith(('/Game/City/', '/Game/CityCut/', '/Game/CityHill/')): continue
    n = m.get_name()
    if n not in done: done[n] = hill(n)
    if done[n] is None: EA.destroy_actor(a); gone += 1
    else: a.static_mesh_component.set_static_mesh(done[n])
for a in EA.get_all_level_actors():
    if isinstance(a, unreal.PlayerStart): p = a.get_actor_location(); a.set_actor_location(unreal.Vector(p.x, p.y, ground.z(p.x, p.y) + 110), False, False)
if 'save' in sys.argv[1:]: unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).save_current_level()
unreal.log_warning('GAME raise city: %d meshes on the hills, %d triangles, %d empty pieces removed' % (sum(v is not None for v in done.values()), tris, gone))
