#Requires AutoHotkey v2.0
#SingleInstance Force

; =============================================
;   GUI smoke test — MANUAL, not part of CI
; =============================================
; Opens the real Key Flow window and drives it: every action type, add / move /
; delete / undo, the edit dialog, complete runs (loop, stop, pause, speed, a
; failing action), profile round trip, position capture, color picker and the
; macro recorder.
;
; It moves the mouse and runs short sequences, so leave the PC alone for the
; ~20 seconds it takes.
;
; Run:   AutoHotkey64.exe /ErrorStdOut tests\GuiSmoke.ahk
; Prints "ok" / "FAIL" lines and ends with DONE. Exit code 0 = finished,
; 99 = script error, 98 = stuck (usually an unexpected dialog).

CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"
#Include ..\lib\State.ahk
#Include ..\lib\Helpers.ahk
#Include ..\lib\Actions.ahk
#Include ..\lib\Handlers.ahk
#Include ..\lib\Engine.ahk
#Include ..\lib\Document.ahk
#Include ..\lib\Profile.ahk
#Include ..\lib\MainGui.ahk
#Include ..\lib\EditDialog.ahk
#Include ..\lib\Picker.ahk
#Include ..\lib\Recorder.ahk
#Include ..\lib\Overlay.ahk

Out(s) {
    try FileAppend(s "`n", "*", "UTF-8")
}
OnError(SmokeErr)
SmokeErr(err, mode) {
    Out("ERROR: " err.Message " | what=" err.What " | extra=" err.Extra " | " err.File ":" err.Line)
    Out(err.Stack)
    ExitApp(99)
}
OK(cond, what) {
    Out((cond ? "ok   " : "FAIL ") what)
}
Actions.Init()
BuildMainGui()
$F6:: StartAuto()
$F7:: PauseAuto()
$F8:: StopAuto()
#HotIf CaptureHotkeyActive()
+Space:: StartCapture()
#HotIf ListHotkeysActive()
^z:: Undo()
^y:: Redo()
#HotIf
SetTimer(Smoke, -800)
SetTimer(() => (Out("TIMEOUT — probably a dialog is open"), ExitApp(98)), -120000)

WaitIdle(maxMs := 8000) {
    t := A_TickCount
    while (RunState.busy && A_TickCount - t < maxMs)
        Sleep(20)
    return !RunState.busy
}
class Probe {
    static mid := false, tStop := 0, paused := false
}
SetList(list) {
    Doc.actions := list
    RebuildList()
}

