# One step for the editor console (py "<this file>"): re-import unreal/street-mid.glb and re-apply everything the import resets.
import os, runpy, sys
D = os.path.dirname(__file__)
for f, *a in (('reimport_street.py',), ('set_palette.py',), ('no_df.py',), ('nanite_city.py', 'Street')):
    sys.argv = [f, *a]; runpy.run_path(os.path.join(D, f))
