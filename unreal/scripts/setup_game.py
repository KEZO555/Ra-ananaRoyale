# Console, editor open on Ahuza:  py "<this file>" nav     (game mode, walking map for bots, weapon pickups)
#                 then, as a second command:  py "<this file>" bots [count] [save]
# Uses Epic's Arena Shooter variant (Content/Variant_Shooter, Content/Weapons, copied from the engine's templates).
# Bots are placed directly, not through Epic's spawner, so a dead bot stays dead.
import json, math, os, random, sys, unreal
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import ground   # real heights
A = sys.argv[1:] or ['nav']; V = '/Game/Variant_Shooter/Blueprints/'; P = unreal.Vector
EA = unreal.get_editor_subsystem(unreal.EditorActorSubsystem); W = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem).get_editor_world()
from city_frame import CX, CZ, HX, HZ
AREA = (CX - HX, CX + HX, CZ - HZ, CZ + HZ)   # x0, x1, z0, z1 in game metres: all of Raanana
cls = unreal.EditorAssetLibrary.load_blueprint_class
start = [a for a in EA.get_all_level_actors() if isinstance(a, unreal.PlayerStart)][0]; S = start.get_actor_location()
def clear(folder):
    for a in EA.get_all_level_actors():
        if str(a.get_folder_path()) == folder: EA.destroy_actor(a)
def put(c, loc, label, folder, yaw=0):
    a = EA.spawn_actor_from_class(c, loc, unreal.Rotator(0, 0, yaw)); a.set_actor_label(label); a.set_folder_path(folder); return a
def reachable(origin, radius):
    r = unreal.NavigationSystemV1.get_random_reachable_point_in_radius(W, origin, radius)
    return r if isinstance(r, P) else (r[-1] if r else None)
if 'nav' in A:
    clear('Game/Nav')
    skip = ('frame', 'shutter', 'ac', 'glass', 'tank', 'solar', 'mark', 'blue', 'curb', 'far', 'loblight', 'lobgreen', 'lobgoods'); k = 0      # small parts and flat paint: no use for walking, most of the triangles
    for q in EA.get_all_level_actors():
        if isinstance(q, unreal.RecastNavMesh): EA.destroy_actor(q)       # a new one takes the sizes in DefaultEngine.ini
        elif isinstance(q, unreal.StaticMeshActor) and q.static_mesh_component.static_mesh and str(q.get_folder_path()).startswith('City'):
            n = q.static_mesh_component.static_mesh.get_name().split('_')
            if (n[1] if n[0][:2] in ('co', 'cm', 'og') and len(n) > 1 else n[0]) in skip: q.static_mesh_component.set_editor_property('can_ever_affect_navigation', False); k += 1
    unreal.log_warning('GAME %d meshes left out of the walking map' % k)
    W.get_world_settings().set_editor_property('default_game_mode', cls('/Game/Raanana/BP_RaananaGameMode' if unreal.EditorAssetLibrary.does_asset_exist('/Game/Raanana/BP_RaananaGameMode') else V + 'BP_ShooterGameMode'))
    x0, x1, z0, z1 = AREA
    v = put(unreal.NavMeshBoundsVolume, P((x0 + x1) * 50, (z0 + z1) * 50, 0), 'NavArea', 'Game/Nav')
    b = v.get_actor_bounds(False)[1]; unreal.log_warning('GAME nav brush half size %s' % b)
    v.set_actor_scale3d(P((x1 - x0) * 50 / max(b.x, 1), (z1 - z0) * 50 / max(b.y, 1), 6000 / max(b.z, 1)))
    unreal.log_warning('GAME nav bounds %s' % (v.get_actor_bounds(False),))
if 'bots' in A:   # a separate call: the area only registers after the 'nav' call has ended
    import time; t0 = time.time(); unreal.SystemLibrary.execute_console_command(W, 'RebuildNavigation'); unreal.log_warning('GAME nav built in %.0f s' % (time.time() - t0))
    clear('Game/Bots'); clear('Game/Weapons'); random.seed(7); n = next((int(a) for a in A if a.isdigit()), 60)
    f = start.get_actor_forward_vector(); h = lambda t: P(t.x, t.y, t.z)
    def pickup(row, loc, i):
        a = put(cls(V + 'Pickups/BP_ShooterPickup'), loc, 'Pickup_%s_%d' % (row, i), 'Game/Weapons'); t = a.get_editor_property('Weapon Type'); t.set_editor_property('row_name', row); a.set_editor_property('Weapon Type', t); a.rerun_construction_scripts() if hasattr(a, 'rerun_construction_scripts') else None
    pickup('Rifle', P(S.x + f.x * 350, S.y + f.y * 350, ground.z(S.x + f.x * 350, S.y + f.y * 350) + 60), 0)
    guns_n = 420; spots = []; tries = 0; x0, x1, z0, z1 = [v * 100 for v in AREA]
    ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'); GRID = {}      # footprints: the ground goes on under the buildings, nothing may be put there
    for f in ('public/map.json', 'data/map-city.json'):
        for o in json.load(open(os.path.join(ROOT, f), encoding='utf8'))['b']:
            xs, zs = zip(*o['p'])
            for i in range(int(min(xs) // 50), int(max(xs) // 50) + 1):
                for j in range(int(min(zs) // 50), int(max(zs) // 50) + 1): GRID.setdefault((i, j), []).append(o['p'])
    def indoors(x, z):
        for p in GRID.get((int(x // 50), int(z // 50)), ()):
            c = False
            for i in range(len(p)):
                (x1, z1), (x2, z2) = p[i - 1], p[i]
                if (z1 > z) != (z2 > z) and x < (x2 - x1) * (z - z1) / (z2 - z1) + x1: c = not c
            if c: return True
        return False
    while len(spots) < n + guns_n and tries < 30000:   # places on the ground (not roofs) that can be walked to, spread over the city
        tries += 1; x, y = random.uniform(x0, x1), random.uniform(z0, z1)
        if any(math.hypot(x - o.x, y - o.y) < 9000 for o in spots): continue
        q = reachable(P(x, y, ground.z(x, y)), 1500)
        if q and abs(q.z - ground.z(q.x, q.y)) < 60 and not indoors(q.x / 100, q.y / 100): spots.append(P(q.x, q.y, q.z))
    unreal.log_warning('GAME %d spots after %d tries' % (len(spots), tries))
    bots, guns = spots[:n], spots[n:]
    for i, q in enumerate(bots):
        a = put(cls(V + 'AI/BP_ShooterNPC'), P(q.x, q.y, q.z + 100), 'Bot_%02d' % i, 'Game/Bots', random.uniform(-180, 180))
        a.set_editor_property('auto_possess_ai', unreal.AutoPossessAI.PLACED_IN_WORLD_OR_SPAWNED)
        if i % 2: a.set_editor_property('Weapon Class', cls(V + 'Pickups/Weapons/BP_ShooterWeapon_Rifle'))
    for i, q in enumerate(guns): pickup(['Rifle', 'Pistol', 'Sniper', 'Rifle', 'GrenadeLauncher', 'Pistol', 'Rifle'][(i + 1) % 7], P(q.x, q.y, q.z + 60), i + 1)
    unreal.log_warning('GAME bots %d pickups %d, bots at %s' % (len(bots), len(guns) + 1, [(round(q.x / 100), round(q.y / 100)) for q in bots]))
if 'save' in A: unreal.log_warning('GAME saved %s' % unreal.EditorLoadingAndSavingUtils.save_dirty_packages(True, True))
