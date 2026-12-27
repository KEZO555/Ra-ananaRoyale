# Remove small pieces of the old city model (balcony panels, awnings: separate meshes the triangle cut misses) that sit
# on a building now modelled by city-model.glb or street-mid.glb. Console: py "<this file>". build_level.py rebuilds them all.
import os, json, unreal
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
P = []
for f, skip in (('data/cut-city.json', 0), ('data/cut-mid.json', 1)):
    p = os.path.join(ROOT, f)
    if os.path.exists(p): P += [[(x * 100, z * 100) for x, z in q] for q in json.load(open(p))['polygons'][skip:]]
B = [(min(x for x, _ in p), max(x for x, _ in p), min(y for _, y in p), max(y for _, y in p)) for p in P]
def inside(x, y, poly):
    c = False
    for i in range(len(poly)):
        (x1, y1), (x2, y2) = poly[i], poly[i - 1]
        if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1): c = not c
    return c
# meshes the city GLB places with a node matrix: Interchange keeps them in local space and the level puts every city
# mesh at the origin, so these pile up around game (0, 0) as floating panels; they are dropped too
import struct
with open(os.path.join(ROOT, 'unreal', 'raanana-city.glb'), 'rb') as fh:
    fh.read(12); k, _ = struct.unpack('<II', fh.read(8)); gl = json.loads(fh.read(k))
LOCAL = {nd['name'] for nd in gl['nodes'] if 'matrix' in nd or 'translation' in nd or 'rotation' in nd}
def old(a):   # the old city only: folder CityModel is the new model (its shop signs are small and were once dropped here)
    f = str(a.get_folder_path()); return f.startswith('City') and not f.startswith('CityModel')
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem); n = 0
for a in eas.get_all_level_actors():
    if isinstance(a, unreal.StaticMeshActor) and old(a):
        m = a.static_mesh_component.static_mesh
        if m and m.get_name() in LOCAL: eas.destroy_actor(a); n += 1
for a in eas.get_all_level_actors():
    if not isinstance(a, unreal.StaticMeshActor) or not old(a): continue
    o, e = a.get_actor_bounds(False)
    if max(e.x, e.y) > 1500 or o.z + e.z < 40: continue       # big pieces were cut triangle by triangle; ground stays
    if any(b[0] <= o.x <= b[1] and b[2] <= o.y <= b[3] and inside(o.x, o.y, P[i]) for i, b in enumerate(B)):
        eas.destroy_actor(a); n += 1
unreal.log_warning('DROPPED CITY PIECES: %d' % n)
