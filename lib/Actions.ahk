; =============================================
;   Actions.ahk — the action registry
; =============================================
; Every action type is defined ONCE here. To add a new action, add one
; Define() block in RegisterActions() — nothing else needs to change.
;
; Definition fields (all optional except id and run):
;   id          stable name, also written to profile files      "Press Key"
;   icon        emoji shown in front of the id in the UI
;   auto        true = takes no value
;   mods        true = Ctrl/Alt/Shift/Win checkboxes apply
;   presets     dropdown entries;  presetsFn = function returning them live
;   hint        help text shown under the value box
;   capture     "pos" | "drag"  → 🎯 Capture Position fills the value
;   colorPick   true → 🎨 color picker fills the value
;   browse      "exe" | "image" | "ps1"  → 📂 file dialog
;   expand      false = the handler receives the raw value (no $var expansion)
;   varWrite    true = first field is the variable the action writes
;   keepSpaces  true = leading/trailing spaces of the value are significant
;   danger      true = can run commands / kill processes (confirmed on load),
;               or (value) => true/false when it depends on the value
;   display     (value, mods) => text for the list's Value column
;   validate    (value) => "" or an error message
;   run         (action, value) => executes the action

class Actions {
    static defs    := []      ; ordered definitions
    static menu    := []      ; dropdown entries, including category separators
    static byId    := Map()
    static byLabel := Map()
    static ready   := false

    static Init() {
        if (this.ready)
            return
        this.ready := true
        this.byId.CaseSense := "Off"
        RegisterActions()
    }

    static Category(name) {
        this.menu.Push("━━━━━━━━ " name " ━━━━━━━━")
    }

    static Define(def) {
        static defaults := Map(
            "icon", "", "auto", false, "mods", false, "presets", [], "hint", "",
            "capture", "", "colorPick", false, "browse", "", "expand", true,
            "varWrite", false, "keepSpaces", false, "danger", false
        )
        for name, value in defaults {
            if (!def.HasOwnProp(name))
                def.%name% := value
        }
        def.label      := (def.icon != "" ? def.icon " " : "") def.id
        def.searchable := !def.auto && (def.HasOwnProp("presetsFn") || def.presets.Length > 6)
        this.defs.Push(def)
        this.menu.Push(def.label)
        this.byId[def.id]       := def
        this.byLabel[def.label] := def
    }

    ; Definition for an id ("Press Key"), or "" if unknown
    static Get(id) => this.byId.Get(id, "")

    ; Definition for a dropdown entry ("⌨️ Press Key"), or "" for separators
    static FromLabel(label) => this.byLabel.Get(label, "")

    ; Accepts an id or a label (old profiles) → id, or the input if unknown
    static Resolve(name) {
        if (this.byId.Has(name))
            return this.byId[name].id
        plain := StripEmoji(name)
        return this.byId.Has(plain) ? this.byId[plain].id : name
    }

    static Label(id) => this.byId.Has(id) ? this.byId[id].label : id

    static IsSeparator(label) => SubStr(label, 1, 4) = "━━━━"

    ; Position of an id in the dropdown (1 if unknown)
    static MenuIndex(id) {
        lbl := this.Label(id)
        for i, entry in this.menu {
            if (entry = lbl)
                return i
        }
        return 1
    }

    ; Dropdown entries for a definition (live list if it has presetsFn)
    static Presets(def) {
        if (def.HasOwnProp("presetsFn")) {
            fn := def.presetsFn
            return fn()
        }
        return def.presets
    }

    ; Text for the list's Value column
    static Display(id, value, mods) {
        if (value = "(auto)")
            return "—"
        def := this.Get(id)
        if (!def || !def.HasOwnProp("display"))
            return value
        fn := def.display
        return fn(value, mods)
    }

    ; Must this action be confirmed before a profile containing it is loaded?
    static IsRisky(def, value) {
        danger := def.danger
        return IsObject(danger) ? danger(value) : danger
    }

