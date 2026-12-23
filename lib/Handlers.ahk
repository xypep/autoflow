; =============================================
;   Handlers.ahk — what each action does at run time
; =============================================
; Handlers are wired up in Actions.ahk. Each receives the action's value with
; $variables already expanded (unless the definition says expand: false).
; A handler that cannot do its job skips the step and says so with RunWarn()
; instead of guessing — a typo must never turn into a click somewhere else.

; Count or duration of a step. Returns "" and reports it when the value is not
; usable, e.g. because a $variable was never set.
CountOrWarn(value, action) {
    n := ParseCount(value)
    if (n = "")
        RunWarn(action " skipped — not a valid number: " value)
    return n
}

; --- Mouse --------------------------------------------------------------

; Click at "Current Position"/blank or "x y". clickOpt: "", "Right", "2", "Middle"
DoClick(value, clickOpt := "") {
    value := Trim(value)
    if (value = "" || value = "Current Position") {
        Click(clickOpt)
        return
    }
    c := ParseCoords(value)
    if (!c) {
        RunWarn("Click skipped — invalid coordinates: " value)
        return
    }
    Click(c[1] " " c[2] " " clickOpt)
}

DoMoveMouse(value) {
    c := ParseCoords(value)
    if (c)
        MouseMove(c[1], c[2])
    else
        RunWarn("Move skipped — invalid coordinates: " value)
}

DoDrag(value) {
    p  := SplitFields(value)
    p1 := (p.Length >= 2) ? ParseCoords(p[1]) : ""
    p2 := (p.Length >= 2) ? ParseCoords(p[2]) : ""
    if (p1 && p2)
        MouseClickDrag("Left", p1[1], p1[2], p2[1], p2[2])
    else
        RunWarn("Drag skipped — invalid coordinates: " value)
}

; direction: "Up" or "Down"
DoScroll(direction, value) {
    if ((n := CountOrWarn(value, "Scroll " direction)) != "")
        Send("{Wheel" direction " " n "}")
}

; Press or release a mouse button and remember it, so a stopped sequence
; never leaves a button stuck down (see ReleaseHeldButtons).
HoldButton(button, down) {
    Send("{" (button = "Left" ? "LButton" : "RButton") (down ? " Down}" : " Up}"))
    if (button = "Left")
        RunState.heldLeft := down
    else
        RunState.heldRight := down
}

ReleaseHeldButtons() {
    if (RunState.heldLeft)
        Send("{LButton Up}")
    if (RunState.heldRight)
        Send("{RButton Up}")
    RunState.heldLeft := false, RunState.heldRight := false
}

; --- Vision -------------------------------------------------------------

; Format: x y | RRGGBB | w h | MODE | timeout ms | on timeout
; Only the first two fields are required.
DoWaitForColor(value) {
    ; Checked again here: $variables are only known at run time
    if (problem := ValidateWaitColor(value)) {
        RunWarn("Wait for Color skipped — " problem)
        return
    }
    p         := SplitFields(value)
    coords    := ParseCoords(p[1])
    region    := (p.Length >= 3) ? ParseCoords(p[3]) : ""
    rW        := region ? Max(1, region[1]) : 1
    rH        := region ? Max(1, region[2]) : 1
    mode      := (p.Length >= 4 && p[4] = "AVG") ? "AVG" : "ANY"
    timeout   := (p.Length >= 5) ? Max(0, SafeInt(p[5], 10000)) : 10000
    onTimeout := (p.Length >= 6) ? p[6] : ""
    target    := Integer("0x" p[2])
    x1 := coords[1] - rW // 2, y1 := coords[2] - rH // 2

    deadline     := A_TickCount + timeout
    pausedBefore := RunState.pausedMs
    loop {
        if (ColorMatches(x1, y1, rW, rH, mode, target))
            return
        if (A_TickCount >= deadline + RunState.pausedMs - pausedBefore)   ; paused time does not count
            break
        if (!RunSleep(50))
            return                      ; stopped while waiting
    }

    if (onTimeout = "stop") {
        RunWarn("Wait for Color timed out — sequence stopped.")
        StopSequence()
    } else if (RegExMatch(onTimeout, "i)^jump\s+(.+)$", &m)) {
        RequestJump(m[1])
    }
}

; ANY: one PixelSearch over the region.  AVG: average of one screen grab.
ColorMatches(x1, y1, w, h, mode, target) {
    try {
        if (mode = "AVG")
            return RegionAvgColor(x1, y1, w, h) = target
        return PixelSearch(&fx, &fy, x1, y1, x1 + w - 1, y1 + h - 1, target, 0)
    }
    return false
}

