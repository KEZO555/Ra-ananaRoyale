# choosing a weapon in the lobby, extras, money and the upgrade bench
import unreal, time, json, os, math
log = unreal.log_warning; st = {'w0': time.time()}; P = unreal.Vector; G = unreal.GameplayStatics; RO = os.environ['RR_SCRIPTS'] + '/../../'; ok = []
ues = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); les = unreal.get_editor_subsystem(unreal.LevelEditorSubsystem); les.load_level('/Game/Maps/Ahuza')
V = '/Game/Variant_Shooter/Blueprints/'; bc = lambda p: unreal.load_class(None, p + '.' + p.split('/')[-1] + '_C'); O = '/Game/Raanana/BP_Raanana'
def check(name, good, info=''): ok.append(bool(good)); log('@@ %s %s %s' % ('PASS' if good else 'FAIL', name, info))
def steps(w, p, c):
    g = p.get_editor_property; s = p.set_editor_property; W = lambda: g('Current Weapon'); wg = lambda n: W().get_editor_property(n)
    def go(sec):
        t = G.get_time_seconds(w)
        while G.get_time_seconds(w) - t < sec: yield
    def press(k): s('Press', k + ';'); yield; s('Press', ''); yield
    s('can_be_damaged', False); before = (g('Gun'), g('Extra')); check('in the lobby', g('Lob')); yield from press('Five'); check('key 5 = marksman rifle', g('Gun') == 8, g('Gun'))
    e0 = g('Extra'); yield from press('Nine'); check('key 9 = next extra', g('Extra') == (e0 + 1) % 4); sv = G.load_game_from_slot('Raanana', 0); check('kept for next time', sv and sv.get_editor_property('Gun') == 8)
    while g('Extra') != 2: yield from press('Nine')
    s('Lob', False); skip_jump(w); [x.destroy_actor() for x in G.get_all_actors_of_class(w, bc(V + 'AI/BP_ShooterNPC'))]; yield from go(.5); s('Lob', False)
    CL = {0: V + 'Pickups/Weapons/BP_ShooterWeapon_Rifle', 8: O + 'Weapon_Dmr', 7: O + 'Weapon_Lmg', 2: O + 'Weapon_Sniper'}
    p.call_method('Take Gun', (bc(CL[8]), 0)); yield from go(.5); check('chosen weapon with its extra', wg('Kind') == 8 and wg('Mags') and wg('Mag Size') == 18 and wg('Current Bullets') == 18 and wg('Reserve') == 36, (wg('Kind'), wg('Mags'), wg('Mag Size'), wg('Current Bullets'), wg('Reserve')))
    p.call_method('Take Gun', (bc(CL[0]), 0)); yield from go(.5); check('another one comes plain', wg('Kind') == 0 and not any(wg(n) for n in ('Scope', 'Supp', 'Mags', 'Grip')))
    vis = lambda: [x.get_name() for x in W().get_components_by_class(unreal.StaticMeshComponent) if x.get_name().startswith('P_') and x.is_visible()]; check('no parts drawn', not vis(), vis())
    # the bench ('Four;' also reads as R: the text search ignores case, so buying a magazine here starts a reload)
    H = [h for f in ('m', 'c') for h in json.load(open(RO + 'data/lobbies-%s.json' % f)).values() if h['bench']]; h = H[1]; b, m = h['bench'], h['mid']; far = p.get_actor_location(); yield from press('Open'); check('no bench in the street', not g('Shop'))
    dx, dy = m[0] - b[0], m[1] - b[1]; r = math.hypot(dx, dy); p.set_actor_location(P(b[0] * 100 + dx / r * 110, b[1] * 100 + dy / r * 110, h['y'] * 100 + 100), False, True); yield from go(1.5); check('stands by the bench', G.get_time_seconds(w) - g('BenchAt') < .2, p.get_actor_location().z - h['y'] * 100)
    yield from press('Open'); check('bench opens', g('Shop')); s('Cash', 5000); hip = g('Spread')
    yield from press('One'); check('better quality', wg('Tier') == 1 and g('Cash') == 4700, (wg('Tier'), g('Cash'))); yield from press('One'); check('dearer the second time', wg('Tier') == 2 and g('Cash') == 4100, g('Cash'))
    for k, n in (('Two', 'Scope'), ('Three', 'Supp'), ('Four', 'Mags'), ('Five', 'Grip')): yield from press(k); check('buys ' + n, wg(n))
    check('money', g('Cash') == 3100, g('Cash')); check('magazine 45', wg('Mag Size') == 45); check('parts drawn', len(vis()) == 5, vis()); yield from press('Two'); check('not twice', g('Cash') == 3100)
    yield from press('Seven'); check('armour', g('Armor') == 50 and g('Cash') == 2900); yield from press('Eight'); check('bandage', g('Meds') == 1 and g('Cash') == 2800); r0 = wg('Reserve'); yield from press('Six'); check('ammunition', wg('Reserve') == r0 + 45 and g('Cash') == 2700, (r0, wg('Reserve')))
    s('Cash', 10); yield from press('Eight'); check('no money, no goods', g('Meds') == 1 and g('Cash') == 10); check('weapon rests', wg('Busy')); yield from press('Open'); check('bench closes', not g('Shop')); yield from go(3.5 if g('Reloading') else .2); check('weapon free', not wg('Busy'), [(n, g(n)) for n in ('Reloading', 'Healing', 'Shop', 'MapOpen', 'Vault')]); yield from go(.4); check('steadier with a grip', g('Spread') < hip * .9, (hip, g('Spread')))
    ha = G.get_all_actors_of_class(w, bc(O + 'Halls'))[0]; l = sorted(x.get_actor_location().distance(p.get_actor_location()) / 100 for x in ha.get_editor_property('Lamps')); check('lamps hang here', l[0] < 8, [round(x) for x in l])
    p.set_actor_location(far, False, True); yield from go(.6); yield from press('Open'); check('walking away closes it', not g('Shop'))
    for k in (7, 2): p.call_method('Take Gun', (bc(CL[k]), 4)); yield from go(.4); check('gold weapon %d has everything' % k, all(wg(n) for n in ('Scope', 'Supp', 'Mags', 'Grip')), wg('Mag Size'))
    p.call_method('Choose', before); log('@@ RESULT %d of %d passed' % (sum(ok), len(ok)))
def tick(dt):
    try:
        if time.time() - st['w0'] > 150: log('@@ timeout'); unreal.SystemLibrary.quit_editor(); return
        w = ues.get_game_world(); p = w and G.get_player_pawn(w, 0)
        if not p or st.get('end') or G.get_time_seconds(w) < 1: return
        if 'g' not in st: st['g'] = steps(w, p, G.get_player_controller(w, 0))
        next(st['g'])
    except StopIteration: st['end'] = 1; unreal.SystemLibrary.quit_editor()
    except Exception as e: log('@@ EXC %s' % str(e)[:500]); st['end'] = 1; unreal.SystemLibrary.quit_editor()
unreal.register_slate_post_tick_callback(tick); les.editor_request_begin_play()