    ; "" when the value is acceptable, otherwise an error message
    static Validate(def, value) {
        if (def.auto)
            return ""
        if (Trim(value) = "" || value = "(automatic)" || value = "(no results)")
            return "Please enter or select a value!"
        if (!def.HasOwnProp("validate"))
            return ""
        if (def.expand && InStr(value, "$"))
            return ""                       ; contains a $variable → checked at run time
        fn := def.validate
        return fn(value)
    }
}

; =============================================
;   Definitions
; =============================================

RegisterActions() {
    A := Actions
    keys := ["F1","F2","F3","F4","F5","F6","F7","F8","F9","F10","F11","F12",
             "Enter","Space","Tab","Escape","Backspace","Delete",
             "Home","End","Page Up","Page Down",
             "Arrow Up","Arrow Down","Arrow Left","Arrow Right",
             "Print Screen","Insert","Caps Lock","Num Lock",
             "a","b","c","d","e","f","g","h","i","j","k","l","m",
             "n","o","p","q","r","s","t","u","v","w","x","y","z",
             "0","1","2","3","4","5","6","7","8","9"]
    clickPos := ["Current Position","100 100","500 300","960 540","1280 720"]
    ticks    := ["1 tick","2 ticks","3 ticks","5 ticks","10 ticks"]
    steps    := ["1 step","2 steps","5 steps","10 steps"]
    winHint  := "Select a process from the list (e.g. notepad.exe) — works even if the window title changes.     Use 'Current Window' for whatever is active at the time."

    ; ---------------------------------------------------------------- KEYS
    A.Category("KEYS")
    A.Define({ id: "Press Key", icon: "⌨️", mods: true, presets: keys,
        display: (v, m) => ModsLabel(m) v,
        run: (a, v) => Send(KeyToSend(v, a.mods)) })
    A.Define({ id: "Hotkey Combo", icon: "🔗",
        presets: ["Ctrl+C  (Copy)","Ctrl+V  (Paste)","Ctrl+X  (Cut)",
                  "Ctrl+Z  (Undo)","Ctrl+Y  (Redo)","Ctrl+A  (Select All)",
                  "Ctrl+S  (Save)","Ctrl+W  (Close Tab)","Ctrl+T  (New Tab)",
                  "Ctrl+N  (New)","Ctrl+Shift+Z  (Redo)","Alt+F4  (Close Window)",
                  "Ctrl+Shift+Esc  (Task Manager)","Win+D  (Show Desktop)",
                  "Win+E  (Explorer)","Win+R  (Run Dialog)"],
        hint: "Pick a combo or type your own, e.g.  Ctrl+Alt+K   or   Win+Shift+S.",
        run: (a, v) => Send(ComboToSend(v)) })

    ; --------------------------------------------------------------- MOUSE
    A.Category("MOUSE")
    for spec in [["Left Click", ""], ["Right Click", "Right"], ["Double Click", "2"], ["Middle Click", "Middle"]]
        A.Define(ClickDef(spec[1], spec[2], clickPos))
    A.Define({ id: "Hold Left",     icon: "🖱️", auto: true, run: (a, v) => HoldButton("Left",  true)  })
    A.Define({ id: "Release Left",  icon: "🖱️", auto: true, run: (a, v) => HoldButton("Left",  false) })
    A.Define({ id: "Hold Right",    icon: "🖱️", auto: true, run: (a, v) => HoldButton("Right", true)  })
    A.Define({ id: "Release Right", icon: "🖱️", auto: true, run: (a, v) => HoldButton("Right", false) })
    A.Define({ id: "Drag", icon: "🖱️", capture: "drag", presets: ["100 200 | 400 500"],
        hint: "Format:  x1 y1 | x2 y2     Click 🎯 twice — first for start position, second for end position.",
        validate: ValidateDrag,
        display: DisplayDrag,
        run: (a, v) => DoDrag(v) })
    A.Define({ id: "Wait for Color", icon: "🎨", colorPick: true,
        presets: ["500 300 | FF0000", "500 300 | FF0000 | 5 5 | ANY | 10000 | stop"],
        hint: "Format:  x y | RRGGBB | w h | ANY/AVG | timeout ms | on timeout" . "`n"
            . "Only  x y | RRGGBB  is required.   On timeout:  continue (default),  stop,  or  jump <row/label>.",
        validate: ValidateWaitColor,
        display: DisplayWaitColor,
        run: (a, v) => DoWaitForColor(v) })
    A.Define({ id: "Move Mouse", icon: "➡️", capture: "pos",
        presets: ["100 100","500 300","960 540","1280 720","0 0"],
        validate: (v) => ParseCoords(v) ? "" : "Enter coordinates as  x y  (e.g. 960 540).",
        run: (a, v) => DoMoveMouse(v) })
    A.Define({ id: "Scroll Up", icon: "🔼", presets: ticks, validate: ValidateCount,
        run: (a, v) => DoScroll("Up", v) })
    A.Define({ id: "Scroll Down", icon: "🔽", presets: ticks, validate: ValidateCount,
        run: (a, v) => DoScroll("Down", v) })

    ; -------------------------------------------------------- TEXT & INPUT
    A.Category("TEXT & INPUT")
    A.Define({ id: "Comment", icon: "💬", expand: false,
        presets: ["-- section start --", "-- section end --", "TODO:", "NOTE:"],
        hint: "A note — does nothing during playback.     Use it to mark sections in your action list.",
        run: (a, v) => 0 })
    A.Define({ id: "Type Text", icon: "✏️", keepSpaces: true,
        presets: ["Hello World!","Your text here...","user@example.com","https://"],
        hint: "Types the text.  $varname is replaced by the variable's value.",
        run: (a, v) => SendText(v) })
    A.Define({ id: "Copy",       icon: "📋", auto: true, run: (a, v) => Send("^c") })
    A.Define({ id: "Paste",      icon: "📋", auto: true, run: (a, v) => Send("^v") })
    A.Define({ id: "Cut",        icon: "✂️", auto: true, run: (a, v) => Send("^x") })
    A.Define({ id: "Undo",       icon: "↩️", auto: true, run: (a, v) => Send("^z") })
    A.Define({ id: "Select All", icon: "🔲", auto: true, run: (a, v) => Send("^a") })

    ; -------------------------------------------------------------- SYSTEM
    A.Category("SYSTEM")
    A.Define({ id: "Wait (ms)", icon: "⏳",
        presets: ["100 ms","250 ms","500 ms","1000 ms","2000 ms","3000 ms","5000 ms","10000 ms"],
        validate: ValidateCount,
        run: (a, v) => DoWait(v) })
    ; The value is a full command line ("cmd.exe /c ..."), so everything except
    ; the built-in app names has to be confirmed when a profile is loaded.
    A.Define({ id: "Open Program", icon: "🚀", browse: "exe", presetsFn: ProgramPresets,
        danger: (v) => !FriendlyApps().Has(Trim(v)),
        hint: "Pick from the list (common apps or running processes), paste a full path, or click 📂 to browse.  Full paths like C:\Program Files\...\app.exe work directly.",
        display: DisplayProgram,
        run: (a, v) => DoOpenProgram(v) })
    A.Define({ id: "Volume Up", icon: "🔊", presets: steps, validate: ValidateCount,
        run: (a, v) => DoVolume("Up", v) })
    A.Define({ id: "Volume Down", icon: "🔉", presets: steps, validate: ValidateCount,
        run: (a, v) => DoVolume("Down", v) })
    A.Define({ id: "Mute Toggle", icon: "🔇", auto: true, run: (a, v) => Send("{Volume_Mute}") })
    A.Define({ id: "Screenshot",  icon: "📸", auto: true, run: (a, v) => Send("{PrintScreen}") })
    A.Define({ id: "Lock PC",     icon: "🔒", auto: true, run: (a, v) => DllCall("LockWorkStation") })
    A.Define({ id: "Notification", icon: "🔔",
        presets: ["Key Flow|Step done!", "Key Flow|Loop finished!", "Key Flow|Counter: $counter"],
        hint: "Format:  title | message     e.g.  Key Flow | Step done!     Pick the sound in the edit dialog.  $varname works in both fields.",
        display: DisplayNotification,
        run: (a, v) => DoNotification(v) })
    ; expand: false — "$name" is PowerShell's own variable syntax, and pasting
    ; e.g. clipboard text into a command line would be an injection risk.
    A.Define({ id: "Run PowerShell", icon: "📜", browse: "ps1", danger: true, expand: false,
        presets: ["ipconfig /flushdns", "Start-Sleep -Seconds 5", "Get-Process | Out-File C:\procs.txt", "wsl --shutdown"],
        hint: "Type any PowerShell command or a full path to a .ps1 script (📂 to browse).  Runs hidden in the background.  $variables are not replaced here.",
        run: (a, v) => DoRunPowerShell(v) })
    A.Define({ id: "Open URL", icon: "🌐", presets: ["https://", "www."],
        hint: "Enter a URL — both https://example.com and www.example.com are supported.",
        display: DisplayUrl,
        run: (a, v) => DoOpenUrl(v) })

    ; ------------------------------------------------------------- WINDOWS
    A.Category("WINDOWS")
    A.Define({ id: "Minimize Window", icon: "➖", presetsFn: WindowPresets, hint: winHint,
        run: (a, v) => SafeWin(WinMinimize, v) })
    A.Define({ id: "Maximize Window", icon: "⬜", presetsFn: WindowPresets, hint: winHint,
        run: (a, v) => SafeWin(WinMaximize, v) })
    A.Define({ id: "Close Window", icon: "❌", presetsFn: WindowPresets, hint: winHint,
        run: (a, v) => SafeWin(WinClose, v) })
    A.Define({ id: "Kill Process", icon: "🔫", browse: "exe", danger: true, presetsFn: KillPresets,
        hint: "Enter a process name (e.g. notepad.exe) or paste a full path — the filename is extracted automatically.  Force-closes every instance without asking.",
        run: (a, v) => DoKillProcess(v) })

    ; ----------------------------------------------------------- VARIABLES
    A.Category("VARIABLES")
    A.Define({ id: "Var: Set", icon: "📊", expand: false, varWrite: true,
        presetsFn: () => BuildVarPresets("|0", "counter|0"),
        hint: "Format:  varname | value          e.g.  counter | 0      Sets a variable.  The value may contain $othervar.",
        validate: (v) => ValidateVarFields(v, 2, "varname | value"),
        display: (v, m) => DisplayFields(v, 2, "{1} = {2}"),
        run: (a, v) => DoVarSet(v) })
    A.Define({ id: "Var: Add", icon: "📊", expand: false, varWrite: true,
        presetsFn: () => BuildVarPresets("|1", "counter|1"),
        hint: "Format:  varname | amount          e.g.  counter | 1      Adds the amount to the variable.",
        validate: (v) => ValidateVarFields(v, 2, "varname | amount"),
        display: (v, m) => DisplayFields(v, 2, "{1} + {2}"),
        run: (a, v) => DoVarMath(v, 1) })
    A.Define({ id: "Var: Sub", icon: "📊", expand: false, varWrite: true,
        presetsFn: () => BuildVarPresets("|1", "counter|1"),
        hint: "Format:  varname | amount          e.g.  counter | 1      Subtracts the amount from the variable.",
        validate: (v) => ValidateVarFields(v, 2, "varname | amount"),
        display: (v, m) => DisplayFields(v, 2, "{1} - {2}"),
        run: (a, v) => DoVarMath(v, -1) })
    A.Define({ id: "Var: Set If", icon: "📊", expand: false, varWrite: true,
        presetsFn: () => BuildVarPresets("|==|0|0", "counter|==|10|0"),
        hint: "Format:  varname | operator | checkvalue | newvalue" . "`n"
            . "Operators:  == (equals)     != (not equals)     > (greater than)     < (less than)     >= (greater or equal)     <= (less or equal)",
        validate: ValidateCondition,
        display: (v, m) => DisplayFields(v, 4, "if {1} {2} {3}  →  {1} = {4}"),
        run: (a, v) => DoVarSetIf(v) })
    A.Define({ id: "Var: Random", icon: "📊", expand: false, varWrite: true,
        presetsFn: () => BuildVarPresets("|1|100", "counter|1|100"),
        hint: "Format:  varname | min | max          e.g.  counter | 1 | 100      Sets varname to a random whole number between min and max (inclusive).",
        validate: (v) => ValidateVarFields(v, 3, "varname | min | max"),
        display: (v, m) => DisplayFields(v, 3, "{1} = rand({2} … {3})"),
        run: (a, v) => DoVarRandom(v) })
    A.Define({ id: "Var: From Clipboard", icon: "📋", expand: false,
        presets: ["clip", "text", "data", "result"],
        hint: "Format:  varname          e.g.  clip      Reads the current clipboard text into the variable at runtime.",
        validate: ValidateVarName,
        display: (v, m) => "clipboard → $" v,
        run: (a, v) => DoVarFromClip(v) })
    A.Define({ id: "Var: Mouse Pos", icon: "🖱️", expand: false,
        presets: ["mx|my", "x|y", "posX|posY"],
        hint: "Format:  varX | varY          e.g.  mx | my      Stores the live mouse X and Y position into two separate variables.",
        validate: ValidateMousePos,
        display: (v, m) => DisplayFields(v, 2, "${1} , ${2}"),
        run: (a, v) => DoVarMousePos(v) })
    A.Define({ id: "Var: Win Title", icon: "🪟", expand: false,
        presets: ["wtitle", "title", "wintitle"],
        hint: "Format:  varname          e.g.  wtitle      Reads the active window's title into the variable at runtime.",
        validate: ValidateVarName,
        display: (v, m) => "win title → $" v,
        run: (a, v) => DoVarWinTitle(v) })

    ; ---------------------------------------------------------------- FLOW
    A.Category("FLOW")
    repeatPresets := ["F5|3", "Enter|3", "Space|3"]
    for k in keys
        repeatPresets.Push(k "|$myvar")
    A.Define({ id: "Repeat Key", icon: "🔁", presets: repeatPresets,
        hint: "Format:  key | count          e.g.  F5 | 3    or    F5 | $counter      Use $varname to read a variable as the count.",
        validate: ValidateRepeatKey,
        display: (v, m) => DisplayFields(v, 2, "{1} × {2}"),
        run: (a, v) => DoRepeatKey(v) })
    A.Define({ id: "Label", icon: "🏷️", expand: false, presets: ["loop", "start", "end"],
        hint: "A named jump target — does nothing by itself.     Jump To / Jump If can use the name instead of a row number, so reordering rows never breaks a jump.",
        display: (v, m) => "▸ " v,
        run: (a, v) => 0 })
    A.Define({ id: "Jump To", icon: "🔁", presets: ["loop", "1", "2", "3"],
        hint: "Enter a row number or a Label name.     e.g.  3   or   loop.     Unconditional — use Jump If to build loops that end.",
        display: DisplayJump,
        run: (a, v) => RequestJump(v) })
    A.Define({ id: "Jump If", icon: "🔀", expand: false,
        presets: ["counter|<|10|loop", "counter|>=|10|end", "counter|==|0|1"],
        hint: "Format:  varname | operator | value | target          e.g.  counter | < | 10 | loop" . "`n"
            . "Jumps to the row number or Label when the comparison is true.   Operators:  ==  !=  >  <  >=  <=",
        validate: ValidateCondition,
        display: (v, m) => DisplayFields(v, 4, "if {1} {2} {3}  →  {4}"),
        run: (a, v) => DoJumpIf(v) })
    A.Define({ id: "Stop Sequence", icon: "🛑", auto: true, run: (a, v) => StopSequence() })

    ; -------------------------------------------------------------- VISION
    A.Category("VISION")
    A.Define({ id: "Find Image", icon: "🔍", browse: "image", presets: ["C:\path\to\image.png"],
        hint: "Enter the full path to a .png image file.  Click 📂 to browse.  If found on screen, its center is clicked.  If not found, the step is skipped.",
        display: DisplayFileName,
        run: (a, v) => DoFindImage(v) })
}

