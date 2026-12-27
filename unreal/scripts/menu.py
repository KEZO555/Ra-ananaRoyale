# The start and pause menu; run by game_rules.py before hud.py. BP_RaananaMenu (spawned by the game mode) is a camera that drifts along Ahuza while the match waits, and holds what is chosen;
# hud.py draws it (Draw Front). Esc or P opens it during a match. Game option "again" (a rematch) or -nomenu on the command line (the tests) skip the start menu.
#   Page 0 main, 1 settings, 2 keys, 3 credits; Pick = the line. Mouse sensitivity and volume are kept in the save "RaananaPrefs", picture quality and full screen in Unreal's own user settings.
import os, unreal
O = '/Game/Raanana/'; L = unreal.EditorAssetLibrary; B = unreal.BlueprintEditorLibrary; log = unreal.log_warning; D = unreal.get_default_object(unreal.BlueprintDslToolset); T = B.get_basic_type_by_name; i, r, b = T('int'), T('real'), T('bool')
import sys, importlib; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import menu_layout; importlib.reload(menu_layout); from menu_layout import X0, X1, TOP, STEP, HIGH, BACK
def make(name, parent, members):
    p = O + name; z = unreal.load_asset(p) if L.does_asset_exist(p) else B.create_blueprint_asset_with_parent(p, parent); have = [str(x).split('.')[-1] for x in B.list_member_variable_names(z)]
    for n, t in members:
        if n not in have: B.add_member_variable(z, n, t)
    B.compile_blueprint(z); return z
