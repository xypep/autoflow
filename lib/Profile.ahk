; =============================================
;   Profile.ahk — saving and loading profiles
; =============================================
; File format (UTF-8 text):
;
;   #KEYFLOW v3
;   @Repetitions=1                 ← run settings (v3+)
;   Press Key|500|^|F5             ← type|delay|mods|value, fields escaped
;
; Older formats still load:  v2 (no settings), v1 (unescaped pipes) and the
; original  type§value§delay§mods  format.

; --- Pure text <-> data (unit-tested) -----------------------------------

; list: [{type, value, mods, delay}]   settings: Map(name → value)
SerializeProfile(list, settings) {
    text := "#KEYFLOW v3`n"
    for name, value in settings
        text .= "@" name "=" EscapeField(value "") "`n"
    for a in list
        text .= EscapeField(a.type) "|" a.delay "|" EscapeField(a.mods) "|" EscapeField(a.value) "`n"
    return text
}

; Returns { actions: [...], settings: Map, version: n }. Never throws on bad
; input — lines that cannot be understood are skipped.
ParseProfile(text) {
    result  := { actions: [], settings: Map(), version: 1 }
    isFirst := true
    for rawLine in StrSplit(text, "`n", "`r") {
        if (Trim(rawLine) = "")
            continue
        if (isFirst) {
            isFirst := false
            if (SubStr(rawLine, 1, 9) = "#KEYFLOW ") {
                if (RegExMatch(rawLine, "v(\d+)", &m))
                    result.version := Integer(m[1])
                continue
            }
        }
        action := (result.version >= 2)
            ? ParseEscapedLine(rawLine, result.settings)
            : ParseLegacyLine(Trim(rawLine))
        if (action)
            result.actions.Push(action)
    }
    return result
}

; v2/v3 line. Leading/trailing spaces of the value are kept on purpose.
ParseEscapedLine(line, settings) {
    if (SubStr(line, 1, 1) = "@") {                       ; @Name=value
        if (eq := InStr(line, "="))
            settings[Trim(SubStr(line, 2, eq - 2))] := UnescapeField(SubStr(line, eq + 1))
        return ""
    }
    parts := StrSplit(line, "|", , 4)                     ; MaxParts keeps "|" inside the value
    if (parts.Length < 4)
        return ""
    return NewAction(Actions.Resolve(Trim(UnescapeField(parts[1]))), UnescapeField(parts[4]),
        UnescapeField(parts[3]), Max(0, SafeInt(parts[2], 0)))
}

; Formats written before the "#KEYFLOW" header existed
ParseLegacyLine(line) {
    if (InStr(line, "§")) {                               ; oldest: type§value§delay§mods
        old := StrSplit(line, "§")
        if (old.Length < 3)
            return ""
        return NewAction(Actions.Resolve(Trim(old[1])), old[2],
            (old.Length >= 4) ? old[4] : "", Max(0, SafeInt(old[3], 0)))
    }
    parts := StrSplit(line, "|", , 4)                     ; v1: type|delay|mods|value
    if (parts.Length < 4)
        return ""
    return NewAction(Actions.Resolve(Trim(parts[1])), parts[4], parts[3], Max(0, SafeInt(parts[2], 0)))
}

; Human-readable list of the actions that can start programs, run commands or
; kill processes ("" if there are none) — shown before a profile is loaded.
DescribeRiskyActions(list) {
    lines := [], total := 0
    for i, a in list {
        def := Actions.Get(a.type)
        if (!def || !Actions.IsRisky(def, a.value))
            continue
        total++
        if (lines.Length < 8)
            lines.Push("•  Row " i ":  " a.type "  —  " (StrLen(a.value) > 70 ? SubStr(a.value, 1, 70) "…" : a.value))
    }
    text := ""
    for line in lines
        text .= line "`n"
    if (total > lines.Length)
        text .= "…and " (total - lines.Length) " more`n"
    return text
}

; --- Unsaved changes ----------------------------------------------------

; The run settings are compared with their last saved state, so typing a value
; and changing it back does not count as a change.
SettingsText() => SerializeProfile([], CurrentSettings())

HasUnsavedChanges() => Doc.dirty || SettingsText() !== Doc.savedSettings

; The list and the run settings now match what is on disk
MarkSaved() {
    Doc.dirty := false
    Doc.savedSettings := SettingsText()
}

; --- UI -----------------------------------------------------------------

; Returns true when the profile was written
SaveProfile(*) {
    path := FileSelect("S16", "MyProfile.txt", "Save Profile", "Text File (*.txt)")
    if (!path)
        return false
    SplitPath(path, , , &ext)
    if (ext = "") {                                       ; keep it visible in the Load dialog
        path .= ".txt"
        if (FileExist(path) && MsgBox(path "`nalready exists. Replace it?", "Save Profile", "YesNo Icon!") != "Yes")
            return false
    }
    try {
        f := FileOpen(path, "w", "UTF-8")
        f.Write(SerializeProfile(Doc.actions, CurrentSettings()))
        f.Close()
    } catch as e {
        MsgBox("Save failed: " e.Message, "Key Flow", "Icon!")
        return false
    }
    MarkSaved()
    MsgBox("Profile saved!", "Key Flow", "Iconi")
    return true
}

LoadProfile(*) {
    path := FileSelect(1, , "Load Profile", "Text File (*.txt)")
    if (!path || !FileExist(path))
        return
    try {
        profile := ParseProfile(FileRead(path))
    } catch as e {
        MsgBox("Could not read the file: " e.Message, "Key Flow", "Icon!")
        return
    }
    ; Nothing is touched until the file has proven to be a usable profile.
    if (profile.actions.Length = 0) {
        MsgBox("No actions found in this file.`nYour current list was not changed.", "Key Flow", "Icon!")
        return
    }
    risky := DescribeRiskyActions(profile.actions)
    if (risky != "" && MsgBox("This profile contains actions that start programs, run commands or force-close programs:`n`n"
            . risky "`nOnly load profiles you trust. Load it?", "Key Flow — check before loading", "YesNo Icon! Default2") != "Yes")
        return

    SaveSnapshot()                                        ; Ctrl+Z brings the previous list back
    Doc.actions := profile.actions
    RebuildList()
    ApplySettings(profile.settings)
    MarkSaved()
    MsgBox("Loaded " Doc.actions.Length " actions.", "Key Flow", "Iconi")
}