; One of the four click actions
ClickDef(id, clickOpt, presets) {
    return { id: id, icon: "🖱️", capture: "pos", presets: presets,
        validate: (v) => (v = "Current Position" || ParseCoords(v)) ? ""
            : "Enter coordinates as  x y  (e.g. 960 540) or 'Current Position'.",
        run: (a, v) => DoClick(v, clickOpt) }
}

; =============================================
;   Display helpers  (list "Value" column)
; =============================================

; Format the first `need` fields with a template: "{1} = {2}"
DisplayFields(value, need, template) {
    p := SplitFields(value, need)
    if (p.Length < need)
        return value
    for i, field in p
        template := StrReplace(template, "{" i "}", field)
    return template
}

DisplayDrag(value, mods) {
    p := SplitFields(value)
    return (p.Length >= 2) ? "(" p[1] ") → (" p[2] ")" : value
}

DisplayWaitColor(value, mods) {
    p := SplitFields(value)
    if (p.Length < 2)
        return value
    text := "at " p[1] "  =  #" p[2]
    if (p.Length >= 4)
        text .= "  [" p[3] "  " p[4] "]"
    if (p.Length >= 5 && p[5] != "")
        text .= "  ≤ " p[5] " ms"
    if (p.Length >= 6 && p[6] != "" && p[6] != "continue")
        text .= "  else " p[6]
    return text
}

