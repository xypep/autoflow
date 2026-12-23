; =============================================
;   Helpers.ahk — pure helpers (no GUI access)
; =============================================
; Everything in here is covered by tests\RunTests.ahk.

; --- Actions ------------------------------------------------------------

; The one shape every action in a list has. `type` is the action id.
NewAction(type, value, mods := "", delay := 0) {
    return { type: type, value: value, mods: mods, delay: delay }
}

; Deep copy of an action list (undo snapshots, run snapshot)
CloneActions(list?) {
    copy := []
    for a in (list ?? Doc.actions)
        copy.Push(NewAction(a.type, a.value, a.mods, a.delay))
    return copy
}

; --- Safe conversion ----------------------------------------------------

; Integer with fallback — never throws on empty or non-numeric input
SafeInt(val, default := 0) {
    val := Trim(val "")
    return IsInteger(val) ? Integer(val) : default
}

; Number (int or float) with fallback
SafeNum(val, default := 0) {
    val := Trim(val "")
    return IsNumber(val) ? Number(val) : default
}

; True when the value starts with a whole number ("250", "250 ms")
HasLeadingInt(val) => RegExMatch(val, "^\s*\d+(\s|$)") > 0

; Run-time count/duration: "3 ticks" → 3, "250ms" → 250, "2.0" (a computed
; variable) → 2.  Returns "" for anything else, including negative numbers.
ParseCount(val) {
    val := Trim(val "")
    if (IsNumber(val))
        return (Number(val) >= 0) ? Round(Number(val)) : ""
    return RegExMatch(val, "i)^(\d+)(ms|\s.*)$", &m) ? Integer(m[1]) : ""
}

; --- Field parsing ------------------------------------------------------

; "a | b | c" → ["a", "b", "c"] (trimmed). maxParts keeps "|" inside the last field.
SplitFields(value, maxParts := -1) {
    parts := StrSplit(value, "|", , maxParts)
    for i, p in parts
        parts[i] := Trim(p)
    return parts
}

; "x y" (or "x, y") → [x, y] integers, or "" if not parseable
ParseCoords(s) {
    if (RegExMatch(s, "^\s*(-?\d+)\s*[\s,;]\s*(-?\d+)\s*$", &m))
        return [Integer(m[1]), Integer(m[2])]
    return ""
}

; --- Keys ---------------------------------------------------------------

; Ctrl/Alt/Shift/Win flags → AHK modifier prefix ("^!+#")
ModsFromFlags(ctrl, alt, shift, win) {
    return (ctrl ? "^" : "") . (alt ? "!" : "") . (shift ? "+" : "") . (win ? "#" : "")
}

; "^+" → "Ctrl+Shift+"
ModsLabel(mods) {
    return (InStr(mods, "^") ? "Ctrl+" : "") . (InStr(mods, "!") ? "Alt+" : "")
         . (InStr(mods, "+") ? "Shift+" : "") . (InStr(mods, "#") ? "Win+" : "")
}

; Friendly key name → Send syntax, with modifier prefix.
;   "Arrow Up" → {Up}      "PgDn" → {PgDn}      "a" → a      "+" → {+}
; Anything that is not a key name is passed through unchanged, so raw Send
; syntax such as "{Up 3}" keeps working.
KeyToSend(name, mods := "") {
    static friendly := Map(
        "Page Up", "PgUp", "Page Down", "PgDn",
        "Arrow Up", "Up", "Arrow Down", "Down", "Arrow Left", "Left", "Arrow Right", "Right",
        "Print Screen", "PrintScreen", "Caps Lock", "CapsLock", "Num Lock", "NumLock",
        "Esc", "Escape", "Del", "Delete", "Ins", "Insert"
    )
    name := Trim(name)
    if (friendly.Has(name))
        return mods "{" friendly[name] "}"
    if (StrLen(name) = 1)
        return mods (InStr("!+^#{}", name) ? "{" name "}" : name)
    ; A real key name such as Up, F5, NumpadEnter. "Sleep" is left out on
    ; purpose: {Sleep} would suspend the PC, so that word is sent as text.
    if (name != "Sleep" && GetKeyName(name) != "")
        return mods "{" name "}"
    return mods name
}

; "Ctrl+Shift+Z  (Redo)" → "^+z".  Text that is not in that form is returned
; unchanged, so raw Send syntax ("^c") still works.
ComboToSend(value) {
    static modSym := Map("ctrl", "^", "control", "^", "alt", "!", "shift", "+", "win", "#")
    combo := Trim(RegExReplace(value, "\s*\(.*\)\s*$", ""))   ; drop "(Copy)" description
    if (!InStr(combo, "+") || combo = "+")
        return value
    keyIsPlus := (SubStr(combo, -1) = "+")                    ; "Ctrl++"
    parts := StrSplit(RTrim(combo, "+"), "+")
    key   := keyIsPlus ? "+" : parts.Pop()
    mods  := ""
    for p in parts {
        sym := modSym.Get(StrLower(Trim(p)), "")
        if (sym = "")
            return value                                      ; not a modifier → raw text
        mods .= sym
    }
    return (mods = "") ? value : KeyToSend(StrLen(key) = 1 ? StrLower(key) : key, mods)
}

