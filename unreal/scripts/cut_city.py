# Step 1b: make visible copies of the city meshes with the photo area cut out.
# The originals stay in the level, invisible, for collision; the copies (no collision) are what you see.
# Box: RR_BOX (default data/street-frame-mid.json, the clean street area of tools/facade/build_street.py);
# reconstruction frame: metres, x east, y north, origin game (300,245).
import json, math, os, unreal

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
B = json.load(open(os.path.join(ROOT, os.environ.get('RR_BOX', 'data/street-frame-mid.json'))))
ORIGIN = (300.0, 245.0)
CUT = '/Game/CityCut'
G = unreal.GeometryScript_MeshBooleans if hasattr(unreal, 'GeometryScript_MeshBooleans') else None

# box frame in Unreal world (X east, Y south, cm)
cx = (ORIGIN[0] + B['center'][0]) * 100
cy = (ORIGIN[1] - B['center'][1]) * 100
yaw = -B['dir_deg']                                  # north-positive angle becomes south-positive yaw
box_xf = unreal.Transform(unreal.Vector(cx, cy, 0), unreal.Rotator(roll=0, pitch=0, yaw=yaw), unreal.Vector(1, 1, 1))
lo = unreal.Vector(B['along'][0] * 100, -B['across'][1] * 100, B['z'][0] * 100)
hi = unreal.Vector(B['along'][1] * 100, -B['across'][0] * 100, B['z'][1] * 100)
box = unreal.Box(lo, hi)
corners = [box_xf.transform_location(unreal.Vector(x, y, 0)) for x in (lo.x, hi.x) for y in (lo.y, hi.y)]
wx = (min(c.x for c in corners), max(c.x for c in corners)); wy = (min(c.y for c in corners), max(c.y for c in corners))

def slice_planes(dm):
    # split triangles that cross the box's four vertical sides, so the cut follows the box
    for origin, normal in (((lo.x, 0, 0), (1, 0, 0)), ((hi.x, 0, 0), (-1, 0, 0)), ((0, lo.y, 0), (0, 1, 0)), ((0, hi.y, 0), (0, -1, 0))):
        frame = unreal.Transform(unreal.Vector(*origin), unreal.MathLibrary.make_rot_from_z(unreal.Vector(*normal)), unreal.Vector(1, 1, 1))
        opts = unreal.GeometryScriptMeshPlaneSliceOptions()
        opts.set_editor_property('fill_holes', False)
        dm = G.apply_mesh_plane_slice(dm, frame, opts)
    return dm

# whole buildings the street box touches (data/cut-mid.json, written by build_street.py, which models them):
# triangles whose centre lies inside one of those footprints, above 0.3 m, go too (no open slabs or floating pieces)
CP = os.path.join(ROOT, 'data/cut-mid.json')
POLYS = [[(x * 100, z * 100) for x, z in p] for p in json.load(open(CP))['polygons'][1:]] if os.path.exists(CP) else []
CC = os.path.join(ROOT, 'data/cut-city.json')   # every building of unreal/city-model.glb (tools/facade/build_city.py)
if os.path.exists(CC): POLYS += [[(x * 100, z * 100) for x, z in p] for p in json.load(open(CC))['polygons']]
PB = [(min(x for x, _ in p), max(x for x, _ in p), min(y for _, y in p), max(y for _, y in p)) for p in POLYS]
def inside(x, y, poly):
    c = False
    for i in range(len(poly)):
        (x1, y1), (x2, y2) = poly[i], poly[i - 1]
        if (y1 > y) != (y2 > y) and x < x1 + (y - y1) * (x2 - x1) / (y2 - y1): c = not c
    return c
# raster of the footprints (tools/facade/cut_mask.py): 1 inside, 2 within a few metres
MJ = os.path.join(ROOT, 'data/cut-mask.json')
MK = json.load(open(MJ)) if os.path.exists(MJ) else None
MB = open(os.path.join(ROOT, 'data/cut-mask.bin'), 'rb').read() if MK else None
# groups of the old model that are building parts (walls, windows, roofs, shop fronts); props, ground and roads are not
BG = ('plain', 'f0', 'f1', 'f2', 'f3', 'roof', 'glass', 'tiles', 'shop', 'conc', 'win', 'pic', 'pic2', 'sttw', 'clad', 'band', 'brick')
def mask_at(x, y):
    i = int((x / 100 - MK['ox']) * MK['s']); j = int((y / 100 - MK['oz']) * MK['s'])
    return MB[j * MK['w'] + i] if 0 <= i < MK['w'] and 0 <= j < MK['h'] else 0