DisplayUrl(value, mods) {
    url := RegExReplace(value, "^https?://", "")
    return RegExReplace(url, "/.*$", "")
}

DisplayProgram(value, mods) {
    return FriendlyApps().Has(value) ? value : DisplayFileName(value, mods)
}

; Full path → just the filename
DisplayFileName(value, mods) {
    SplitPath(value, &fname)
    return (fname != "") ? fname : value
}

DisplayNotification(value, mods) {
    p := SplitFields(value)
    if (p.Length >= 3 && p[3] != "")
        return p[1] " — " p[2] "  🔊 " p[3]
    return (p.Length >= 2) ? p[1] " — " p[2] : value
}

DisplayJump(value, mods) {
    return IsInteger(Trim(value)) ? "→ row " Trim(value) : "→ label " Trim(value)
}

; =============================================
;   Validators  ("" = ok, otherwise the message to show)
; =============================================

ValidateCount(value) {
    return HasLeadingInt(value) ? "" : "Enter a whole number (e.g. 3)."
}

ValidateDrag(value) {
    p := SplitFields(value)
    return (p.Length = 2 && ParseCoords(p[1]) && ParseCoords(p[2])) ? ""
        : "Enter the drag as  x1 y1 | x2 y2  (e.g. 100 200 | 400 500)."
}

