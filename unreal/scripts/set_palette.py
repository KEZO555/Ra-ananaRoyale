# Wall and roof colours from data/palette.json (tools/facade/palette.py, linear) onto the city model and pilot street materials.
# Console: py "<this file>". Fast: no re-import.
import json, os, unreal
P = json.load(open(os.path.join(os.path.dirname(__file__), '..', '..', 'data', 'palette.json'))); n = 0
mel = unreal.MaterialEditingLibrary
for d in ('/Game/CityModel', '/Game/Street', '/Game/CityOuter'):
    for p in unreal.EditorAssetLibrary.list_assets(d, recursive=True):
        k = p.split('.')[-1]
        if k not in P: continue
        m = unreal.load_asset(p)
        if not isinstance(m, unreal.MaterialInstanceConstant): continue
        mel.set_material_instance_vector_parameter_value(m, 'BaseColorFactor', unreal.LinearColor(*P[k], 1)); mel.update_material_instance(m)
        unreal.EditorAssetLibrary.save_loaded_asset(m); n += 1
unreal.log_warning('PALETTE: %d materials' % n)