def cut_buildings(dm, bb, name=''):
    hit = [i for i, b in enumerate(PB) if not (bb.max.x < b[0] or bb.min.x > b[1] or bb.max.y < b[2] or bb.min.y > b[3])]
    if not hit: return dm, 0
    # near a building an old part goes whole: a tall pillar's lower triangle has its centre below 2.5 m but a corner at the top
    part = name.rsplit('_', 1)[0] in BG
    Q = unreal.GeometryScript_MeshQueries; ids = []
    _, tl0, _ = Q.get_all_triangle_i_ds(dm)
    for t in unreal.GeometryScript_List.convert_index_list_to_array(tl0):
        ok, a, b, c = Q.get_triangle_positions(dm, t)
        x = (a.x + b.x + c.x) / 3; y = (a.y + b.y + c.y) / 3; z = (a.z + b.z + c.z) / 3
        if z < 30: continue
        if MK:
            v = mask_at(x, y)
            if v == 1 or (v == 2 and part and (z > 250 or max(a.z, b.z, c.z) > 280)): ids.append(t)
            continue
        for i in hit:
            if PB[i][0] <= x <= PB[i][1] and PB[i][2] <= y <= PB[i][3] and inside(x, y, POLYS[i]):
                ids.append(t); break
    if not ids: return dm, 0
    tl = unreal.GeometryScript_List.convert_array_to_index_list(ids)
    dm, n = unreal.GeometryScript_MeshEdits.delete_triangles_from_mesh(dm, tl)
    return dm, n
# copies are overwritten in place (deleting the folder would break an open level that uses them)
report = {'cut': [], 'skipped': 0}
for p in unreal.EditorAssetLibrary.list_assets('/Game/City', recursive=True):
    m = unreal.load_asset(p)
    if not isinstance(m, unreal.StaticMesh):
        continue
    bb = m.get_bounding_box()
    near_box = not (bb.max.x < wx[0] or bb.min.x > wx[1] or bb.max.y < wy[0] or bb.min.y > wy[1] or bb.min.z > hi.z)
    near_bld = any(not (bb.max.x < b[0] or bb.min.x > b[1] or bb.max.y < b[2] or bb.min.y > b[3]) for b in PB)
    if not (near_box or near_bld):
        report['skipped'] += 1
        continue
    dm = unreal.DynamicMesh()
    dm, outcome = unreal.GeometryScript_AssetUtils.copy_mesh_from_static_mesh(m, dm, unreal.GeometryScriptCopyMeshFromAssetOptions(), unreal.GeometryScriptMeshReadLOD())
    dm = unreal.GeometryScript_MeshTransforms.inverse_transform_mesh(dm, box_xf)
    if G: dm = slice_planes(dm)
    dm, sel = unreal.GeometryScript_MeshSelection.select_mesh_elements_in_box(dm, box, unreal.GeometryScriptMeshSelectionType.TRIANGLES, False, 3)
    dm, removed = unreal.GeometryScript_MeshEdits.delete_selected_triangles_from_mesh(dm, sel)
    dm = unreal.GeometryScript_MeshTransforms.transform_mesh(dm, box_xf)
    dm, nb = cut_buildings(dm, bb, m.get_name()); removed += nb
    if removed == 0:
        continue
    dest = '%s/%s' % (CUT, m.get_name())
    cut = unreal.load_asset(dest) if unreal.EditorAssetLibrary.does_asset_exist(dest) else unreal.EditorAssetLibrary.duplicate_asset(p, dest)
    unreal.GeometryScript_AssetUtils.copy_mesh_to_static_mesh(dm, cut, unreal.GeometryScriptCopyMeshToAssetOptions(), unreal.GeometryScriptMeshWriteLOD())
    sms = unreal.get_editor_subsystem(unreal.StaticMeshEditorSubsystem)
    (sms or unreal.EditorStaticMeshLibrary).remove_collisions(cut)   # no leftover simple boxes (the subsystem is missing in the commandlet)
    cut.get_editor_property('body_setup').set_editor_property('collision_trace_flag', unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE)
    unreal.EditorAssetLibrary.save_loaded_asset(cut)
    report['cut'].append([m.get_name(), removed])

report['sliced'] = bool(G)
# in a running editor: actors still showing an original that now has a cut copy get the copy
try:
    names = {n for n, _ in report['cut']}
    for a in unreal.get_editor_subsystem(unreal.EditorActorSubsystem).get_all_level_actors():
        if isinstance(a, unreal.StaticMeshActor):
            m = a.static_mesh_component.static_mesh
            if m and m.get_path_name().startswith('/Game/City/') and m.get_name() in names:
                a.static_mesh_component.set_static_mesh(unreal.load_asset('%s/%s' % (CUT, m.get_name())))
                a.set_actor_label(m.get_name() + '_cut'); a.set_folder_path('City/Cut')
except Exception as e:
    unreal.log_warning('CUT CITY: no level to update (%s)' % e)
json.dump(report, open(os.path.join(os.path.dirname(__file__), 'cut_report.json'), 'w'))
unreal.log_warning('CUT CITY: %d meshes cut, sliced=%s' % (len(report['cut']), bool(G)))