ValidateWaitColor(value) {
    p := SplitFields(value)
    if (p.Length < 2 || !ParseCoords(p[1]) || !RegExMatch(p[2], "^[0-9A-Fa-f]{6}$"))
        return "Enter at least  x y | RRGGBB  (e.g. 500 300 | FF0000)."
    if (p.Length >= 3 && p[3] != "" && !ParseCoords(p[3]))
        return "The region must be  w h  (e.g. 5 5)."
    if (p.Length >= 4 && p[4] != "" && p[4] != "ANY" && p[4] != "AVG")
        return "The mode must be ANY or AVG."
    if (p.Length >= 5 && p[5] != "" && !IsInteger(p[5]))
        return "The timeout must be a whole number of milliseconds."
    if (p.Length >= 6 && p[6] != "" && !RegExMatch(p[6], "i)^(continue|stop|jump\s+\S.*)$"))
        return "On timeout must be  continue,  stop  or  jump <row/label>."
    return ""
}

; name | f2 | ... with a non-empty variable name and at least `need` fields
ValidateVarFields(value, need, format) {
    p := SplitFields(value, need)
    if (p.Length < need || VarName(p[1]) = "" || (need >= 2 && p[2] = ""))
        return "Use the format:  " format
    return ValidateVarName(p[1])
}

