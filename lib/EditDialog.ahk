; =============================================
;   EditDialog.ahk — "Edit Action" dialog
; =============================================
; Modal: the main window is disabled while the dialog is open, so the row
; being edited cannot move or disappear underneath it.

EditAction(LV, row) {
    if (!row || row > Doc.actions.Length)
        return
    a    := Doc.actions[row]
    main := UI.Main

    dlg := Gui("+Owner" main.Hwnd, "Edit Action")
    dlg.SetFont("s10", "Segoe UI")
    dlg.BackColor := "13131F"
    dlg.SetFont("s9 cDDDDDD")

    dlg.Add("Text", "x10 y10", "Action Type:")
    dType := dlg.Add("DropDownList", "x10 y28 w340", Actions.menu)
    idx := Actions.MenuIndex(a.type)
    dType.Choose(Actions.IsSeparator(Actions.menu[idx]) ? idx + 1 : idx)   ; unknown type → first action

    dlg.Add("Text", "x10 y63", "Modifier Keys:")
    dCtrl  := dlg.Add("CheckBox", "x10  y81 w60 cFFFFFF", "Ctrl")
    dAlt   := dlg.Add("CheckBox", "x72  y81 w55 cFFFFFF", "Alt")
    dShift := dlg.Add("CheckBox", "x129 y81 w60 cFFFFFF", "Shift")
    dWin   := dlg.Add("CheckBox", "x191 y81 w55 cFFFFFF", "Win")
    dSyms  := dlg.Add("Text",     "x248 y84 w100 c5588FF", "")
    modChecks := [dCtrl, dAlt, dShift, dWin]
    for i, chk in modChecks {
        chk.Value := InStr(a.mods, SubStr("^!+#", i, 1)) ? 1 : 0
        chk.OnEvent("Click", RefreshSyms)
    }

    dlg.Add("Text", "x10 y112", "Value:")
    dValue  := dlg.Add("ComboBox", "x10 y130 w295 Background1E1E32 c8899BB", [])
    dBrowse := dlg.Add("Button",   "x308 y128 w42 h26", "📂")
    dBrowse.OnEvent("Click", DoBrowse)

    dlg.SetFont("s7 c556699")
    dHint := dlg.Add("Text", "x10 y157 w340 h42", "")
    dlg.SetFont("s9 cDDDDDD")

    dlg.Add("Text", "x10 y204", "Delay (ms):")
    dDelay := dlg.Add("Edit", "x10 y222 w340 Background1E1E32 cFFFFFF", a.delay)

    ; --- Notification sound row (only shown for Notification) ---
    dSoundLbl := dlg.Add("Text", "x10 y258", "Sound:")
    dSound    := dlg.Add("DropDownList", "x10 y276 w250 Background1E1E32 cFFFFFF", BuildSoundList())
    dPreview  := dlg.Add("Button", "x265 y274 w85 h26", "▶ Preview")
    dPreview.OnEvent("Click", PreviewSound)
    InitSoundChoice()

    okBtn     := dlg.Add("Button", "x10  y314 w160 h32 Default", "✅  Save")
    cancelBtn := dlg.Add("Button", "x190 y314 w160 h32",         "❌  Cancel")
    okBtn.OnEvent("Click",     DoSave)
    cancelBtn.OnEvent("Click", CloseDialog)
    dlg.OnEvent("Close",  CloseDialog)
    dlg.OnEvent("Escape", CloseDialog)
    dType.OnEvent("Change", OnDTypeChange)

    ; Fill the type-dependent parts, then put the stored value back in
    ApplyType(SelectedDef())
    if (a.value != "(auto)" && !SelectedDef().auto) {
        np := SplitFields(a.value)
        ; For Notification the 3rd field (sound) has its own dropdown —
        ; show only "title | message" in the value box.
        dValue.Text := (a.type = "Notification" && np.Length >= 2) ? np[1] " | " np[2] : a.value
    }

    main.Opt("+Disabled")
    dlg.Show("w360 h362")

    ; ------------------------------------------------------------------

    SelectedDef() => Actions.FromLabel(dType.Text)

    CloseDialog(*) {
        main.Opt("-Disabled")           ; re-enable first so the main window gets the focus back
        dlg.Destroy()
    }

    DoBrowse(*) {
        p := BrowseFile(SelectedDef().browse)
        if (p != "")
            dValue.Text := p
    }

    ; Presets first, separator, then every .wav in the Media folder
    BuildSoundList() {
        list := []
        for name, _ in ToastSoundPresets()
            list.Push(name)
        list.Push("default")
        list.Push("──────────")
        loop files A_WinDir "\Media\*.wav"
            list.Push(A_LoopFileName)
        return list
    }

    ; Select the sound stored in the 3rd value field, default "notify"
    InitSoundChoice() {
        p   := SplitFields(a.value)
        cur := (a.type = "Notification" && p.Length >= 3 && p[3] != "") ? p[3] : "notify"
        try {
            dSound.Choose(cur)
        } catch {
            try dSound.Choose("notify")
        }
    }

    PreviewSound(*) {
        sel := dSound.Text
        if (sel != "" && !InStr(sel, "──"))
            PlayToastSound(sel)
    }

    RefreshSyms(*) {
        m := ModsFromFlags(dCtrl.Value, dAlt.Value, dShift.Value, dWin.Value)
        dSyms.Text := (m = "") ? "" : "[" m "]"
    }

    ; Adjust every type-dependent control to a definition
    ApplyType(def) {
        dValue.Delete()
        dValue.Enabled := !def.auto
        items := def.auto ? ["(automatic)"] : Actions.Presets(def)
        if (items.Length) {
            dValue.Add(items)
            dValue.Choose(1)
        }
        dHint.Text      := def.hint
        dBrowse.Visible := (def.browse != "")
        for chk in modChecks
            chk.Enabled := def.mods
        RefreshSyms()
        isNote := (def.id = "Notification")
        dSoundLbl.Visible := isNote
        dSound.Visible    := isNote
        dPreview.Visible  := isNote
    }

    OnDTypeChange(*) {
        if (!SelectedDef())                                  ; separator → next action
            dType.Choose(dType.Value + 1)
        ApplyType(SelectedDef())
    }

    DoSave(*) {
        def := SelectedDef()
        if (!def || row > Doc.actions.Length)
            return
        delay := Trim(dDelay.Value)
        if (!IsInteger(delay) || Integer(delay) < 0) {
            MsgBox("Delay must be a whole number of milliseconds (0 or more).", "Key Flow", "Icon! Owner" dlg.Hwnd)
            return
        }
        value := def.keepSpaces ? dValue.Text : Trim(dValue.Text)
        if (problem := Actions.Validate(def, value)) {
            MsgBox(problem, "Key Flow", "Icon! Owner" dlg.Hwnd)
            return
        }
        ; For Notification, attach the chosen sound as the 3rd field:
        ; title | message | sound
        if (def.id = "Notification") {
            snd := dSound.Text
            if (snd = "" || InStr(snd, "──"))
                snd := "notify"
            p := SplitFields(value)
            value := (p.Length >= 2 ? p[1] " | " p[2] : "Key Flow | " p[1]) " | " snd
        }
        mods := def.mods ? ModsFromFlags(dCtrl.Value, dAlt.Value, dShift.Value, dWin.Value) : ""

        SaveSnapshot()
        Doc.actions[row] := NewAction(def.id, def.auto ? "(auto)" : value, mods, Integer(delay))
        UpdateRow(row)
        CloseDialog()
    }
}
