; =============================================
;   Picker.ahk — position capture + color picker
; =============================================
; While a pick is in progress its keys are real (temporary) hotkeys. That
; swallows the click, so picking a button's position does not also press the
; button, and it makes the mouse wheel usable (the wheel has no "held" state
; that could be polled).

; Turn a set of temporary hotkeys on or off.  bindings: Map(key → callback)
SetPickerHotkeys(bindings, enable) {
    ; Called from the Shift+Space hotkey this would otherwise inherit that
    ; hotkey's #HotIf context and only work while Key Flow is the active window.
    HotIf()
    for key, callback in bindings {
        if (enable)
            Hotkey(key, callback, "On")
        else
            try Hotkey(key, "Off")
    }
}

; ── Position capture ────────────────────────────────────────────

CaptureHotkeys() => Map("*LButton", OnCaptureClick, "*Escape", CancelCapture)

StartCapture(*) {
    if (Picker.capturing || Picker.picking || Rec.on)    ; the recorder owns the mouse hotkeys
        return
    Picker.capturing := true
    KeyWait("LButton")      ; the click on the Capture button itself must be over first
    ToolTip("🎯 Click anywhere to capture position...`n(Press Escape to cancel)")
    SetPickerHotkeys(CaptureHotkeys(), true)
}

CancelCapture(*) {
    Picker.capturing := false
    SetPickerHotkeys(CaptureHotkeys(), false)
    ToolTip()
}

OnCaptureClick(*) {
    MouseGetPos(&mx, &my)   ; grab the position immediately, before the mouse moves
    KeyWait("LButton")
    CancelCapture()

    coords := mx " " my
    try A_Clipboard := coords           ; the clipboard may be locked by another app
    def := CurrentDef()
    if (def && def.capture = "pos") {
        UI.Value.Text := coords
    } else if (def && def.capture = "drag") {
        ; "start | " waiting for its end → fill the end, otherwise begin a new drag
        p := SplitFields(UI.Value.Text)
        if (p.Length = 2 && ParseCoords(p[1]) && !ParseCoords(p[2]))
            UI.Value.Text := p[1] " | " coords
        else
            UI.Value.Text := coords " | "
    }

    ToolTip("✅ Captured: " coords "  —  Copied to clipboard!", , , 2)
    SetTimer(ClearCaptureTip, -2000)
}

ClearCaptureTip() {
    ToolTip(, , , 2)
}

; ── Color picker (magnifier + region) ───────────────────────────

ColorPickHotkeys() => Map(
    "*LButton", OnColorClick, "*Escape", CancelColorPick,
    "Tab", ToggleColorMode, "m", ToggleColorMode,
    "+WheelUp", ResizePickRegion, "+WheelDown", ResizePickRegion,
    "+!WheelUp", ResizePickRegion, "+!WheelDown", ResizePickRegion
)

ToggleColorMode(*) {
    Picker.mode := (Picker.mode = "ANY") ? "AVG" : "ANY"
    UI.BtnColorMode.Text := Picker.mode
}

; Shift+Scroll: ±2 px, Shift+Alt+Scroll: ±10 px
ResizePickRegion(hotkeyName) {
    delta := (InStr(hotkeyName, "!") ? 10 : 2) * (InStr(hotkeyName, "Up") ? 1 : -1)
    Picker.regionW := Max(1, Picker.regionW + delta)
    Picker.regionH := Max(1, Picker.regionH + delta)
}

StartColorPick(*) {
    if (Picker.capturing || Picker.picking || Rec.on)
        return

    ; Continue with the region size already in the value field, if any
    p := SplitFields(UI.Value.Text)
    if (p.Length >= 3 && (wh := ParseCoords(p[3]))) {
        Picker.regionW := Max(1, wh[1])
        Picker.regionH := Max(1, wh[2])
    }

    Picker.picking := true
    UI.Main.Hide()

    ; Magnifier window
    size := Picker.CANVAS_SIZE
    z := Gui("+ToolWindow -Caption +AlwaysOnTop -DPIScale +E0x08000000")
    z.BackColor := "1A1A2E"
    z.MarginX := 0
    z.MarginY := 0
    Picker.canvas    := z.Add("Picture", "x0 y0 w" size " h" size " +0x4E")
    Picker.infoLabel := z.Add("Text", "x2 y" (size + 2) " w" (size - 4) " h26 cDDDDDD BackgroundTrans")
    Picker.infoLabel.SetFont("s7", "Consolas")
    z.Show("w" size " h" (size + 30) " NoActivate")
    Picker.zoomGui := z

    ; One memory DC + bitmap for the whole session (not one per frame)
    hDC := DllCall("GetDC", "Ptr", Picker.canvas.Hwnd, "Ptr")
    Picker.memDC  := DllCall("CreateCompatibleDC", "Ptr", hDC, "Ptr")
    Picker.memBmp := DllCall("CreateCompatibleBitmap", "Ptr", hDC, "Int", size, "Int", size, "Ptr")
    Picker.oldBmp := DllCall("SelectObject", "Ptr", Picker.memDC, "Ptr", Picker.memBmp, "Ptr")
    DllCall("ReleaseDC", "Ptr", Picker.canvas.Hwnd, "Ptr", hDC)

    SetPickerHotkeys(ColorPickHotkeys(), true)
    SetTimer(ColorPickLoop, 30)
}

