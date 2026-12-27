# Post-apocalyptic mood, light version: warm sun, clear near and dusty far away, strong contrast with cool shadows (the look of a military shooter), soft vignette and grain.
# Console: py "<this file>" [off]; also run by build_level.py. "off" puts back the clear-day look of the photos.
import sys, unreal
OFF = len(sys.argv) > 1 and sys.argv[1] == 'off'
eas = unreal.get_editor_subsystem(unreal.EditorActorSubsystem)
A = {a.get_actor_label(): a for a in eas.get_all_level_actors()}
done = []
def put(obj, **kw):
    for k, v in kw.items():
        try: obj.set_editor_property(k, v); done.append(k)
        except Exception as e: unreal.log_warning('MOOD skip %s: %s' % (k, e))

sun = A['Sun']; sl = sun.light_component
sun.set_actor_rotation(unreal.Rotator(roll=0, pitch=-50 if OFF else -31, yaw=-60 if OFF else -68), False)
put(sl, intensity=8.0 if OFF else 8.5, light_color=unreal.Color(255, 255, 255) if OFF else unreal.Color(b=182, g=218, r=255, a=255))

atm = A['SkyAtmosphere'].get_component_by_class(unreal.SkyAtmosphereComponent)
put(atm, mie_scattering_scale=0.003996 if OFF else 0.011, mie_absorption_scale=0.000444 if OFF else 0.004,
    mie_anisotropy=0.8 if OFF else 0.7, rayleigh_scattering_scale=0.0331 if OFF else 0.027,
    mie_scattering=unreal.LinearColor(1, 1, 1, 1) if OFF else unreal.LinearColor(1, .85, .65, 1))

fog = A['Fog'].get_component_by_class(unreal.ExponentialHeightFogComponent)
put(fog, fog_density=0.02 if OFF else 0.018, fog_height_falloff=0.2 if OFF else 0.12, start_distance=0 if OFF else 4000,
    fog_inscattering_luminance=unreal.LinearColor(.45, .55, .7, 1) if OFF else unreal.LinearColor(.50, .46, .40, 1),
    volumetric_fog=not OFF, volumetric_fog_albedo=unreal.Color(255, 255, 255) if OFF else unreal.Color(b=200, g=225, r=255, a=255),
    volumetric_fog_extinction_scale=1.0 if OFF else 0.6)

ppv = A['PostProcess']; s = ppv.get_editor_property('settings')
grade = dict(color_saturation=unreal.Vector4(1, 1, 1, .80), color_contrast=unreal.Vector4(1, 1, 1, 1.12),
             color_gain=unreal.Vector4(1.03, 1.0, .93, 1), color_offset_shadows=unreal.Vector4(-.004, .0, .006, 0), white_temp=6000.0, vignette_intensity=0.5,
             film_grain_intensity=0.14, bloom_intensity=0.7, sharpen=0.6, motion_blur_amount=0.35, motion_blur_max=3.0, ambient_occlusion_intensity=0.8, lens_flare_intensity=0.25)
for k, v in grade.items():
    put(s, **{'override_' + k: not OFF}); put(s, **{k: v})
put(s, auto_exposure_bias=11.0 if OFF else 11.65)
ppv.set_editor_property('settings', s)
unreal.log_warning('MOOD %s (%d settings)' % ('off' if OFF else 'on', len(done)))