; A name that $name can read back (e.g. "my-var" could be set but never read)
ValidateVarName(name) {
    return IsVarName(name) ? ""
        : "Invalid variable name '" VarName(name) "'.  Use only letters (A-Z), digits and _."
}

; varX | varY — both fields are variable names
ValidateMousePos(value) {
    if (problem := ValidateVarFields(value, 2, "varX | varY"))
        return problem
    return ValidateVarName(SplitFields(value, 2)[2])
}

; varname | operator | value | (newvalue or target)
ValidateCondition(value) {
    p := SplitFields(value, 4)
    if (p.Length < 4 || VarName(p[1]) = "" || p[4] = "")
        return "Use the format:  varname | operator | value | result"
    if (problem := ValidateVarName(p[1]))
        return problem
    return IsCompareOp(p[2]) ? "" : "Unknown operator '" p[2] "'.  Use  ==  !=  >  <  >=  <="
}

ValidateRepeatKey(value) {
    p := SplitFields(value, 2)
    return (p.Length = 2 && p[1] != "" && IsInteger(p[2]) && Integer(p[2]) >= 0) ? ""
        : "Use the format:  key | count  (e.g. F5 | 3)."
}

; =============================================
;   Preset providers
; =============================================

; Friendly display names → exe names for Open Program
FriendlyApps() {
    static apps := Map(
        "Notepad",        "notepad.exe",
        "Calculator",     "calc.exe",
        "Paint",          "mspaint.exe",
        "File Explorer",  "explorer.exe",
        "Chrome",         "chrome.exe",
        "Edge",           "msedge.exe",
        "Firefox",        "firefox.exe",
        "Task Manager",   "taskmgr.exe",
        "VS Code",        "Code.exe",
        "Word",           "WINWORD.EXE",
        "Excel",          "EXCEL.EXE",
        "PowerPoint",     "POWERPNT.EXE",
        "Outlook",        "OUTLOOK.EXE",
        "Discord",        "Discord.exe",
        "Steam",          "steam.exe",
        "Spotify",        "Spotify.exe",
        "VLC",            "vlc.exe"
    )
    return apps
}

