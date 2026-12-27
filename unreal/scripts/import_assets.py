# Step 1: import the photo reconstruction (SPZ) and the city (GLB) into the project.
# Run: UnrealEditor-Cmd.exe <uproject> -run=pythonscript -script=<this file> -unattended
import json, os, unreal

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
SPZ = os.path.join(ROOT, 'public', 'assets', 'photo', 'beit-chabad.spz')
GLB = os.path.join(ROOT, 'unreal', 'raanana-city.glb')
LOG = os.path.join(ROOT, 'unreal', 'scripts', 'import_report.json')

def task(src, dest, factory=None):
    t = unreal.AssetImportTask()
    t.set_editor_property('filename', src)
    t.set_editor_property('destination_path', dest)
    t.set_editor_property('automated', True)
    t.set_editor_property('replace_existing', True)
    t.set_editor_property('save', True)
    if factory:
        t.set_editor_property('factory', factory)
    return t

tools = unreal.AssetToolsHelpers.get_asset_tools()
report = {}

SPZ_BOX = os.path.join(ROOT, 'unreal', 'photo', 'beit-chabad-box.spz')   # cropped to data/photo-box-mid.json
ts = [task(SPZ, '/Game/Photo'), task(SPZ_BOX, '/Game/Photo')]
tools.import_asset_tasks(ts)
report['splat'] = [str(p) for t in ts for p in t.get_editor_property('imported_object_paths')]
unreal.log('SPLAT imported: %s' % report['splat'])

if not unreal.EditorAssetLibrary.does_directory_exist('/Game/City') or 'reimport_city' in os.environ.get('RR_FLAGS', ''):
    t = task(GLB, '/Game/City')
    tools.import_asset_tasks([t])
    paths = [str(p) for p in t.get_editor_property('imported_object_paths')]
else:
    paths = [str(p) for p in unreal.EditorAssetLibrary.list_assets('/Game/City', recursive=True)]
report['city_count'] = len(paths)

# the clean street and photo-textured buildings (tools/facade/build_street.py), always re-imported
STREET = os.path.join(ROOT, 'unreal', 'street-mid.glb')
if os.path.exists(STREET):
    if unreal.EditorAssetLibrary.does_directory_exist('/Game/Street'):
        unreal.EditorAssetLibrary.delete_directory('/Game/Street')
    t = task(STREET, '/Game/Street')
    tools.import_asset_tasks([t])
    report['street'] = [str(p) for p in t.get_editor_property('imported_object_paths')]
    unreal.log_warning('STREET imported: %d assets' % len(report['street']))

# bounds of a few meshes, to work out the glTF -> Unreal axis mapping
b = {}
for p in paths:
    a = unreal.load_asset(p)
    if isinstance(a, unreal.StaticMesh):
        bb = a.get_bounding_box()
        b[a.get_name()] = [[bb.min.x, bb.min.y, bb.min.z], [bb.max.x, bb.max.y, bb.max.z]]
report['mesh_bounds'] = b
report['classes'] = sorted({unreal.load_asset(p).get_class().get_name() for p in paths[:400]})
with open(LOG, 'w') as f:
    json.dump(report, f)
unreal.log('IMPORT REPORT written, %d city assets' % len(paths))