Smoke() {
    ; ---- every action type: select it, check the value box ----
    bad := ""
    for i, entry in Actions.menu {
        if (Actions.IsSeparator(entry))
            continue
        UI.Type.Choose(i)
        OnTypeChange()
        def := CurrentDef()
        if (!def || def.label != entry)
            bad .= entry " (not selected) "
        else if (!def.auto && !def.HasOwnProp("presetsFn") && UI.Value.Text != def.presets[1])
            bad .= entry " (value '" UI.Value.Text "') "
    }
    OK(bad = "", "all types selectable " bad)
    UI.Type.Choose(1), OnTypeChange()
    OK(CurrentDef() && CurrentDef().id = "Press Key", "separator skips to next action")

    ; presets from live providers
    OK(Actions.Presets(Actions.Get("Open Program")).Length >= 18, "program presets: " Actions.Presets(Actions.Get("Open Program")).Length)
    OK(Actions.Presets(Actions.Get("Close Window")).Length >= 1, "window presets: " Actions.Presets(Actions.Get("Close Window")).Length)
    Out("     kill presets: " Actions.Presets(Actions.Get("Kill Process")).Length)

    ; ---- add / move / delete / undo ----
    n := Doc.actions.Length
    UI.Type.Choose(Actions.MenuIndex("Left Click")), OnTypeChange()
    UI.Value.Text := "10 20"
    AddAction()
    OK(Doc.actions.Length = n + 1 && Doc.actions[n + 1].value = "10 20" && UI.List.GetCount() = n + 1, "AddAction")
    OK(Doc.dirty, "dirty after add")
    UI.List.Modify(n + 1, "Select Focus")
    MoveUp()
    OK(Doc.actions[n].type = "Left Click" && UI.List.GetNext(0) = n, "MoveUp keeps selection")
    OK(UI.List.GetText(n, 2) = Actions.Label("Left Click") && UI.List.GetText(n, 3) = "10 20", "row text after move: " UI.List.GetText(n, 2) " / " UI.List.GetText(n, 3))
    DelRow()
    OK(Doc.actions.Length = n, "DelRow")
    Undo()
    OK(Doc.actions.Length = n + 1, "Undo")
    Redo()
    OK(Doc.actions.Length = n, "Redo")
    Undo(), Undo(), Undo()
    OK(Doc.actions.Length = n && Doc.undo.Length = 0, "Undo to start")

    ; ---- value filter ----
    UI.Type.Choose(Actions.MenuIndex("Press Key")), OnTypeChange()
    FilterValues("f1")
    cnt := SendMessage(0x146, 0, 0, UI.Value.Hwnd)
    OK(cnt = 4 && UI.Value.Text = "f1", "FilterValues f1 → " cnt " items, text=" UI.Value.Text)
    SendMessage(0x014F, 0, 0, UI.Value.Hwnd)
    FilterValues("zzz")
    OK(SendMessage(0x146, 0, 0, UI.Value.Hwnd) = 1, "FilterValues no results")
    SendMessage(0x014F, 0, 0, UI.Value.Hwnd)
    OnTypeChange()

    ; ---- edit dialog ----
    EditAction(UI.List, 1)
    Sleep(300)
    OK(WinExist("Edit Action"), "edit dialog opens")
    OK(WinGetStyle("ahk_id " UI.Main.Hwnd) & 0x08000000, "main disabled while editing")
    ControlSetText("750", "Edit2", "Edit Action")
    ControlClick("Button7", "Edit Action")     ; Save
    Sleep(400)
    if (WinExist("Edit Action")) {
        btns := ""
        for c in WinGetControls("Edit Action")
            btns .= c "=" ControlGetText(c, "Edit Action") " | "
        Out("     dialog still open; controls: " btns)
    }
    OK(!WinExist("Edit Action"), "edit dialog closes on save")
    OK(!(WinGetStyle("ahk_id " UI.Main.Hwnd) & 0x08000000), "main enabled again")
    OK(Doc.actions[1].delay = 750 && Doc.actions[1].type = "Press Key" && Doc.actions[1].mods = "^" && Doc.actions[1].value = "F5", "edit saved: " Doc.actions[1].delay " " Doc.actions[1].mods Doc.actions[1].value)
    EditAction(UI.List, 2)
    Sleep(200)
    WinClose("Edit Action")
    Sleep(200)
    OK(!WinExist("Edit Action") && !(WinGetStyle("ahk_id " UI.Main.Hwnd) & 0x08000000), "dialog close button re-enables main")
    ; notification edit
    SetList([NewAction("Notification", "T | hello | ding", "", 0)])
    EditAction(UI.List, 1)
    Sleep(200)
    OK(ControlGetText("Edit1", "Edit Action") = "T | hello", "notification shows title|message: " ControlGetText("Edit1", "Edit Action"))
    ControlClick("Button7", "Edit Action")
    Sleep(300)
    OK(Doc.actions[1].value = "T | hello | ding", "notification keeps sound: " Doc.actions[1].value)

    ; ---- engine: loop with label / jump if / variables / stop ----
    SetList([
        NewAction("Var: Set", "counter|0", "", 0),
        NewAction("Label", "loop", "", 0),
        NewAction("Var: Add", "counter|1", "", 0),
        NewAction("Wait (ms)", "20 ms", "", 0),
        NewAction("Jump If", "counter|<|5|loop", "", 0),
        NewAction("Var: Set", "done|n=$counter", "", 0),
        NewAction("Notification", "KF|count $counter|none", "", 0),
        NewAction("Hold Left", "(auto)", "", 0),
        NewAction("Stop Sequence", "(auto)", "", 0),
        NewAction("Var: Set", "never|1", "", 0)
    ])
    UI.RepeatCount.Value := 3
    ; (a run is a thread on top of this one, so mid-run checks need their own timers)
    SetTimer(() => Probe.mid := (RunState.busy && IsObject(Overlay.osd) && UI.Status.Text = "RUNNING"), -150)
    StartAuto()
    Sleep(150)
    OK(Probe.mid, "run started, OSD shown")
    OK(WaitIdle(), "run finishes")
    v := RunState.vars
    OK(v.Get("counter", "") = 5 && v.Get("done", "") = "n=5" && !v.Has("never"), "loop result counter=" v.Get("counter", "?") " done=" v.Get("done", "?"))
    OK(!RunState.heldLeft && !IsObject(Overlay.osd) && UI.Status.Text = "STOPPED", "clean state after run")
    OK(IsObject(Overlay.toast), "notification toast shown")
    UI.RepeatCount.Value := 1

    ; ---- engine: prompt stop during a long wait ----
    SetList([NewAction("Wait (ms)", "10000 ms", "", 20000)])
    SetTimer(() => (Probe.tStop := A_TickCount, StopAuto()), -900)
    StartAuto()
    Sleep(100)
    el := A_TickCount - Probe.tStop
    OK(!RunState.busy && Probe.tStop && el < 400, "stop during 10 s wait took " el " ms")

    ; ---- engine: pause holds the clock ----
    SetList([NewAction("Wait (ms)", "300 ms", "", 0)])
    t := A_TickCount
    SetTimer(() => (PauseAuto(), Probe.paused := (UI.Status.Text = "PAUSED")), -550)
    SetTimer(PauseAuto, -1350)
    StartAuto()
    Sleep(100)
    el := A_TickCount - t
    OK(Probe.paused, "paused")
    OK(el >= 1400 && el < 2000, "run with an 800 ms pause took " el " ms (0.45 s start + 0.3 s wait + 0.8 s pause)")

    ; ---- engine: speed + repetitions + failing action ----
    SetList([NewAction("Comment", "x", "", 400)])
    UI.Speed.Choose("2x")
    t := A_TickCount
    StartAuto(), Sleep(60), WaitIdle()
    el := A_TickCount - t
    OK(el > 550 && el < 800, "2x speed: 0.4 s start + 400 ms delay took " el " ms (1x would be > 800)")
    UI.Speed.Choose("1x")
    Actions.Get("Comment").run := (a, v) => MouseMove("not a number", 0)
    StartAuto(), Sleep(60)
    OK(WaitIdle(), "failing action ends the run")
    OK(!RunState.busy && UI.Status.Text = "STOPPED", "state reset after failure")
    Actions.Get("Comment").run := (a, v) => 0

    ; ---- skipped steps do not click ----
    RunState.active := true
    DoClick("abc def")
    DoMoveMouse("5 5")
    MouseGetPos(&mx, &my)
    OK(mx = 5 && my = 5, "move mouse works: " mx " " my)
    DoWaitForColor("5 5 | FFFFFF | 3 3 | AVG | 200 | stop")
    OK(!RunState.active, "wait for color timeout → stop (or matched: active=" RunState.active ")")
    RunState.active := true
    t := A_TickCount
    DoWaitForColor("5 5 | 123456 | 3 3 | ANY | 300")
    OK(A_TickCount - t >= 280 && A_TickCount - t < 900, "ANY timeout honoured: " (A_TickCount - t) " ms")
    Out("     avg color at 5,5: " Format("{:06X}", RegionAvgColor(4, 4, 3, 3)) "  pixel: " Format("{:06X}", PixelGetColor(5, 5)))
    RunState.active := false

    ; ---- profile round trip through the GUI settings ----
    SetList([NewAction("Type Text", " a|b ", "", 5), NewAction("Run PowerShell", "dir", "", 0)])
    UI.Jitter.Value := 7, UI.Speed.Choose("3x")
    text := SerializeProfile(Doc.actions, CurrentSettings())
    UI.Jitter.Value := 0, UI.Speed.Choose("1x")
    prof := ParseProfile(text)
    ApplySettings(prof.settings)
    OK(prof.actions.Length = 2 && prof.actions[1].value = " a|b " && UI.Jitter.Value = "7" && UI.Speed.Text = "3x", "profile + settings round trip (jitter=" UI.Jitter.Value " speed=" UI.Speed.Text ")")
    UI.Jitter.Value := 0, UI.Speed.Choose("1x")

    ; ---- capture ----
    UI.Type.Choose(Actions.MenuIndex("Drag")), OnTypeChange()
    StartCapture()
    OK(Picker.capturing, "capture started")
    MouseMove(40, 50)
    OnCaptureClick()
    OK(!Picker.capturing && UI.Value.Text = "40 50 | ", "drag capture 1: [" UI.Value.Text "]")
    StartCapture(), MouseMove(60, 70), OnCaptureClick()
    OK(UI.Value.Text = "40 50 | 60 70", "drag capture 2: [" UI.Value.Text "]")
    StartCapture(), CancelCapture()
    OK(!Picker.capturing, "capture cancel")

    ; ---- color picker ----
    UI.Type.Choose(Actions.MenuIndex("Wait for Color")), OnTypeChange()
    UI.Value.Text := "1 1 | 000000 | 3 3 | ANY | 5000 | stop"
    StartColorPick()
    Sleep(250)
    OK(Picker.picking && IsObject(Picker.zoomGui) && Picker.regionW = 3, "color pick started, region restored")
    ResizePickRegion("+WheelUp"), ResizePickRegion("+!WheelUp"), ResizePickRegion("+WheelDown")
    OK(Picker.regionW = 13, "region resize → " Picker.regionW)
    ToggleColorMode()
    Sleep(100)
    MouseMove(30, 30)
    OnColorClick()
    OK(!Picker.picking && !Picker.memDC && RegExMatch(UI.Value.Text, "^30 30 \| [0-9A-F]{6} \| 13 13 \| AVG \| 5000 \| stop$"), "color picked: [" UI.Value.Text "]")
    ToggleColorMode()
    StartColorPick(), Sleep(100), CancelColorPick()
    OK(!Picker.picking && !IsObject(Picker.zoomGui), "color pick cancel")
    Sleep(200)

    ; ---- recorder ----
    SetList([NewAction("Comment", "before", "", 0)])
    Doc.undo := []
    StartRecording()
    OK(Rec.on && IsObject(Rec.hook), "recording started")
    MouseMove(100, 100), OnRecLeftDown(), Sleep(60), OnRecLeftUp()
    Sleep(150)
    OnRecKeyDown(Rec.hook, 0x41, 0x1E)
    Sleep(120)
    OnRecKeyDown(Rec.hook, 0x26, 0x148)
    MouseMove(200, 200), OnRecLeftDown(), MouseMove(300, 260), OnRecLeftUp()
    OnRecRightDown()
    OnRecKeyDown(Rec.hook, 0x1B, 1)
    Sleep(300)
    OK(!Rec.on, "Esc stops recording")
    s := ""
    for a in Doc.actions
        s .= a.type "=" a.value "/" a.delay "  "
    Out("     recorded: " s)
    OK(Doc.actions.Length = 6 && Doc.actions[2].type = "Left Click" && Doc.actions[2].value = "100 100"
        && Doc.actions[3].value = "a" && Doc.actions[4].value = "Up" && Doc.actions[5].type = "Drag"
        && Doc.actions[5].value = "200 200 | 300 260" && Doc.actions[6].type = "Right Click", "recorded actions")
    OK(Doc.actions[2].delay >= 150 && Doc.actions[3].delay >= 100 && Doc.actions[1].delay = 0, "real timing recorded")
    Undo()
    OK(Doc.actions.Length = 1, "one undo removes the recording")
    OK(KeyToSend(Doc.redo[1][4].value) = "{Up}", "recorded Up replays as a key")

    ; ---- hotkey conditions ----
    WinActivate("ahk_id " UI.Main.Hwnd)
    Sleep(200)
    Out("     main active=" (MainIsActive() ? 1 : 0) " listHotkeys=" (ListHotkeysActive() ? 1 : 0) " captureHotkey=" (CaptureHotkeyActive() ? 1 : 0))
    ControlFocus(UI.Delay)
    OK(!ListHotkeysActive(), "Ctrl+Z not hijacked inside an edit field")
    ControlFocus(UI.List)
    OK(ListHotkeysActive(), "Ctrl+Z active on the list")

    ; ---- drag reorder plumbing ----
    SetList([NewAction("Comment", "1", "", 0), NewAction("Comment", "2", "", 0), NewAction("Comment", "3", "", 0)])
    Out("     row at cursor (outside): " ListRowAtCursor())

    Out("DONE")
    ExitApp(0)
}
