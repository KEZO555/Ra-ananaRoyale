# whole zone cycle at 6x speed (about 100 s). The player stands in the middle of the next circle and cannot be hurt; logs how many bots are outside.
import unreal, time, math
SPEED = 6.0; log = unreal.log_warning; st = {'t': -99, 'w0': time.time(), 'dead': set(), 'c': None}
les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
NPC = '/Game/Variant_Shooter/Blueprints/AI/BP_ShooterNPC.BP_ShooterNPC_C'; ZONE = '/Game/Raanana/BP_RaananaZone.BP_RaananaZone_C'; GS = unreal.GameplayStatics
def tick(dt):
    try:
        if time.time() - st['w0'] > 170: log('@@ timeout'); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world()
        if not w: return
        t = GS.get_time_seconds(w); p = GS.get_player_pawn(w, 0); z = GS.get_all_actors_of_class(w, unreal.load_class(None, ZONE))
        if not p or not z: return
        if st['t'] < 0: GS.set_global_time_dilation(w, SPEED); p.set_editor_property('can_be_damaged', False); skip_jump(w)
        z = z[0]; g = z.get_editor_property; C, C2, R, R2 = g('C'), g('C2'), g('R'), g('R2'); far = lambda l, c: math.hypot(l.x - c.x, l.y - c.y)
        if st['c'] != g('Phase'): st['c'] = g('Phase'); p.set_actor_location(unreal.Vector(C2.x, C2.y, gz(C2.x, C2.y)), False, True); log('@@ CIRCLE %d next %.0f,%.0f radius %.0f, moved %.0f m of at most %.0f' % (st['c'], C2.x / 100, C2.y / 100, R2 / 100, far(C, C2) / 100, (R - R2) / 100))
        if t - st['t'] < 20: return
        st['t'] = t; b = GS.get_all_actors_of_class(w, unreal.load_class(None, NPC)); live = [x for x in b if not x.actor_has_tag('Dead')]
        for x in live: l = x.get_actor_location(); log('@@ B %.0f %s %.1f %.1f %.1f' % (t, x.get_name(), l.x / 100, l.y / 100, l.z / 100))
        log('@@ Z %.0f phase %d %s left %.0f R %.0f wall %.0f | alive %d, outside now %d, outside next %d, hp %s' % (t, g('Phase'), 'moving' if g('Moving') else 'waiting', g('Left'), R / 100, z.get_actor_scale3d().x / 2, len(live), sum(far(x.get_actor_location(), C) > R for x in live), sum(far(x.get_actor_location(), C2) > R2 for x in live), sorted(int(x.get_editor_property('Current HP')) for x in live)))
        if t > 650 or not live: log('@@ done wall %.0f' % (time.time() - st['w0'])); unreal.SystemLibrary.quit_editor()
    except Exception as e: log('@@ EXC %s' % e); st['e'] = st.get('e', 0) + 1; (st['e'] > 5 and unreal.SystemLibrary.quit_editor())
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
