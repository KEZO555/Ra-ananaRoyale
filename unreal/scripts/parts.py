# The four extras on every weapon, drawn on the player's own (first person) weapon; run by soldier.py. Where they sit: arms.SPOTS.
#   Fit: called whenever something was added; shows what is there and enlarges the magazine.
DOT = material('M_Dot', 'return float4(60, 1.5, .6, 1);', BM.BLEND_OPAQUE, two=True)
SPH = unreal.load_asset('/Engine/BasicShapes/Sphere'); NAMES_ = ('P_Scope', 'P_Dot', 'P_Supp', 'P_Grip', 'P_Mag')
def hang(p, kind):
    bp = unreal.load_asset(p); find = lambda: {str(SL.get_variable_name(SL.get_data(h))): h for h in SD.k2_gather_subobject_data_for_blueprint(bp)}; hs = find(); rail, muz, grip, mag = arms.SPOTS[kind]
    for n in NAMES_:      # they live in the base class, so that Fit can name them
        s = SL.get_object_for_blueprint(SL.get_data(hs[n]), bp); at, m = {'P_Scope': (rail, PARTS['reddot']), 'P_Dot': (rail and (rail[0] + 1.6, rail[1] + 3.8), SPH), 'P_Supp': (muz, PARTS['suppressor']), 'P_Grip': (grip, PARTS['foregrip']), 'P_Mag': (mag, PARTS['bigmag'])}[n]
        s.set_static_mesh(m if at else None); at and s.set_editor_property('relative_location', P3(0, *at)); s.set_editor_property('relative_scale3d', P3(.0022, .0022, .0022) if n == 'P_Dot' else P3(1, 1, 1)); n == 'P_Dot' and s.set_material(0, DOT)
    B.compile_blueprint(bp)
bp_ = unreal.load_asset(WB); find_ = lambda: {str(SL.get_variable_name(SL.get_data(h))): h for h in SD.k2_gather_subobject_data_for_blueprint(bp_)}; hs_ = find_()
for n in NAMES_:
    if n in hs_: continue
    a = unreal.AddNewSubobjectParams(); a.set_editor_property('parent_handle', hs_['FP_Weapon']); a.set_editor_property('new_class', unreal.StaticMeshComponent); a.set_editor_property('blueprint_context', bp_)
    h, why = SD.add_new_subobject(a); SD.rename_subobject(h, unreal.Text(n)); log('RULES part %s %s' % (n, why))
B.compile_blueprint(bp_); hs_ = find_(); k_ = SL.get_object_for_blueprint(SL.get_data(hs_['FP_Weapon']), bp_)
for n in NAMES_:
    s = SL.get_object_for_blueprint(SL.get_data(hs_[n]), bp_); s.set_collision_profile_name('NoCollision'); s.set_editor_property('can_ever_affect_navigation', False); s.set_editor_property('first_person_primitive_type', FP.FIRST_PERSON)
    for q in ('only_owner_see', 'owner_no_see', 'cast_shadow'): s.set_editor_property(q, k_.get_editor_property(q))
    s.set_editor_property('visible', False)
B.compile_blueprint(bp_)
show = lambda n, v: '(`SceneComponent.SetVisibility` :`self` (`self.%s`) :`bNewVisibility` (`self.%s`))' % (n, v)
write(WB, '''(event `Fit`
  (set `self.Mag Size` (`KismetMathLibrary.Round` (* (`KismetMathLibrary.Conv_IntToDouble` (`self.BaseMag`)) (select `bool` (`self.Mags`) :`true` 1.5 :`false` 1.0))))
  %s)''' % '\n  '.join(show(a, b) for a, b in (('P_Scope', 'Scope'), ('P_Dot', 'Scope'), ('P_Supp', 'Supp'), ('P_Grip', 'Grip'), ('P_Mag', 'Mags')))); done(WB)
for p, v in SPEC.items(): hang(p, v[0]); done(p)
