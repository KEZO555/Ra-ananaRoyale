# What can be put on a weapon and what the upgrade bench sells: used by soldier.py (which does it) and hud.py (which shows it).
#   Kinds: 0 rifle, 1 pistol, 2 sniper, 3 grenade launcher, 4 submachine gun, 5 shotgun, 7 machine gun, 8 marksman rifle (6 = hand grenade, in the kill list only)
# Extras: Scope, Supp(ressor), Mags (half as many rounds again), Grip. A weapon found in quality 1-4 already carries the first 1-4 of them (order: scope, magazine, grip, suppressor).
KINDS = (0, 4, 5, 7, 8, 2, 1, 3)      # the order in the lobby: keys 1-8
GUNS = {0: 'rifle', 1: 'pistol', 2: 'sniper', 3: 'launcher', 4: 'smg', 5: 'shotgun', 7: 'lmg', 8: 'dmr'}
EXTRAS = (('Scope', 'x_scope', 'reddot', (2, 3)), ('Supp', 'x_supp', 'suppressor', (3,)), ('Mags', 'x_mag', 'bigmag', ()), ('Grip', 'x_grip', 'foregrip', (1, 3)))      # member, word, picture, kinds it does not fit
# where the parts sit on each weapon, cm (forward, up): rail, muzzle, under the fore-end, bottom of the magazine; None = not drawn
SPOTS = {0: ((14, 14.7), (50.5, 9.9), (31, 3.2), (15.5, -8.5)), 1: ((1, 7.2), (17.5, 6.2), None, None), 2: (None, (95.5, 6.8), (31, 2.6), (15.5, -1.0)), 3: (None,) * 4,
         4: ((8, 11.0), (44.8, 6.4), (29.5, 3.2), (17, -17)), 5: ((6, 10.1), (70, 7.8), (39, 2.0), None), 7: ((6, 12.2), (72, 7.2), (39, 3.0), None), 8: ((10, 11.1), (78.5, 6.6), (39, 3.6), (11.8, -9))}
PRICE = dict(tier=300, extra=250, ammo=100, armour=200, med=100, nade=150, mine=500)
START, KILL, CHEST = 300, 200, 100      # money
def shop(me, gun, armed):
    """The nine lines of the bench: key, word, picture, price, condition. me(n), gun(n): text that reads a member of the soldier, of the weapon in hand."""
    fits = lambda bad: '(and %s %s)' % (armed, ' '.join(['(!= %s %d)' % (gun('Kind'), bad[0])] if len(bad) == 1 else ['(and (!= %s %d) (!= %s %d))' % (gun('Kind'), bad[0], gun('Kind'), bad[1])] if bad else ['true']))
    rows = [('One', 's_tier', None, '(* %d (+ 1 %s))' % (PRICE['tier'], gun('Tier')), '(and %s (< %s 4))' % (armed, gun('Tier')))]
    for k, (n, w, p, bad) in zip(('Two', 'Three', 'Four', 'Five'), EXTRAS): rows.append((k, w, p, str(PRICE['extra']), '(and %s (not %s))' % (fits(bad), gun(n))))
    return rows + [('Six', 'p_ammo', None, str(PRICE['ammo']), armed), ('Seven', 'p_armor', None, str(PRICE['armour']), '(< %s 99.0)' % me('Armor')), ('Eight', 's_med', None, str(PRICE['med']), '(< %s 9)' % me('Meds')), ('Nine', 's_mine', None, str(PRICE['mine']), 'true')]
