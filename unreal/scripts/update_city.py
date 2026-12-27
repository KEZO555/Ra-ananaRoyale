# One step for the editor console (py "<this file>"): re-import unreal/city-model.glb (import_city_model.py also turns
# on Nanite with a full fallback and off distance-field lighting), drop old pieces on modelled buildings, then save the level.
# Run cut_city.py first only if the footprints changed (data/cut-city.json / data/cut-mask.bin).
import os, runpy, sys, unreal
D = os.path.dirname(__file__)
for f in ('import_city_model.py', 'set_palette.py', 'drop_city_pieces.py', 'nanite_city.py'):
    sys.argv = [f]; runpy.run_path(os.path.join(D, f))
unreal.get_editor_subsystem(unreal.LevelEditorSubsystem).save_current_level()
unreal.log_warning('UPDATE CITY: done, level saved')
