# Cheaper bots and weapons for a match over the whole city; run by game_rules.py. (The far bots' slower updates are in zone.py, event Hurt.)
import unreal
V = '/Game/Variant_Shooter/Blueprints/'; L = unreal.EditorAssetLibrary; log = unreal.log_warning
def off(o):
    t = o.get_editor_property('primary_component_tick' if isinstance(o, unreal.ActorComponent) else 'primary_actor_tick'); t.set_editor_property('start_with_tick_enabled', False); o.set_editor_property('primary_component_tick' if isinstance(o, unreal.ActorComponent) else 'primary_actor_tick', t)
def parts(cls, name): return [x for x in unreal.ObjectIterator(cls) if name in x.get_path_name() and '/Game/Maps/' not in x.get_path_name()]
P = V + 'Pickups/BP_ShooterPickup'; N = V + 'AI/BP_ShooterNPC'
off(unreal.get_default_object(L.load_blueprint_class(P))); L.save_asset(P, False)
L.load_blueprint_class(N); k = []
for x in parts(unreal.SkeletalMeshComponent, 'BP_ShooterNPC_C'):
    x.set_editor_property('visibility_based_anim_tick_option', unreal.VisibilityBasedAnimTickOption.ONLY_TICK_POSE_WHEN_RENDERED); x.set_editor_property('enable_update_rate_optimizations', True)
    if 'First' in x.get_name(): off(x)
    k.append(x.get_name())
for x in parts(unreal.CameraComponent, 'BP_ShooterNPC_C'): off(x); k.append(x.get_name())
L.save_asset(N, False)
for w in ('Pistol', 'Rifle', 'GrenadeLauncher'):
    p = V + 'Pickups/Weapons/BP_ShooterWeapon_' + w
    if not L.does_asset_exist(p): continue
    L.load_blueprint_class(p)
    for x in parts(unreal.SkeletalMeshComponent, 'BP_ShooterWeapon_%s_C' % w): x.set_editor_property('visibility_based_anim_tick_option', unreal.VisibilityBasedAnimTickOption.ONLY_TICK_POSE_WHEN_RENDERED); k.append(w + ':' + x.get_name())
    L.save_asset(p, False)
log('RULES perf: lighter %s' % k)