if not L.does_asset_exist(O + 'SM_Volume'): unreal.AssetToolsHelpers.get_asset_tools().create_asset('SM_Volume', O[:-1], unreal.SoundMix, unreal.SoundMixFactory()); L.save_asset(O + 'SM_Volume', False)
p = make('BP_RaananaPrefs', unreal.SaveGame, (('Sens', r), ('Vol', r))); L.save_asset(O + 'BP_RaananaPrefs', False)
m = make('BP_RaananaMenu', unreal.CameraActor, (('Open', b), ('First', b), ('Ready', b), ('Over', b), ('Page', i), ('Pick', i), ('Rows', i), ('Quality', i), ('Full', b), ('Sens', r), ('Vol', r), ('Mx', r), ('My', r), ('Age', r), ('At', B.get_struct_type(unreal.Vector.static_struct()))))
for n in ('Pick', 'Page', 'Age'): B.set_blueprint_variable_instance_editable(m, n, True)      # for the test
hit = lambda *k: ('(or %s %s)' % (hit(k[0]), hit(*k[1:]))) if len(k) > 1 else '(`PlayerController.WasInputKeyJustPressed` _pc "%s")' % k[0]
snd = lambda n, v: '(`GameplayStatics.PlaySound2D` "%sSfx/%s.%s" %.1f)' % (O, n, n, v)
MENU = '''(event `Open Menu`
  (params (Start :type Boolean))
  (bind _p1 (`GameplayStatics.GetPlayerController` 0))
  (set `self.Open` true) (set `self.First` Start) (set `self.Page` 0) (set `self.Pick` 0)
  ; a paused Unreal draws no new view, so before the match time only creeps, and the flight and the player do not tick
  (if Start (`self.Hold` true) (else (`GameplayStatics.SetGamePaused` true)))
  (set `PlayerController.bShowMouseCursor` _p1 true)
  (`WidgetBlueprintLibrary.SetInputMode_GameAndUIEx` :`PlayerController` _p1 :`bHideCursorDuringCapture` false)
  (if Start (`PlayerController.SetViewTargetWithBlend` :`self` _p1 :`NewViewTarget` self)))
(event `Close Menu`
  (bind _p2 (`GameplayStatics.GetPlayerController` 0))
  (set `self.Open` false)
  (set `PlayerController.bShowMouseCursor` _p2 false)
  (`WidgetBlueprintLibrary.SetInputMode_GameOnly` _p2)
  (`PlayerController.SetViewTargetWithBlend` :`self` _p2 :`NewViewTarget` (`GameplayStatics.GetPlayerPawn` 0))
  (`GameplayStatics.SetGamePaused` false) (`self.Hold` false))
(event `Hold`
  (params (On :type Boolean))
  (`GameplayStatics.SetGlobalTimeDilation` (select `bool` On :`true` 0.0001 :`false` 1.0))
  (`Actor.SetActorTickEnabled` (`GameplayStatics.GetPlayerPawn` 0) (not On))
  ; the flight is gone once the player has landed
  (bind (_dr _drok) (cast `%(o)sBP_RaananaDrop` (`GameplayStatics.GetActorOfClass` "%(o)sBP_RaananaDrop.BP_RaananaDrop_C") :!pure true))
  (if _drok (`Actor.SetActorTickEnabled` _dr (not On))))
(event `Apply Prefs`
  (`GameplayStatics.SetSoundMixClassOverride` :`InSoundMixModifier` "%(o)sSM_Volume.SM_Volume" :`InSoundClass` "/Engine/EngineSounds/Master.Master" :`Volume` (`self.Vol`) :`FadeInTime` 0.0)
  (`GameplayStatics.PushSoundMixModifier` "%(o)sSM_Volume.SM_Volume"))
(event `Keep Prefs`
  (`self.Apply Prefs`)
  (bind (_sg _sgok) (cast `%(o)sBP_RaananaPrefs` (`GameplayStatics.CreateSaveGameObject` "%(o)sBP_RaananaPrefs.BP_RaananaPrefs_C") :!pure true))
  (if _sgok (set `%(o)sBP_RaananaPrefs.Sens` _sg (`self.Sens`)) (set `%(o)sBP_RaananaPrefs.Vol` _sg (`self.Vol`)) (`GameplayStatics.SaveGameToSlot` _sg "RaananaPrefs" 0)))
(event `Read Settings`
  (bind _gu (`GameUserSettings.GetGameUserSettings`))
  (set `self.Quality` (`GameUserSettings.GetOverallScalabilityLevel` _gu))
  (if (or (< (`self.Quality`) 0) (> (`self.Quality`) 3)) (set `self.Quality` 4))
  (set `self.Full` (!= (`GameUserSettings.GetFullscreenMode` _gu) 2)))
(event `Act`
  (params (Dir :type Integer))
  (bind _gs (`GameUserSettings.GetGameUserSettings`))
  (if (== (`self.Page`) 0)
    (if (== (`self.Pick`) 0) (`self.Close Menu`)
      (elif (< (`self.Pick`) 4) (`self.Read Settings`) (set `self.Page` (`self.Pick`)) (set `self.Pick` 0)
        (elif (or (`self.First`) (== (`self.Pick`) 5)) (`KismetSystemLibrary.QuitGame` (`GameplayStatics.GetPlayerController` 0) "Quit" false)
          (else (`GameplayStatics.SetGamePaused` false) (`GameplayStatics.OpenLevel` (`KismetStringLibrary.Conv_StringToName` (`GameplayStatics.GetCurrentLevelName`)) true "again")))))
    (elif (or (> (`self.Page`) 1) (== (`self.Pick`) 4)) (set `self.Pick` (select `bool` (== (`self.Page`) 1) :`true` 1 :`false` (select `bool` (== (`self.Page`) 2) :`true` 2 :`false` 3))) (set `self.Page` 0)
      (elif (== (`self.Pick`) 0)
        (set `self.Quality` (`KismetMathLibrary.Percent_IntInt` (+ (`KismetMathLibrary.Min` (`self.Quality`) 3) (+ 4 Dir)) 4))
        (`GameUserSettings.SetOverallScalabilityLevel` :`self` _gs :`Value` (`self.Quality`)) (`GameUserSettings.ApplySettings` :`self` _gs :`bCheckForCommandLineOverrides` false)
        (elif (== (`self.Pick`) 1)
          (set `self.Sens` (+ (`self.Sens`) (* 0.1 (`KismetMathLibrary.Conv_IntToDouble` Dir))))
          (if (> (`self.Sens`) 3.05) (set `self.Sens` 0.1)) (if (< (`self.Sens`) 0.05) (set `self.Sens` 3.0)) (`self.Keep Prefs`)
          (elif (== (`self.Pick`) 2)
            (set `self.Vol` (+ (`self.Vol`) (* 0.1 (`KismetMathLibrary.Conv_IntToDouble` Dir))))
            (if (> (`self.Vol`) 1.05) (set `self.Vol` 0.0)) (if (< (`self.Vol`) -0.05) (set `self.Vol` 1.0)) (`self.Keep Prefs`)
            (else
              (set `self.Full` (not (`self.Full`)))
              (if (`self.Full`) (`GameUserSettings.SetFullscreenMode` :`self` _gs :`InFullscreenMode` "WindowedFullscreen") (`GameUserSettings.SetScreenResolution` :`self` _gs :`Resolution` (`GameUserSettings.GetDesktopResolution` _gs))
                (else (`GameUserSettings.SetFullscreenMode` :`self` _gs :`InFullscreenMode` "Windowed") (`GameUserSettings.SetScreenResolution` :`self` _gs :`Resolution` (struct :`X` 1280 :`Y` 720))))
              (`GameUserSettings.ApplySettings` :`self` _gs :`bCheckForCommandLineOverrides` false))))))))
(event `self.ReceiveBeginPlay`
  (set `self.Sens` 1.0) (set `self.Vol` 1.0)
  (bind (_ps _psok) (cast `PlayerStart` (`GameplayStatics.GetActorOfClass` "/Script/Engine.PlayerStart") :!pure true))
  (if _psok (set `self.At` (+ (`Actor.K2_GetActorLocation` _ps) (0 0 190))))
  (if (`GameplayStatics.DoesSaveGameExist` "RaananaPrefs" 0)
    (bind (_sv _svok) (cast `%(o)sBP_RaananaPrefs` (`GameplayStatics.LoadGameFromSlot` "RaananaPrefs" 0) :!pure true))
    (if _svok (set `self.Sens` (`%(o)sBP_RaananaPrefs.Sens` _sv)) (set `self.Vol` (`%(o)sBP_RaananaPrefs.Vol` _sv)))
    (else
      ; the first time on this computer: Unreal measures it and picks the picture quality (only in the packaged game)
      (if (`KismetSystemLibrary.IsPackagedForDistribution`) (bind _gb (`GameUserSettings.GetGameUserSettings`)) (`GameUserSettings.RunHardwareBenchmark` :`self` _gb) (`GameUserSettings.ApplyHardwareBenchmarkResults` :`self` _gb) (`self.Keep Prefs`))))
  (`self.Apply Prefs`) (`self.Read Settings`))
(event `self.ReceiveTick`
  (params (DeltaSeconds))
  (bind _pc (`GameplayStatics.GetPlayerController` 0))
  (bind (_sol _solok) (cast `%(o)sBP_RaananaSoldier` (`GameplayStatics.GetPlayerPawn` 0) :!pure true))
  (if _solok (set `%(o)sBP_RaananaSoldier.Sens` _sol (`self.Sens`)))
  (set `self.Age` (`GameplayStatics.GetRealTimeSeconds`))
  (if (and _solok (not (`self.Ready`)))
    (set `self.Ready` true)
    (if (not (or (`KismetStringLibrary.Contains` (`KismetSystemLibrary.GetCommandLine`) "-nomenu") (`GameplayStatics.HasOption` (`GameModeBase.OptionsString` (`GameplayStatics.GetGameMode`)) "again"))) (`self.Open Menu` true))
    (elif (not (`self.Open`))
      (if %(esc)s (`self.Open Menu` false))
      (else
        ; the picture behind the start menu: slowly along the street
        (if (`self.First`)
          (`self.K2_SetActorLocationAndRotation` (+ (`self.At`) (`KismetMathLibrary.MakeVector` (* 700.0 (- 1.0 (`KismetMathLibrary.Cos` (* 0.04 (`self.Age`))))) (* 60.0 (`KismetMathLibrary.Sin` (* 0.07 (`self.Age`)))) (* 50.0 (`KismetMathLibrary.Sin` (* 0.05 (`self.Age`)))))) (`KismetMathLibrary.MakeRotator` 0.0 (+ 3.0 (`KismetMathLibrary.Sin` (* 0.09 (`self.Age`)))) (+ %(yaw)s (* 5.0 (`KismetMathLibrary.Sin` (* 0.06 (`self.Age`)))))) false false))
        (set `self.Rows` (select `bool` (> (`self.Page`) 1) :`true` 1 :`false` (select `bool` (or (== (`self.Page`) 1) (`self.First`)) :`true` 5 :`false` 6)))
        (bind (_sx _sy) (`PlayerController.GetViewportSize` _pc))
        (bind _w (`KismetMathLibrary.Conv_IntToDouble` _sx)) (bind _h (`KismetMathLibrary.Conv_IntToDouble` _sy))
        (bind (_x _y _mok) (`PlayerController.GetMousePosition` _pc))
        (set `self.Over` false)
        (for _n (range (`self.Rows`))
          (bind _top (* _h (select `bool` (> (`self.Page`) 1) :`true` %(back)s :`false` (+ %(top)s (* %(step)s (`KismetMathLibrary.Conv_IntToDouble` _n))))))
          (if (and _mok (and (and (> _x (- _w (* _h %(x0)s))) (< _x (- _w (* _h %(x1)s)))) (and (> _y _top) (< _y (+ _top (* _h %(high)s))))))
            (set `self.Over` true)
            (if (and (!= (`self.Pick`) _n) (> (+ (`KismetMathLibrary.Abs` (- _x (`self.Mx`))) (`KismetMathLibrary.Abs` (- _y (`self.My`)))) 0.5)) (set `self.Pick` _n) %(tick)s)))
        (set `self.Mx` _x) (set `self.My` _y)
        (if %(down)s (set `self.Pick` (`KismetMathLibrary.Percent_IntInt` (+ (`self.Pick`) 1) (`self.Rows`))) %(tick)s)
        (if %(up)s (set `self.Pick` (`KismetMathLibrary.Percent_IntInt` (+ (`self.Pick`) (- (`self.Rows`) 1)) (`self.Rows`))) %(tick)s)
        (if (or %(enter)s (and (`self.Over`) %(click)s)) %(yes)s (`self.Act` 1)
          (elif (and (== (`self.Page`) 1) (and (< (`self.Pick`) 4) %(right)s)) %(yes)s (`self.Act` 1)
            (elif (and (== (`self.Page`) 1) (and (< (`self.Pick`) 4) %(left)s)) %(yes)s (`self.Act` -1)
              (elif %(esc)s
                (if (> (`self.Page`) 0) (set `self.Pick` (`self.Page`)) (set `self.Page` 0)
                  (elif (not (`self.First`)) (`self.Close Menu`)))))))))))''' % dict(o=O, esc=hit('Escape', 'P'), down=hit('Down', 'S'), up=hit('Up', 'W'), right=hit('Right', 'D'), left=hit('Left', 'A'), enter=hit('Enter'), click=hit('LeftMouseButton'), yaw='0.0', x0=X0, x1=X1, top=TOP, step=STEP, high=HIGH, back=BACK, tick=snd('ping', .25), yes=snd('ping', .6))
log('RULES write BP_RaananaMenu: %s' % str(D.call_method('Write', (O + 'BP_RaananaMenu.BP_RaananaMenu', MENU, 'EventGraph')))[-900:])
c = unreal.get_default_object(L.load_blueprint_class(O + 'BP_RaananaMenu')); k = c.get_editor_property('primary_actor_tick'); k.set_editor_property('start_with_tick_enabled', True); k.set_editor_property('tick_even_when_paused', True); c.set_editor_property('primary_actor_tick', k)
c.camera_component.set_editor_property('constrain_aspect_ratio', False); c.camera_component.set_editor_property('field_of_view', 72.0)
log('RULES BP_RaananaMenu compiled %s saved %s' % (B.compile_blueprint(m), L.save_asset(O + 'BP_RaananaMenu', False)))
