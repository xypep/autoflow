; =============================================
;   MainGui.ahk — the main window
; =============================================

BuildMainGui() {
    g := Gui(, "Key Flow")
    UI.Main := g
    g.SetFont("s10", "Segoe UI")
    g.BackColor := "13131F"

    g.SetFont("s14 cFFFFFF Bold")
    g.Add("Text", "x20 y12 w900", "Key Flow")
    g.SetFont("s9 c7777AA")
    g.Add("Text", "x20 y40 w900", "Build automation sequences with keys, mouse, text, and more.")
    g.Add("Text", "x0 y62 w1079 h2 Background2D2D4A")

    ; --- Add Action ---
    g.SetFont("s9 cAABBFF Bold")
    g.Add("Text", "x20 y72", "▸  ADD ACTION")

    g.SetFont("s9 cAAAAAA")
    g.Add("Text", "x20 y94",  "Action Type")
    g.Add("Text", "x250 y94", "Value")
    g.Add("Text", "x720 y94", "Delay (ms)")

    g.SetFont("s9 cFFFFFF")
    UI.Type      := g.Add("DropDownList", "x20  y111 w225", Actions.menu)
    UI.Value     := g.Add("ComboBox",     "x250 y111 w405 Background1E1E32 c8899BB", [])
    UI.BtnBrowse := g.Add("Button",       "x660 y108 w50  h28", "📂")
    UI.Delay     := g.Add("Edit",         "x720 y111 w90  Background1E1E32 cFFFFFF", "500")
    btnAdd       := g.Add("Button",       "x820 y108 w90  h28", "➕ Add")
    UI.BtnBrowse.Visible := false
    UI.BtnBrowse.OnEvent("Click", BrowseForValue)
    g.SetFont("s7 c556699")
    UI.Hint := g.Add("Text", "x250 y140 w660 h28", "")
    UI.Hint.Visible := false

    btnAdd.SetFont("s9 Bold")
    btnAdd.OnEvent("Click", AddAction)
    UI.Type.OnEvent("Change", OnTypeChange)
    UI.Value.OnEvent("Change", OnValueChange)

    ; --- Row 2: Modifier checkboxes (key types) ---
    g.SetFont("s9 cAAAAAA")
    lblMod      := g.Add("Text",     "x20 y148", "Modifiers:")
    UI.ChkCtrl  := g.Add("CheckBox", "x90  y146 w58 cFFFFFF Background1E1E32", "Ctrl")
    UI.ChkAlt   := g.Add("CheckBox", "x150 y146 w52 cFFFFFF Background1E1E32", "Alt")
    UI.ChkShift := g.Add("CheckBox", "x204 y146 w58 cFFFFFF Background1E1E32", "Shift")
    UI.ChkWin   := g.Add("CheckBox", "x264 y146 w50 cFFFFFF Background1E1E32", "Win")
    UI.Symbols  := g.Add("Text",     "x320 y149 w100 c5588FF", "")
    for chk in [UI.ChkCtrl, UI.ChkAlt, UI.ChkShift, UI.ChkWin] {
        chk.SetFont("s9")
        chk.OnEvent("Click", RefreshSymbols)
    }

    ; --- Row 2: Capture row (mouse types) ---
    lblCapture := g.Add("Text", "x20 y148 cAAAAAA", "Mouse Position:")
    btnCapture := g.Add("Button", "x130 y144 w180 h26", "🎯 Capture Position")
    btnCapture.SetFont("s9 Bold")
    btnCapture.OnEvent("Click", StartCapture)
    g.SetFont("s8 c555577")
    lblCaptureHint := g.Add("Text", "x318 y149 w300", "Click button, then click anywhere  |  Shift+Space")

    ; --- Row 2: Color pick row (Wait for Color) ---
    lblColor     := g.Add("Text", "x20 y148 cAAAAAA", "Color Picker:")
    btnPickColor := g.Add("Button", "x120 y144 w140 h26", "🎨 Pick Color")
    btnPickColor.SetFont("s9 Bold")
    btnPickColor.OnEvent("Click", StartColorPick)
    UI.BtnColorMode := g.Add("Button", "x268 y144 w70 h26", Picker.mode)
    UI.BtnColorMode.SetFont("s9 Bold")
    UI.BtnColorMode.OnEvent("Click", ToggleColorMode)
    g.SetFont("s8 c555577")
    lblColorHint := g.Add("Text", "x346 y149 w500", "🎨 Pick = choose color   |   Shift+Scroll = resize region   |   Tab = toggle mode")

    ; Optional rows as [control, y-offset relative to the row] groups.
    ; All hidden by default — OnTypeChange shows the right one.
    UI.ModRow     := [[lblMod, 0], [UI.ChkCtrl, -2], [UI.ChkAlt, -2], [UI.ChkShift, -2], [UI.ChkWin, -2], [UI.Symbols, 1]]
    UI.CaptureRow := [[lblCapture, 0], [btnCapture, -4], [lblCaptureHint, 1]]
    UI.ColorRow   := [[lblColor, 0], [btnPickColor, -4], [UI.BtnColorMode, -4], [lblColorHint, 1]]
    ShowRow(UI.ModRow,     false)
    ShowRow(UI.CaptureRow, false)
    ShowRow(UI.ColorRow,   false)

    g.Add("Text", "x0 y202 w1079 h1 Background2D2D4A")

    ; --- Action List ---
    g.SetFont("s9 cAABBFF Bold")
    g.Add("Text", "x20 y210", "▸  ACTION LIST")
    g.SetFont("s9 c666688")
    g.Add("Text", "x650 y210", "Double-click a row to edit  ·  drag to reorder")

    ; NoSortHdr: the header is not clickable, so rows always stay in run order
    UI.List := g.Add("ListView",
        "x20 y228 w930 h225 -Multi Grid NoSortHdr Background1A1A2E cEEEEFF",
        ["#", "Type", "Value", "Delay (ms)"])
    UI.List.ModifyCol(1, 40)
    UI.List.ModifyCol(2, 200)
    UI.List.ModifyCol(3, 540)
    UI.List.ModifyCol(4, 120)
    UI.List.OnEvent("DoubleClick", EditAction)
    UI.List.OnNotify(-109, OnListBeginDrag)          ; LVN_BEGINDRAG

    btnUp    := g.Add("Button", "x960 y228 w80 h35", "▲ Up")
    btnDown  := g.Add("Button", "x960 y269 w80 h35", "▼ Dn")
    btnDel   := g.Add("Button", "x960 y317 w80 h35", "🗑️ Del")
    btnClear := g.Add("Button", "x960 y358 w80 h35", "🧹 All")
    for pair in [[btnUp, MoveUp], [btnDown, MoveDown], [btnDel, DelRow], [btnClear, ClearAll]] {
        pair[1].SetFont("s9")
        pair[1].OnEvent("Click", pair[2])
    }

    g.Add("Text", "x0 y462 w1079 h1 Background2D2D4A")

    ; --- Settings ---
    g.SetFont("s9 cAABBFF Bold")
    g.Add("Text", "x20 y472", "▸  SETTINGS")
    g.SetFont("s9 cAAAAAA")
    g.Add("Text", "x20  y496", "Repetitions")
    g.Add("Text", "x200 y496", "Pause between runs (ms)")
    g.SetFont("s9 cFFFFFF")
    UI.RepeatCount := g.Add("Edit", "x20  y514 w100 Background1E1E32 cFFFFFF", "1")
    UI.LoopDelay   := g.Add("Edit", "x200 y514 w100 Background1E1E32 cFFFFFF", "1000")
    g.SetFont("s8 c444466")
    g.Add("Text", "x125 y518", "(0 = ∞ loop)")
    g.SetFont("s9 cAAAAAA")
    g.Add("Text", "x320 y496", "Jitter (±ms)")
    g.Add("Text", "x430 y496", "Speed")
    g.SetFont("s9 cFFFFFF")
    UI.Jitter := g.Add("Edit",         "x320 y514 w80  Background1E1E32 cFFFFFF", "0")
    UI.Speed  := g.Add("DropDownList", "x430 y514 w70  Background1E1E32 cFFFFFF", ["0.25x","0.5x","0.75x","1x","1.5x","2x","3x","5x"])
    UI.Speed.Choose(4)
    g.SetFont("s8 c555577")
    g.Add("Text", "x515 y502", "Hotkeys:")
    g.Add("Text", "x515 y518", "F6 Start     F7 Pause / Resume     F8 Stop")
    g.Add("Text", "x0 y544 w1079 h1 Background2D2D4A")

    ; --- Controls ---
    btnStart := g.Add("Button", "x20  y557 w240 h45", "▶   START  (F6)")
    btnPause := g.Add("Button", "x270 y557 w240 h45", "⏸   PAUSE  (F7)")
    btnStop  := g.Add("Button", "x520 y557 w240 h45", "⏹   STOP  (F8)")
    for pair in [[btnStart, StartAuto], [btnPause, PauseAuto], [btnStop, StopAuto]] {
        pair[1].SetFont("s11 cFFFFFF Bold")
        pair[1].OnEvent("Click", pair[2])
    }

    UI.Status := g.Add("Text", "x775 y557 w90 h45 BackgroundFF3355 cFFFFFF Center", "STOPPED")
    UI.Status.SetFont("s10 Bold")

    g.Add("Text", "x0 y612 w1079 h1 Background2D2D4A")

    btnSave   := g.Add("Button", "x20  y622 w150 h30", "💾  Save Profile")
    btnLoad   := g.Add("Button", "x180 y622 w150 h30", "📂  Load Profile")
    btnRecord := g.Add("Button", "x340 y622 w160 h30", "⏺  Record Macro")
    btnUndo   := g.Add("Button", "x510 y622 w115 h30", "↩  Undo  (Ctrl+Z)")
    btnRedo   := g.Add("Button", "x635 y622 w115 h30", "↪  Redo  (Ctrl+Y)")
    for pair in [[btnSave, SaveProfile], [btnLoad, LoadProfile], [btnRecord, StartRecording], [btnUndo, Undo], [btnRedo, Redo]] {
        pair[1].SetFont("s9")
        pair[1].OnEvent("Click", pair[2])
    }

    UI.Type.Choose(Actions.MenuIndex("Press Key"))
    OnTypeChange()
    LoadExamples()
    MarkSaved()

    g.OnEvent("Close", OnMainClose)
    g.Show("w1079 h666")

    ; Internal Edit control of the value ComboBox (needed for caret positioning)
    UI.valueEdit := DllCall("FindWindowEx", "Ptr", UI.Value.Hwnd, "Ptr", 0, "Str", "Edit", "Ptr", 0, "Ptr")
}

