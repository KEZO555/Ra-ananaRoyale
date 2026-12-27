#!/bin/bash
# ed.sh <tag> "<script.py args>" ... : runs scripts of this folder in order in a real editor without a window (map Ahuza loaded), then quits. Log: $TEMP/rr_ed_<tag>.log
# RR_GPU="-nullrhi" for scripts that draw nothing (faster). RR_PROJ = another copy of the project folder. The project must not be open in the editor: it locks the map and saving fails.
D="$(cd "$(dirname "$0")" && pwd -W)"; P="${RR_PROJ:-$D/../RaananaRoyale}"; O="$(cygpath -m "$TEMP")/rr_ed_$1"; shift
python - "$O.py" "$D/" "$@" <<'P'
import sys
out, D, *A = sys.argv[1:]
open(out, 'w', encoding='utf8').write('''import os, sys, runpy, time, traceback, unreal
BARE = os.environ.get('RR_MAP') == 'none'
if not BARE: unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).load_level('/Game/Maps/Ahuza')
Q = %r; W = unreal.get_editor_subsystem(unreal.UnrealEditorSubsystem); S = {'t': time.time(), 'n': 0}
def tick(dt):   # one script per go, after the meshes have finished loading (until then the walking map is locked)
    S['n'] += 1; w = W.get_editor_world()
    if S['n'] < 20 or (not BARE and time.time() - S['t'] < 240 and w and unreal.NavigationSystemV1.is_navigation_being_built_or_locked(w)): return
    if not Q: unreal.unregister_slate_post_tick_callback(H); unreal.SystemLibrary.quit_editor(); return
    a = Q.pop(0); t = time.time(); sys.argv = a.split(); unreal.log_warning('RULES waited %%.0f s for the level' %% (t - S['t']))
    try: runpy.run_path(%r + sys.argv[0]); unreal.log_warning('RULES == %%s done %%.0f s' %% (a, time.time() - t))
    except Exception: unreal.log_warning('RULES == %%s FAILED ' %% a + traceback.format_exc().replace('\\n', ' | '))
    S.update(t=time.time(), n=0)
H = unreal.register_slate_post_tick_callback(tick)''' % (A, D))
P
# RR_MAP=none: on an empty level, for imports that do not touch the map (starts much faster, several can run side by side)
E=""; if [ "$RR_MAP" = none ]; then E=/Engine/Maps/Entry; export MSYS2_ARG_CONV_EXCL='/Engine'; fi
DF='-ini:Engine:[/Script/Engine.RendererSettings]:r.GenerateMeshDistanceFields=False'   # not used in the game (df_off.py), and calculating them for new meshes takes most of an import
"$HOME/Epic Games/UE_5.9/Engine/Binaries/Win64/UnrealEditor-Cmd.exe" "$P/RaananaRoyale.uproject" $E "$DF" -ExecCmds="py $O.py" -unattended -nosplash ${RR_GPU:--RenderOffscreen} -stdout -FullStdOutLogOutput > "$O.log" 2>&1
grep -i "error saving" "$O.log" | head -3; grep "LogPython: Warning\|LogPython: Error" "$O.log" | grep "RULES\|GAME\|TREES\|CITY\|SHOP\|STREET\|NANITE\|ZONE\|PALETTE\|Error\|@@" | cut -c1-420
