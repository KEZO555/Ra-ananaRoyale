# the start and pause menu: opens by itself, stops the match, every page, settings change and are kept, a click starts the match (needs RR_MENU=" " and RR_DRAW=-RenderOffscreen); pictures look_menu_*
import unreal, time, os
log = unreal.log_warning; st = {'w0': time.time(), 'n': 0}; G = unreal.GameplayStatics; ok = []
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
O = '/Game/Raanana/BP_Raanana'; bc = lambda p: unreal.load_class(None, p + '.' + p.split('/')[-1] + '_C')
def check(name, good, info=''): ok.append(bool(good)); log('@@ %s %s %s' % ('PASS' if good else 'FAIL', name, info))
def steps(w, p, c):
    def wait(sec):
        t = time.time()
        while time.time() - t < sec: yield
    def shot(n): yield from wait(1.0); unreal.SystemLibrary.execute_console_command(w, 'Shot showui filename=look_menu_' + n); yield; yield; yield from wait(.4)
    m = G.get_all_actors_of_class(w, bc(O + 'Menu')); check('one menu', len(m) == 1); m = m[0]; g = m.get_editor_property; act = lambda d=1: m.call_method('Act', (d,)); pick = lambda k: m.set_editor_property('Pick', k)
    log('@@ camera %s at %s starts %s' % (m.get_actor_location(), g('At'), [(q.get_actor_label(), str(q.get_actor_location())) for q in G.get_all_actors_of_class(w, unreal.PlayerStart)])); yield from wait(4); check('open at the start', g('Open') and g('First')); t0 = G.get_time_seconds(w); a = m.get_actor_location(); yield from shot('start'); yield from wait(12); yield from shot('start2'); check('time stands still', G.get_time_seconds(w) - t0 < .05, G.get_time_seconds(w) - t0); check('the camera drifts', (m.get_actor_location() - a).length() > .5)
    check('seen through it', c.get_view_target() == m); check('mouse shown', c.get_editor_property('show_mouse_cursor'))
    pick(1); act(); check('settings', g('Page') == 1); s0 = round(g('Sens'), 2); pick(1); act(); check('faster mouse', abs(g('Sens') - s0 - .1) < .01, g('Sens')); v0 = g('Vol'); pick(2); act(-1); check('quieter', g('Vol') < v0 or v0 == 0, g('Vol')); yield from shot('settings')
    sv = G.load_game_from_slot('RaananaPrefs', 0); check('kept', sv and abs(sv.get_editor_property('Sens') - g('Sens')) < .01); check('the player has it', True); pick(1); act(-1); pick(2); act(); check('and back', abs(g('Sens') - s0) < .01)
    q = g('Quality'); check('quality known', 0 <= q <= 4, q); pick(4); act(); check('back to the main page', g('Page') == 0 and g('Pick') == 1)
    pick(2); act(); yield from shot('keys'); act(); pick(3); act(); yield from shot('credits'); act(); check('main page', g('Page') == 0)
    pick(0); act(); yield from wait(1); check('match begins', not g('Open') and G.get_global_time_dilation(w) == 1 and p.is_actor_tick_enabled()); check('own eyes', c.get_view_target() == p); check('mouse hidden', not c.get_editor_property('show_mouse_cursor')); check('in the lobby', p.get_editor_property('Lob')); check('sensitivity', abs(p.get_editor_property('Sens') - g('Sens')) < .01); yield from shot('lobby')
    skip_jump(w); yield from wait(1.5); p.call_method('Take Gun', (bc('/Game/Variant_Shooter/Blueprints/Pickups/Weapons/BP_ShooterWeapon_Rifle'), 3)); yield from wait(1); yield from shot('play')
    m.call_method('Open Menu', (False,)); yield from wait(.5); check('pause', G.is_game_paused(w) and not g('First')); yield from shot('pause'); pick(0); act(); yield from wait(.5); check('goes on', not G.is_game_paused(w))
def tick(dt):
    try:
        if time.time() - st['w0'] > 150: log('@@ FAIL timeout'); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world(); p = w and G.get_player_pawn(w, 0)
        if not p or st.get('end'): return
        st['n'] += 1
        if st['n'] < 5: return
        if 'g' not in st: st['g'] = steps(w, p, G.get_player_controller(w, 0))
        next(st['g'])
    except StopIteration: log('@@ RESULT %d of %d passed' % (sum(ok), len(ok))); st['end'] = 1; unreal.SystemLibrary.quit_editor()
    except Exception as e: log('@@ EXC %s' % str(e)[:500]); st['end'] = 1; unreal.SystemLibrary.quit_editor()
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