; Average color (0xRRGGBB) of a screen rectangle, read with a single BitBlt
RegionAvgColor(x, y, w, h) {
    hScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    hMem    := DllCall("CreateCompatibleDC", "Ptr", hScreen, "Ptr")
    bi := Buffer(40, 0)                 ; BITMAPINFOHEADER: 32-bit, top-down
    NumPut("UInt", 40, "Int", w, "Int", -h, "UShort", 1, "UShort", 32, bi)
    hBmp := DllCall("CreateDIBSection", "Ptr", hMem, "Ptr", bi, "UInt", 0,
        "Ptr*", &pBits := 0, "Ptr", 0, "UInt", 0, "Ptr")
    hOld := 0
    try {
        if (!hBmp || !pBits)
            throw OSError("CreateDIBSection failed")
        hOld := DllCall("SelectObject", "Ptr", hMem, "Ptr", hBmp, "Ptr")
        DllCall("BitBlt", "Ptr", hMem, "Int", 0, "Int", 0, "Int", w, "Int", h,
            "Ptr", hScreen, "Int", x, "Int", y, "UInt", 0x00CC0020)   ; SRCCOPY

        r := 0, g := 0, b := 0, n := w * h
        loop n {
            px := NumGet(pBits, (A_Index - 1) * 4, "UInt")   ; 0xAARRGGBB
            r += (px >> 16) & 0xFF
            g += (px >> 8)  & 0xFF
            b +=  px        & 0xFF
        }
        return (Round(r / n) << 16) | (Round(g / n) << 8) | Round(b / n)
    } finally {
        ; Always release the GDI objects, also when the grab fails
        if (hOld)
            DllCall("SelectObject", "Ptr", hMem, "Ptr", hOld)
        if (hBmp)
            DllCall("DeleteObject", "Ptr", hBmp)
        DllCall("DeleteDC", "Ptr", hMem)
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", hScreen)
    }
}

