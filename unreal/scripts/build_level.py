# Step 2: build /Game/Maps/Ahuza from the imported assets.
# Unreal frame here: X = east, Y = south, Z = up, centimetres (game x*100, game z*100, game y*100).
import json, math, os, unreal

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..'))
META = json.load(open(os.path.join(ROOT, 'public', 'assets', 'photo', 'beit-chabad.json')))
ORIGIN = (300.0, 245.0)            # game x, z of the reconstruction origin (src/photo.js)
MAP = '/Game/Maps/Ahuza'

les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem)
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
unreal.EditorLoadingAndSavingUtils.new_blank_map(False)   # built here, saved to MAP at the end

def spawn(cls, loc=(0, 0, 0), rot=None, label=None, folder=None):
    a = eas.spawn_actor_from_class(cls, unreal.Vector(*loc), rot or unreal.Rotator(0, 0, 0))
    if label: a.set_actor_label(label)
    if folder: a.set_folder_path(folder)
    return a

# --- lighting: sun roughly matching the photos (late morning, sun from the south-east)
sun = spawn(unreal.DirectionalLight, (0, 0, 10000), unreal.Rotator(roll=0, pitch=-50, yaw=-60), 'Sun', 'Lighting')
sun.light_component.set_editor_property('atmosphere_sun_light', True)
sun.root_component.set_mobility(unreal.ComponentMobility.MOVABLE)
sun.light_component.set_editor_property('intensity', 8.0)
spawn(unreal.SkyAtmosphere, label='SkyAtmosphere', folder='Lighting')
sky = spawn(unreal.SkyLight, (0, 0, 5000), label='SkyLight', folder='Lighting')
sky.root_component.set_mobility(unreal.ComponentMobility.MOVABLE)
sky.light_component.set_editor_property('real_time_capture', True)
spawn(unreal.ExponentialHeightFog, label='Fog', folder='Lighting')
ppv = spawn(unreal.PostProcessVolume, label='PostProcess', folder='Lighting')
ppv.set_editor_property('unbound', True)
s = ppv.get_editor_property('settings')
s.set_editor_property('override_auto_exposure_method', True)
s.set_editor_property('auto_exposure_method', unreal.AutoExposureMethod.AEM_MANUAL)
s.set_editor_property('override_auto_exposure_bias', True)
s.set_editor_property('auto_exposure_bias', 11.0)
ppv.set_editor_property('settings', s)

# --- city: every mesh at the origin (vertices are already in world space), complex collision.
for p in unreal.EditorAssetLibrary.list_assets('/Game/City', recursive=True):
    m = unreal.load_asset(p)
    if not isinstance(m, unreal.StaticMesh):
        continue
    bs = m.get_editor_property('body_setup')
    if bs:
        bs.set_editor_property('collision_trace_flag', unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE)
    cut = unreal.load_asset('/Game/CityCut/' + m.get_name()) if unreal.EditorAssetLibrary.does_asset_exist('/Game/CityCut/' + m.get_name()) else None
    a = spawn(unreal.StaticMeshActor, label=m.get_name() + ('_cut' if cut else ''), folder='City/Cut' if cut else 'City')
    a.static_mesh_component.set_static_mesh(cut or m)   # where cut_city.py removed the street area, only the copy is placed
unreal.EditorAssetLibrary.save_directory('/Game/City', only_if_is_dirty=True)

# --- clean street and photo-textured buildings (tools/facade/build_street.py), complex collision
for p in unreal.EditorAssetLibrary.list_assets('/Game/Street', recursive=True):
    m = unreal.load_asset(p)
    if not isinstance(m, unreal.StaticMesh):
        continue
    m.get_editor_property('body_setup').set_editor_property('collision_trace_flag', unreal.CollisionTraceFlag.CTF_USE_COMPLEX_AS_SIMPLE)
    unreal.EditorAssetLibrary.save_loaded_asset(m)
    a = spawn(unreal.StaticMeshActor, label='street_' + m.get_name(), folder='Street')
    a.static_mesh_component.set_static_mesh(m)

import runpy, sys
sys.argv = ['facade_materials.py', '0.7']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'facade_materials.py'))   # photo facades drawn unlit
sys.argv = ['mood.py']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'mood.py'))   # dusty post-apocalyptic light
sys.argv = ['no_df.py']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'no_df.py'))   # no dark distance-field blotches on thin walls
sys.argv = ['ground_layers.py']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'ground_layers.py'))   # pavement, kerb, road, markings: 1 cm apart

# --- photo reconstruction (kept for comparison, hidden). The importer reads SPZ as right-handed X=right Y=up Z=back, which
# maps our east/north/up file to local (X=-up, Y=east, Z=north). Rotate to world, tilt the
# fitted street slope flat (the game is flat), and drop the fitted ground height to z=0.
g0, g1, g2 = META['ground']        # file: up = g0*east + g1*north + g2 (metres)
a, b = g0, -g1                      # same plane in world terms: up = a*X + b*Y (Y = south)
rot = unreal.MathLibrary.make_rot_from_xy(unreal.Vector(-a, -b, -1.0), unreal.Vector(1.0, 0.0, -a))
splat = unreal.load_asset('/Game/Photo/beit-chabad-box')   # cropped to the photo area
sa = spawn(unreal.GaussianSplatActor, (ORIGIN[0] * 100, ORIGIN[1] * 100, -g2 * 100), rot, 'BeitChabad_Photo', 'Photo')
comp = sa.get_editor_property('gaussian_splat_component')
comp.set_editor_property('asset', splat)
comp.set_visibility(False)   # tick Visible in its Details to compare
try:
    comp.set_editor_property('invert_tone_curve', True)   # keep the photos' own colours
except Exception as e:
    unreal.log_warning('invert_tone_curve: %s' % e)

# --- player start on Ahuza St. by Beit Chabad, standing height, looking along the street
# street frame (data/street-frame-mid.json) point along -25, across -14: the pavement in front of Beit Chabad
F = json.load(open(os.path.join(ROOT, 'data', 'street-frame-mid.json'))); fa = math.radians(F['dir_deg'])
rx = F['center'][0] - 25 * math.cos(fa) + 14 * math.sin(fa); ry = F['center'][1] - 25 * math.sin(fa) - 14 * math.cos(fa)
spawn(unreal.PlayerStart, ((ORIGIN[0] + rx) * 100, (ORIGIN[1] - ry) * 100, 120), unreal.Rotator(roll=0, pitch=0, yaw=-F['dir_deg']), 'PlayerStart')   # facing east along Ahuza

if unreal.EditorAssetLibrary.does_directory_exist('/Game/Trees'): sys.argv = ['trees.py', 'plant']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'trees.py'))   # trees, hedges, bushes
sys.argv = ['nanite_city.py', 'save']; runpy.run_path(os.path.join(os.path.dirname(__file__), 'nanite_city.py'))   # Nanite with full fallback on every city mesh
world = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()
ok = unreal.EditorLoadingAndSavingUtils.save_map(world, MAP)
unreal.log('BUILD LEVEL saved=%s' % ok)
unreal.log('BUILD LEVEL done: splat rot %s' % rot)