; All running processes as [{name, path}], AutoHotkey itself excluded.
; The WMI query is slow, so the result is cached for a few seconds.
GetProcessList() {
    static cache := [], stamp := 0
    if (stamp && A_TickCount - stamp < 10000)
        return cache
    list := []
    try {
        for proc in ComObjGet("winmgmts:").ExecQuery("SELECT Name, ExecutablePath FROM Win32_Process") {
            name := proc.Name
            if (name = "" || InStr(name, "AutoHotkey"))
                continue
            path := proc.ExecutablePath            ; null for protected system processes
            list.Push({ name: name, path: (Type(path) = "String") ? path : "" })
        }
    }
    cache := list, stamp := A_TickCount
    return list
}

; Friendly apps, then the full path of every running program
ProgramPresets() {
    items := []
    for name, _ in FriendlyApps()
        items.Push(name)
    items.Push("── Running ──")
    seen := Map()
    for proc in GetProcessList() {
        if (proc.path != "" && !seen.Has(proc.path)) {
            seen[proc.path] := true
            items.Push(proc.path)
        }
    }
    return items
}

; Every running process — full path if available, otherwise just the name
KillPresets() {
    items := [], seen := Map()
    for proc in GetProcessList() {
        entry := (proc.path != "") ? proc.path : proc.name
        if (!seen.Has(entry)) {
            seen[entry] := true
            items.Push(entry)
        }
    }
    return items
}

; "Current Window" + the process name of every open window
WindowPresets() {
    items := ["Current Window"], seen := Map()
    for hwnd in WinGetList() {
        try {
            proc := WinGetProcessName(hwnd)
            if (proc != "" && !seen.Has(proc) && !InStr(proc, "AutoHotkey")) {
                seen[proc] := true
                items.Push(proc)
            }
        }
    }
    return items
}

; Dropdown entries for a Var action: one per variable already used in the
; list (name + suffix), or one example entry when no variables exist yet.
BuildVarPresets(suffix, fallback) {
    seen := Map(), entries := []
    for a in Doc.actions {
        def := Actions.Get(a.type)
        if (!def || !def.varWrite)
            continue
        fields := SplitFields(a.value, 2)
        name   := fields.Length ? VarName(fields[1]) : ""
        if (name != "" && !seen.Has(name)) {
            seen[name] := true
            entries.Push(name suffix)
        }
    }
    if (entries.Length = 0)
        entries.Push(fallback)
    return entries
}