CancelColorPick(*) {
    ColorPickCleanup()
    UI.Main.Show()
}

OnColorClick(*) {
    MouseGetPos(&mx, &my)
    KeyWait("LButton")
    hexColor := Format("{:06X}", PixelGetColor(mx, my) & 0xFFFFFF)

    ; position | color | region | mode — plus any timeout fields already there
    old   := SplitFields(UI.Value.Text)
    value := mx " " my " | " hexColor " | " Picker.regionW " " Picker.regionH " | " Picker.mode
    loop Max(0, old.Length - 4)
        value .= " | " old[A_Index + 4]

    ColorPickCleanup()
    UI.Main.Show()
    UI.Value.Text := value
}

; Timer: redraw the magnifier next to the cursor
ColorPickLoop() {
    ; Critical: a click or Escape must not interrupt a frame half-way and
    ; destroy the magnifier underneath it - they wait until the frame is done.
    Critical
    if (!Picker.picking || !IsObject(Picker.zoomGui))
        return
    MouseGetPos(&mx, &my)
    size := Picker.CANVAS_SIZE, zoom := Picker.ZOOM_FACTOR
    capSize := size // zoom              ; screen pixels shown in the magnifier
    memDC   := Picker.memDC

    ; Screen → memory DC, magnified
    hScreen := DllCall("GetDC", "Ptr", 0, "Ptr")
    DllCall("StretchBlt",
        "Ptr", memDC,   "Int", 0, "Int", 0, "Int", size, "Int", size,
        "Ptr", hScreen, "Int", mx - capSize // 2, "Int", my - capSize // 2, "Int", capSize, "Int", capSize,
        "UInt", 0x00CC0020)              ; SRCCOPY
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hScreen)

    ; Crosshair
    center := size // 2
    hPen   := DllCall("CreatePen", "Int", 0, "Int", 1, "UInt", 0xFF4444, "Ptr")
    hOld   := DllCall("SelectObject", "Ptr", memDC, "Ptr", hPen, "Ptr")
    DllCall("MoveToEx", "Ptr", memDC, "Int", center, "Int", 0, "Ptr", 0)
    DllCall("LineTo",   "Ptr", memDC, "Int", center, "Int", size)
    DllCall("MoveToEx", "Ptr", memDC, "Int", 0,      "Int", center, "Ptr", 0)
    DllCall("LineTo",   "Ptr", memDC, "Int", size,   "Int", center)
    DllCall("SelectObject", "Ptr", memDC, "Ptr", hOld)
    DllCall("DeleteObject", "Ptr", hPen)

    ; Region rectangle
    if (Picker.regionW > 1 || Picker.regionH > 1) {
        halfW := (Picker.regionW * zoom) // 2
        halfH := (Picker.regionH * zoom) // 2
        hPen   := DllCall("CreatePen", "Int", 0, "Int", 1, "UInt", 0x4488FF, "Ptr")
        hOld   := DllCall("SelectObject", "Ptr", memDC, "Ptr", hPen, "Ptr")
        hBrush := DllCall("SelectObject", "Ptr", memDC, "Ptr", DllCall("GetStockObject", "Int", 5, "Ptr"), "Ptr")   ; NULL_BRUSH
        DllCall("Rectangle", "Ptr", memDC, "Int", center - halfW, "Int", center - halfH,
            "Int", center + halfW, "Int", center + halfH)
        DllCall("SelectObject", "Ptr", memDC, "Ptr", hOld)
        DllCall("SelectObject", "Ptr", memDC, "Ptr", hBrush)
        DllCall("DeleteObject", "Ptr", hPen)
    }

    ; Memory DC → canvas
    hDC := DllCall("GetDC", "Ptr", Picker.canvas.Hwnd, "Ptr")
    DllCall("BitBlt", "Ptr", hDC, "Int", 0, "Int", 0, "Int", size, "Int", size,
        "Ptr", memDC, "Int", 0, "Int", 0, "UInt", 0x00CC0020)
    DllCall("ReleaseDC", "Ptr", Picker.canvas.Hwnd, "Ptr", hDC)

    hexNow := Format("{:06X}", PixelGetColor(mx, my) & 0xFFFFFF)
    Picker.infoLabel.Text := mx " " my "  #" hexNow "  " Picker.regionW "x" Picker.regionH "  " Picker.mode

    ; Keep the magnifier next to the cursor, inside the virtual screen
    right  := SysGet(76) + SysGet(78)    ; virtual screen origin + size
    bottom := SysGet(77) + SysGet(79)
    winX := (mx + 20 + size > right)       ? mx - size - 20      : mx + 20
    winY := (my + 20 + size + 30 > bottom) ? my - size - 30 - 20 : my + 20
    Picker.zoomGui.Move(winX, winY)
}

ColorPickCleanup() {
    Picker.picking := false
    SetTimer(ColorPickLoop, 0)
    SetPickerHotkeys(ColorPickHotkeys(), false)
    if (Picker.memDC) {
        DllCall("SelectObject", "Ptr", Picker.memDC, "Ptr", Picker.oldBmp)
        DllCall("DeleteObject", "Ptr", Picker.memBmp)
        DllCall("DeleteDC", "Ptr", Picker.memDC)
        Picker.memDC := 0, Picker.memBmp := 0, Picker.oldBmp := 0
    }
    if (IsObject(Picker.zoomGui))
        Picker.zoomGui.Destroy()
    Picker.zoomGui := ""
}
