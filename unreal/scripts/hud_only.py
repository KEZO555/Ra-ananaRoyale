# Rebuilds only the screen (hud.py), in about 15 seconds; everything else must have been built by game_rules.py before.
import os, re
H = os.path.dirname(os.path.abspath(__file__)); s = open(os.path.join(H, 'game_rules.py'), encoding='utf8').read(); s = s[:s.index("gm = make('BP_RaananaGameMode'")]
s = '\n'.join(l for l in s.split('\n') if 'run_path(' not in l); __file__ = os.path.join(H, 'game_rules.py'); exec(compile(s, __file__, 'exec')); L.save_asset(O + 'BP_RaananaHUD', False); log('RULES screen saved')
