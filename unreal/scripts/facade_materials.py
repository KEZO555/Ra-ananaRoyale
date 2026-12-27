# Photo facades (and the plain walls of the same buildings) already carry the real light of the photos: draw them unlit (the photo as emissive), so the shade on
# north-facing walls does not turn them black. Console: py "<this file>" [brightness]; also run by build_level.py.
import os, sys, unreal
FAC = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'source-assets', 'facades'))
def photo(name):
    # the glTF importer names textures by index and does not replace their pixels on re-import, so the facade photo
    # is imported straight from its PNG as /Game/Street/Facades/T_<name>
    aged = os.path.join(FAC, name + '_aged.png')            # weathered version (tools/facade/weather.py) when there is one
    t = unreal.AssetImportTask()
    for k, v in (('filename', aged if os.path.exists(aged) else os.path.join(FAC, name + '.png')), ('destination_path', '/Game/Street/Facades'), ('destination_name', 'T_' + name),
                 ('automated', True), ('replace_existing', True), ('save', True)):
        t.set_editor_property(k, v)
    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks([t])
    return unreal.load_asset('/Game/Street/Facades/T_' + name)
K = float(sys.argv[1]) if len(sys.argv) > 1 else 1.0
mel = unreal.MaterialEditingLibrary
done = []
CM = unreal.EditorAssetLibrary.list_assets('/Game/CityModel', recursive=True) if unreal.EditorAssetLibrary.does_directory_exist('/Game/CityModel') else []
for p in unreal.EditorAssetLibrary.list_assets('/Game/Street', recursive=True) + CM:
    m = unreal.load_asset(p)
    if isinstance(m, unreal.MaterialInstanceConstant) and (m.get_name().startswith(('facade_', 'plaster_', 'sign_'))):
        tex = mel.get_material_instance_texture_parameter_value(m, 'BaseColorTexture')
        if m.get_name().startswith(('facade_', 'sign_')):   # signs: photo crops, shown as they are like the facades
            tex = photo(m.get_name()[7:] if m.get_name().startswith('facade_') else m.get_name()); mel.set_material_instance_texture_parameter_value(m, 'BaseColorTexture', tex)
        mel.set_material_instance_texture_parameter_value(m, 'EmissiveTexture', tex)
        if 'plaster_' in m.get_name():   # plain walls: the wall colour measured from the photo (BaseColorFactor) over the plaster grain
            c = mel.get_material_instance_vector_parameter_value(m, 'BaseColorFactor'); g = K * 1.6
            mel.set_material_instance_vector_parameter_value(m, 'EmissiveFactor', unreal.LinearColor(c.r * g, c.g * g, c.b * g, 1))
        else:
            mel.set_material_instance_vector_parameter_value(m, 'EmissiveFactor', unreal.LinearColor(K, K, K, 1))
        mel.set_material_instance_vector_parameter_value(m, 'EmissiveTexture_OffsetScale', mel.get_material_instance_vector_parameter_value(m, 'BaseColorTexture_OffsetScale'))
        mel.set_material_instance_static_switch_parameter_value(m, 'bHasEmissiveTexture', True)
        o = m.get_editor_property('base_property_overrides')
        o.set_editor_property('override_shading_model', True)
        o.set_editor_property('shading_model', unreal.MaterialShadingModel.MSM_UNLIT)
        m.set_editor_property('base_property_overrides', o)
        mel.update_material_instance(m)
        unreal.EditorAssetLibrary.save_loaded_asset(m)
        done.append(m.get_name())
# modelled walls are plain colours: a texture left over from an earlier import would stay on the material otherwise
for p in unreal.EditorAssetLibrary.list_assets('/Game/Street', recursive=True) + (unreal.EditorAssetLibrary.list_assets('/Game/CityModel', recursive=True) if unreal.EditorAssetLibrary.does_directory_exist('/Game/CityModel') else []):
    m = unreal.load_asset(p)
    if isinstance(m, unreal.MaterialInstanceConstant) and m.get_name().startswith(('wall_', 'roof_', 'concrete', 'fascia', 'awning_', 'glass', 'frame', 'shutter', 'ac', 'solar', 'tank')):
        mel.set_material_instance_static_switch_parameter_value(m, 'bHasBaseColorTexture', False)
        mel.update_material_instance(m); unreal.EditorAssetLibrary.save_loaded_asset(m)
unreal.log_warning('FACADE MATERIALS unlit x%s: %s' % (K, done))