; --- Variables ----------------------------------------------------------

; Replace every "$varname" inside a text with its stored value.
; Unknown names are left untouched so literal text like "$5" survives.
ExpandVars(text, vars?) {
    vars := vars ?? RunState.vars
    if (!InStr(text, "$"))
        return text
    out := "", pos := 1
    while (found := RegExMatch(text, "\$(\w+)", &m, pos)) {
        out .= SubStr(text, pos, found - pos)
        out .= vars.Has(m[1]) ? vars[m[1]] : m[0]
        pos := found + m.Len[0]
    }
    return out . SubStr(text, pos)
}

; Variable name field: tolerate a leading "$"
VarName(s) => LTrim(Trim(s), "$")

; Only names ExpandVars can read back: letters A-Z, digits and _
IsVarName(s) => RegExMatch(VarName(s), "^\w+$") > 0

; Compare two values with one of  == != > < >= <=
; Numeric when both sides are numbers, otherwise case-insensitive text.
; An empty value next to a number counts as 0 (e.g. a counter that is still empty).
CompareValues(a, op, b) {
    if (a = "" && IsNumber(b))
        a := 0
    else if (b = "" && IsNumber(a))
        b := 0
    if (IsNumber(a) && IsNumber(b))
        c := (Number(a) > Number(b)) - (Number(a) < Number(b))
    else
        c := StrCompare(a "", b "")
    switch Trim(op) {
        case "==", "=": return c = 0
        case "!=", "<>": return c != 0
        case ">":  return c > 0
        case "<":  return c < 0
        case ">=": return c >= 0
        case "<=": return c <= 0
    }
    return false
}

IsCompareOp(op) => RegExMatch(Trim(op), "^(==|=|!=|<>|>|<|>=|<=)$") > 0

; --- Profile text encoding ----------------------------------------------

; Strip leading emoji/non-ASCII chars: "⌨️ Press Key" → "Press Key"
StripEmoji(s) {
    return Trim(RegExReplace(s, "^[^\x00-\x7F]+\s*", ""))
}

; Escape a field so "|" and newlines survive a round-trip.
; \  → \\ ,  |  → \p ,  `n → \n ,  `r → (dropped)
EscapeField(s) {
    s := StrReplace(s, "\", "\\")
    s := StrReplace(s, "|", "\p")
    s := StrReplace(s, "`r", "")
    s := StrReplace(s, "`n", "\n")
    return s
}

UnescapeField(s) {
    ; "\\" is parked in a marker first so "\\p" is not read as an escaped pipe
    s := StrReplace(s, "\\", "`r`r")
    s := StrReplace(s, "\p", "|")
    s := StrReplace(s, "\n", "`n")
    s := StrReplace(s, "`r`r", "\")
    return s
}

; --- Misc ---------------------------------------------------------------

; Base64 of the UTF-16LE bytes of a string — the format PowerShell expects
; for -EncodedCommand. Avoids every command-line quoting problem.
Base64Utf16(str) {
    bytes := StrLen(str) * 2
    if (bytes = 0)
        return ""
    flags := 0x40000001   ; CRYPT_STRING_BASE64 | CRYPT_STRING_NOCRLF
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", StrPtr(str), "UInt", bytes,
        "UInt", flags, "Ptr", 0, "UInt*", &chars := 0)
    buf := Buffer(chars * 2, 0)
    DllCall("crypt32\CryptBinaryToStringW", "Ptr", StrPtr(str), "UInt", bytes,
        "UInt", flags, "Ptr", buf, "UInt*", &chars)
    return StrGet(buf, "UTF-16")
}

; Command line that runs a PowerShell command or .ps1 script hidden
PowerShellCommandLine(value) {
    value := Trim(value)
    base  := "powershell.exe -ExecutionPolicy Bypass -WindowStyle Hidden "
    if (StrLower(SubStr(value, -4)) = ".ps1")
        return base '-File "' Trim(value, '"') '"'
    return base "-EncodedCommand " Base64Utf16(value)
}

; "2x" → 2.  Invalid or non-positive input → 1.
ParseSpeed(text) {
    n := SafeNum(RegExReplace(Trim(text), "i)x$", ""), 1)
    return (n > 0) ? n : 1
}

Clamp(n, lo, hi) => Max(lo, Min(hi, n))