; Search every monitor and click the CENTER of the match
DoFindImage(imgPath) {
    imgPath := Trim(imgPath)
    if (!FileExist(imgPath)) {
        RunWarn("Find Image skipped — file not found: " imgPath)
        return
    }
    vx := SysGet(76), vy := SysGet(77)             ; virtual screen origin
    vw := SysGet(78), vh := SysGet(79)             ; and size (all monitors)
    try {
        found := ImageSearch(&fx, &fy, vx, vy, vx + vw - 1, vy + vh - 1, imgPath)
    } catch as e {                                 ; unreadable image or failed screen grab
        RunWarn("Find Image skipped — " e.Message ": " imgPath)
        return
    }
    if (found) {
        ImageSize(imgPath, &iw, &ih)               ; ImageSearch returns the top-left corner
        Click((fx + iw // 2) " " (fy + ih // 2))
    }
}

; Pixel size of an image file (0 x 0 if it cannot be loaded)
ImageSize(path, &w, &h) {
    w := 0, h := 0
    hBmp := 0
    try hBmp := LoadPicture(path)
    if (!hBmp)
        return false
    bm := Buffer(A_PtrSize = 8 ? 32 : 24, 0)       ; BITMAP struct
    DllCall("GetObject", "Ptr", hBmp, "Int", bm.Size, "Ptr", bm)
    w := NumGet(bm, 4, "Int"), h := NumGet(bm, 8, "Int")
    DllCall("DeleteObject", "Ptr", hBmp)
    return w > 0 && h > 0
}

; --- System -------------------------------------------------------------

DoWait(value) {
    if ((ms := CountOrWarn(value, "Wait (ms)")) != "")
        RunSleep(ms)
}

; direction: "Up" or "Down"
DoVolume(direction, value) {
    if ((n := CountOrWarn(value, "Volume " direction)) = "")
        return
    loop n
        Send("{Volume_" direction "}")
}

; Format: title | message | sound    (sound optional → "notify")
DoNotification(value) {
    p := SplitFields(value)
    if (p.Length >= 2)
        ShowToast(p[1], p[2], 3000, (p.Length >= 3 && p[3] != "") ? p[3] : "notify")
    else
        ShowToast("Key Flow", Trim(value), 3000, "notify")
}

; Run a command; a failure becomes a toast instead of a crashed sequence
SafeRun(target, options := "") {
    try {
        Run(target, , options)
        return true
    } catch {
        RunWarn("Could not run: " target)
        return false
    }
}

DoOpenUrl(value) {
    url := Trim(value)
    if (url = "")
        return
    if (SubStr(url, 1, 4) != "http")
        url := "https://" url
    SafeRun(url)
}

DoOpenProgram(value) {
    value := Trim(value)
    if (value = "" || value = "── Running ──")
        return
    apps := FriendlyApps()
    SafeRun(apps.Has(value) ? apps[value] : value)
}

DoRunPowerShell(value) {
    if (Trim(value) != "")
        SafeRun(PowerShellCommandLine(value), "Hide")
}

; Close every instance of a process (name or full path)
DoKillProcess(value) {
    value := Trim(value)
    if (value = "")
        return
    SplitPath(value, &exeName)
    target := (exeName != "") ? exeName : value
    loop 20 {                                       ; hard cap — never spin forever
        pid := ProcessExist(target)
        if (!pid || !ProcessClose(pid))
            break
        ProcessWaitClose(pid, 1)
        if (!RunState.active)                       ; F8 pressed while closing instances
            break
    }
}

; Window target: "Current Window"/blank → "A", else by exe name
WinTarget(value) {
    value := Trim(value)
    return (value = "Current Window" || value = "") ? "A" : "ahk_exe " value
}

; Run a window action, ignoring "target not found" errors
SafeWin(fn, value) {
    try fn(WinTarget(value))
}

; --- Variables ----------------------------------------------------------
; These receive the RAW value: the first field is a variable NAME and must not
; be expanded. The remaining fields may contain $variables.

; Numeric read — missing or non-numeric values count as 0
VarNum(name) {
    v := RunState.vars.Get(name, 0)
    return IsNumber(v) ? Number(v) : 0
}

DoVarSet(raw) {
    p := SplitFields(raw, 2)
    if (p.Length = 2 && VarName(p[1]) != "")
        RunState.vars[VarName(p[1])] := ExpandVars(p[2])
}

; sign = +1 for Add, -1 for Sub
DoVarMath(raw, sign) {
    p := SplitFields(raw, 2)
    if (p.Length < 2 || VarName(p[1]) = "")
        return
    name := VarName(p[1])
    RunState.vars[name] := VarNum(name) + sign * SafeNum(ExpandVars(p[2]), 0)
}

; name | op | check | newvalue
DoVarSetIf(raw) {
    p := SplitFields(raw, 4)
    if (p.Length < 4)
        return
    name := VarName(p[1])
    if (CompareValues(RunState.vars.Get(name, 0), p[2], ExpandVars(p[3])))
        RunState.vars[name] := ExpandVars(p[4])
}

; name | min | max
DoVarRandom(raw) {
    p := SplitFields(raw, 3)
    if (p.Length < 3)
        return
    lo := SafeInt(ExpandVars(p[2]), 0)
    hi := SafeInt(ExpandVars(p[3]), 0)
    RunState.vars[VarName(p[1])] := Random(Min(lo, hi), Max(lo, hi))   ; tolerates swapped bounds
}

DoVarFromClip(raw) {
    name := VarName(raw)
    if (name = "")
        return
    try {
        RunState.vars[name] := A_Clipboard          ; can throw while another app holds the clipboard
    } catch {
        RunWarn("Clipboard is busy — $" name " was not updated.")
    }
}

DoVarMousePos(raw) {
    p := SplitFields(raw, 2)
    if (p.Length < 2)
        return
    MouseGetPos(&px, &py)
    RunState.vars[VarName(p[1])] := px
    RunState.vars[VarName(p[2])] := py
}

DoVarWinTitle(raw) {
    name := VarName(raw)
    if (name != "")
        try RunState.vars[name] := WinGetTitle("A")
}

; --- Flow ---------------------------------------------------------------

; key | count
DoRepeatKey(value) {
    p := SplitFields(value, 2)
    if ((n := CountOrWarn(p.Length >= 2 ? p[2] : "", "Repeat Key")) = "")
        return
    keys := KeyToSend(p[1])
    loop n {
        if (!RunState.active)
            break
        Send(keys)
    }
}

; Label names → row number (first one wins), for the running snapshot
BuildLabelMap(list) {
    labels := Map()
    for i, a in list {
        name := StrLower(Trim(a.value))
        if (a.type = "Label" && name != "" && !labels.Has(name))
            labels[name] := i
    }
    return labels
}

; Row number or Label name → row (0 if it does not exist)
ResolveJumpTarget(target, labels, rowCount) {
    target := Trim(target)
    if (IsInteger(target)) {
        n := Integer(target)
        return (n >= 1 && n <= rowCount) ? n : 0
    }
    return labels.Get(StrLower(target), 0)
}

; Ask the run loop to continue at a row/label after the current step
RequestJump(target) {
    row := ResolveJumpTarget(target, RunState.labels, RunState.rowCount)
    if (row)
        RunState.jump := row
    else
        RunWarn("Jump skipped — target not found: " target)
}

; varname | op | value | target
DoJumpIf(raw) {
    p := SplitFields(raw, 4)
    if (p.Length < 4)
        return
    if (CompareValues(RunState.vars.Get(VarName(p[1]), 0), p[2], ExpandVars(p[3])))
        RequestJump(ExpandVars(p[4]))
}

StopSequence() {
    RunState.active := false
}