; Starter list shown on launch (does not count as an unsaved change)
LoadExamples() {
    for a in [
        NewAction("Press Key",   "F5",           "^", 500),
        NewAction("Type Text",   "Hello World!", "",  1000),
        NewAction("Left Click",  "960 540",      "",  500),
        NewAction("Scroll Down", "3 ticks",      "",  300),
        NewAction("Wait (ms)",   "2000 ms",      "",  0)
    ]
        AppendAction(a)
}

; Ask before throwing away unsaved work. Returning true keeps the window open.
OnMainClose(*) {
    if (HasUnsavedChanges() && Doc.actions.Length > 0) {
        answer := MsgBox("Save your changes before closing?", "Key Flow", "YesNoCancel Icon?")
        if (answer = "Cancel" || (answer = "Yes" && !SaveProfile()))
            return true
    }
    ExitApp()
}

; --- Hotkey conditions (used by #HotIf in the main script) --------------

MainIsActive() => IsObject(UI.Main) && WinActive("ahk_id " UI.Main.Hwnd)

; Ctrl+Z / Ctrl+Y undo list edits — but not while typing in a text field,
; where they must keep their normal meaning.
ListHotkeysActive() {
    if (!MainIsActive())
        return false
    try {
        if (WinGetClass(ControlGetFocus("A")) = "Edit")
            return false
    }
    return true
}

; Shift+Space only starts a capture when it can be used: our window is
; active and the selected action takes a position.
CaptureHotkeyActive() => MainIsActive() && (def := CurrentDef()) && def.capture != ""

; --- Type / value box ---------------------------------------------------

; Definition of the action selected in the type dropdown ("" for a separator)
CurrentDef() => Actions.FromLabel(UI.Type.Text)

OnTypeChange(*) {
    def := CurrentDef()
    if (!def) {
        ; A category separator was picked → move on to the first action below it
        next := UI.Type.Value
        loop Actions.menu.Length {
            next := Mod(next, Actions.menu.Length) + 1
            if (!Actions.IsSeparator(Actions.menu[next]))
                break
        }
        UI.Type.Choose(next)
        def := CurrentDef()
    }

    UI.Hint.Text    := def.hint
    UI.Hint.Visible := (def.hint != "")

    ; Modifier/capture/color rows sit at y=146 normally, or y=170 below a hint
    rowY := (def.hint != "") ? 170 : 146
    ShowRow(UI.ModRow,     def.mods,           rowY)
    ShowRow(UI.CaptureRow, def.capture != "",  rowY)
    ShowRow(UI.ColorRow,   def.colorPick,      rowY)
    UI.BtnBrowse.Visible := (def.browse != "")

    for chk in [UI.ChkCtrl, UI.ChkAlt, UI.ChkShift, UI.ChkWin]
        chk.Value := 0
    UI.Symbols.Text := ""

    UI.searchable := def.searchable
    UI.lastSearch := ""
    PopulateValues(def)
}

; Show/hide a control group and (optionally) move it to row position y
ShowRow(ctrls, show, y := "") {
    for c in ctrls {
        if (y != "")
            c[1].Move(, y + c[2])
        c[1].Visible := show
    }
}

; Fill the value ComboBox for an action definition
PopulateValues(def) {
    UI.valueItems := []
    UI.Value.Delete()
    if (def.auto) {
        UI.Value.Add(["(automatic)"])
        UI.Value.Choose(1)
        UI.Value.Enabled := false
        return
    }
    UI.Value.Enabled := true
    UI.valueItems := Actions.Presets(def)
    if (UI.valueItems.Length) {
        UI.Value.Add(UI.valueItems)
        UI.Value.Choose(1)
    }
}

; Live search: typing in the value box filters long preset lists
OnValueChange(*) {
    if (!UI.searchable || UI.filtering || UI.valueItems.Length = 0)
        return
    ; Loop: a key typed while the list was being rebuilt raises a Change event
    ; that the guard above drops, so the text is re-read until it is stable.
    loop {
        cur := UI.Value.Text
        if (cur = UI.lastSearch)
            return
        UI.lastSearch := cur
        for item in UI.valueItems {
            if (item = cur)
                return                   ; picked from the list, not typed
        }
        FilterValues(cur)
    }
}

; Show only the entries containing the query.
; The list is edited item by item (CB_RESETCONTENT would also wipe the edit
; field), so the text being typed is never touched while the list is open.
FilterValues(query) {
    static CB_ADDSTRING := 0x0143, CB_DELETESTRING := 0x0144, CB_GETCOUNT := 0x0146
         , CB_SHOWDROPDOWN := 0x014F, CB_GETDROPPEDSTATE := 0x0157, EM_SETSEL := 0x00B1
    UI.filtering := true
    try {
        q := Trim(query)
        hwnd := UI.Value.Hwnd
        loop SendMessage(CB_GETCOUNT, 0, 0, hwnd)
            SendMessage(CB_DELETESTRING, 0, 0, hwnd)
        found := 0
        for item in UI.valueItems {
            if (q = "" || InStr(item, q)) {
                SendMessage(CB_ADDSTRING, 0, StrPtr(item), hwnd)
                found++
            }
        }
        if (!found)
            SendMessage(CB_ADDSTRING, 0, StrPtr("(no results)"), hwnd)
        if (!SendMessage(CB_GETDROPPEDSTATE, 0, 0, hwnd)) {
            ; Opening the list auto-completes the edit field to the first
            ; matching item - put the typed text back, caret at the end.
            SendMessage(CB_SHOWDROPDOWN, 1, 0, hwnd)
            if (UI.Value.Text != query) {
                UI.Value.Text := query
                if (UI.valueEdit)
                    SendMessage(EM_SETSEL, StrLen(query), StrLen(query), UI.valueEdit)
            }
        }
    } finally {
        UI.filtering := false
    }
}

; Modifier string from the main window's checkboxes
BuildMods() {
    return ModsFromFlags(UI.ChkCtrl.Value, UI.ChkAlt.Value, UI.ChkShift.Value, UI.ChkWin.Value)
}

RefreshSymbols(*) {
    mods := BuildMods()
    UI.Symbols.Text := (mods = "") ? "" : "[" mods "]"
}

; File dialog for a definition's browse kind; returns "" on cancel
BrowseFile(kind) {
    switch kind {
        case "image": return FileSelect("3", , "Select an image file", "Image Files (*.png; *.bmp; *.gif)")
        case "ps1":   return FileSelect("3", , "Select a PowerShell script", "PowerShell Script (*.ps1)")
    }
    return FileSelect("3", , "Select a program", "Programs (*.exe)")
}

BrowseForValue(*) {
    def := CurrentDef()
    if (def && (path := BrowseFile(def.browse)) != "")
        UI.Value.Text := path
}

; --- Run settings + status ----------------------------------------------

; Settings of a run, with junk input replaced by safe defaults
ReadRunSettings() {
    return {
        maxRuns:  Max(0, SafeInt(UI.RepeatCount.Value, 1)),   ; 0 = infinite
        loopWait: Max(0, SafeInt(UI.LoopDelay.Value, 1000)),
        jitter:   Max(0, SafeInt(UI.Jitter.Value, 0)),
        speed:    ParseSpeed(UI.Speed.Text)
    }
}

; Run settings as stored in a profile
CurrentSettings() {
    return Map(
        "Repetitions", UI.RepeatCount.Value,
        "LoopDelay",   UI.LoopDelay.Value,
        "Jitter",      UI.Jitter.Value,
        "Speed",       UI.Speed.Text
    )
}

; Apply the settings found in a profile (missing ones are left alone)
ApplySettings(settings) {
    for name, ctrl in Map("Repetitions", UI.RepeatCount, "LoopDelay", UI.LoopDelay, "Jitter", UI.Jitter) {
        if (settings.Has(name) && IsInteger(Trim(settings[name])))
            ctrl.Value := Trim(settings[name])
    }
    if (settings.Has("Speed"))
        try UI.Speed.Choose(Trim(settings["Speed"]))
}

SetStatus(state) {
    static colors := Map("RUNNING", "00AA55", "PAUSED", "DD8800", "STOPPED", "FF3355")
    UI.Status.Text := state
    UI.Status.Opt("Background" colors[state])
    UI.Status.Redraw()
}

; Mark the row that is executing (the list may have been edited meanwhile)
HighlightRow(row) {
    if (row <= UI.List.GetCount())
        UI.List.Modify(row, "Select Focus Vis")
}
