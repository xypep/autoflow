; =============================================
;   Recorder.ahk — macro recorder
; =============================================
; Records key presses, left/right clicks and left-button drags with their
; real timing. Input is passed through to the active window while recording.

RecorderHotkeys() => Map("~*LButton", OnRecLeftDown, "~*LButton Up", OnRecLeftUp, "~*RButton", OnRecRightDown)

StartRecording(*) {
    if (RunState.busy) {
        MsgBox("Stop the sequence before recording!", "Key Flow", "Icon!")
        return
    }
    if (Rec.on) {
        StopRecording()
        return
    }
    if (Picker.capturing || Picker.picking)     ; they use the same mouse hotkeys
        return
    Rec.wasDirty := Doc.dirty
    SaveSnapshot()                      ; one Ctrl+Z removes the whole recording
    Rec.on       := true
    Rec.firstRow := Doc.actions.Length + 1
    Rec.lastTick := 0
    Rec.downTick := 0
    UI.Main.Minimize()
    Sleep(300)

    ; V = keys stay visible to the active window.  N = notify us for every key.
    Rec.hook := InputHook("L0 I V")
    Rec.hook.KeyOpt("{All}", "N")
    Rec.hook.OnKeyDown := OnRecKeyDown
    Rec.hook.Start()
    HotIf()                             ; global hotkeys, whatever thread started us
    for key, callback in RecorderHotkeys()
        Hotkey(key, callback, "On")
    RecTip("⏺ Recording  —  Click or type to capture.")
}

StopRecording() {
    if (!Rec.on)
        return
    Rec.on := false
    HotIf()
    for key, _ in RecorderHotkeys()
        try Hotkey(key, "Off")
    if (IsObject(Rec.hook))
        Rec.hook.Stop()
    Rec.hook := ""
    ToolTip(, , , 3)
    UI.Main.Show()
    if (Doc.actions.Length < Rec.firstRow && Doc.undo.Length) {
        Doc.undo.Pop()                  ; nothing recorded: no undo step, no "unsaved changes"
        Doc.dirty := Rec.wasDirty
    }
    ToolTip("✅ Recording stopped — " (Doc.actions.Length - Rec.firstRow + 1) " action(s) recorded.", , , 2)
    SetTimer(ClearCaptureTip, -2000)
}

RecTip(text) {
    ToolTip(text "`nPress ESC to stop.", 10, 10, 3)
}

; Append a recorded action. The time since the previous event becomes the
; previous action's delay, so playback keeps the original rhythm.
RecAdd(a, tick) {
    if (Rec.lastTick && Doc.actions.Length >= Rec.firstRow) {
        Doc.actions[Doc.actions.Length].delay := Clamp(tick - Rec.lastTick, 0, 60000)
        UpdateRow(Doc.actions.Length)
    }
    Rec.lastTick := tick
    AppendAction(a)
    RecTip("⏺ Recorded: " Actions.Display(a.type, a.value, a.mods) "  (" (Doc.actions.Length - Rec.firstRow + 1) " total)")
}

OnRecKeyDown(hook, vk, sc) {
    if (!Rec.on)
        return
    if (vk = 0x1B) {                    ; Escape ends the recording
        SetTimer(StopRecording, -1)
        return
    }
    static modifierVK := Map(0x10,1, 0x11,1, 0x12,1, 0x5B,1, 0x5C,1, 0xA0,1, 0xA1,1, 0xA2,1, 0xA3,1, 0xA4,1, 0xA5,1)
    if (modifierVK.Has(vk))             ; bare Shift/Ctrl/Alt/Win — recorded with the next key
        return
    keyName := GetKeyName(Format("vk{:02X}sc{:03X}", vk, sc))
    if (keyName = "")
        return
    mods := ModsFromFlags(GetKeyState("Ctrl", "P"), GetKeyState("Alt", "P"), GetKeyState("Shift", "P"),
        GetKeyState("LWin", "P") || GetKeyState("RWin", "P"))
    RecAdd(NewAction("Press Key", keyName, mods, 100), A_TickCount)
}

OnRecLeftDown(*) {
    MouseGetPos(&x, &y, &win)
    if (win = UI.Main.Hwnd) {           ; a click on Key Flow itself (e.g. the Record button)
        Rec.downTick := 0
        return
    }
    Rec.downX := x, Rec.downY := y, Rec.downTick := A_TickCount
}

; Released where it was pressed → click.  Moved → drag.
OnRecLeftUp(*) {
    if (!Rec.on || !Rec.downTick)
        return
    MouseGetPos(&x, &y)
    start := Rec.downX " " Rec.downY
    if (Abs(x - Rec.downX) > 8 || Abs(y - Rec.downY) > 8)
        RecAdd(NewAction("Drag", start " | " x " " y, "", 100), Rec.downTick)
    else
        RecAdd(NewAction("Left Click", start, "", 100), Rec.downTick)
    Rec.downTick := 0
}

OnRecRightDown(*) {
    if (!Rec.on)
        return
    MouseGetPos(&x, &y)
    RecAdd(NewAction("Right Click", x " " y, "", 100), A_TickCount)
}
