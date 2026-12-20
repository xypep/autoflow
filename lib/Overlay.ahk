; =============================================
;   Overlay.ahk — OSD, toast notifications, sounds
; =============================================
; --- OSD ----------------------------------------------------------------

CreateOSD() {
    DestroyOSD()
    g := Gui(Overlay.STYLE)
    g.BackColor := "0D0D1A"
    g.MarginX   := 0
    g.MarginY   := 0
    g.SetFont("s8 Bold cAABBFF", "Segoe UI")
    g.Add("Text", "x10 y7 w186", "KEY FLOW  ·  LIVE")
    g.SetFont("s9 cFFFFFF", "Segoe UI")
    Overlay.osdStatus := g.Add("Text", "x10 y24 w186", "Status: Running")
    g.SetFont("s8 c88CCFF", "Segoe UI")
    Overlay.osdAction := g.Add("Text", "x10 y40 w186", "Action: —")
    g.SetFont("s8 c88FF88", "Segoe UI")
    Overlay.osdRepeat := g.Add("Text", "x10 y56 w186", "Rep: — / —")
    WinSetTransparent(210, g)   ; also makes the window layered (needed for click-through)
    g.Show("x" (A_ScreenWidth - 214) " y10 w204 h76 NoActivate")
    Overlay.osd := g
}

UpdateOSD(actionId, repCur, repMax) {
    if (!IsObject(Overlay.osd))
        return
    Overlay.osdAction.Text := "Action: " actionId
    Overlay.osdRepeat.Text := "Rep: " repCur " / " (repMax = 0 ? "∞" : repMax)
}

SetOSDStatus(text) {
    if (IsObject(Overlay.osd))
        Overlay.osdStatus.Text := "Status: " text
}

DestroyOSD() {
    if (IsObject(Overlay.osd))
        Overlay.osd.Destroy()
    Overlay.osd := ""
}

; --- Toast --------------------------------------------------------------

; Self-contained on-screen toast — independent of Windows' notification /
; Focus Assist settings. Auto-closes after `durationMs` without blocking.
; sound: preset name, .wav file, "default", or "none" for a silent toast.
ShowToast(title, msg, durationMs := 3000, sound := "notify") {
    PlayToastSound(sound)

    CloseToast()                 ; tear down a previous toast still on screen
    SetTimer(CloseToast, 0)      ; and cancel its pending auto-close

    if (msg = "")
        msg := " "

    w := 300
    g := Gui(Overlay.STYLE)
    g.BackColor := "0D0D1A"
    g.MarginX   := 14
    g.MarginY   := 12

    g.SetFont("s9 Bold cAABBFF", "Segoe UI")
    g.Add("Text", "x14 y12 w" (w - 28), "🔔  " title)

    g.SetFont("s10 cFFFFFF", "Segoe UI")
    ; Auto-height message label so longer text isn't clipped
    msgCtrl := g.Add("Text", "x14 y34 w" (w - 28), msg)
    msgCtrl.GetPos(, , , &mh)
    h := 34 + mh + 14

    WinSetTransparent(235, g)
    ; Bottom-right corner, above the taskbar
    g.Show("x" (A_ScreenWidth - w - 20) " y" (A_ScreenHeight - h - 60) " w" w " h" h " NoActivate")
    Overlay.toast := g

    SetTimer(CloseToast, -durationMs)   ; negative = run once
}

CloseToast() {
    if (IsObject(Overlay.toast)) {
        try Overlay.toast.Destroy()
        Overlay.toast := ""
    }
}

; Silent toast for a skipped or failed step
RunWarn(msg) {
    ShowToast("Key Flow", msg, 4000, "none")
}

; --- Sounds -------------------------------------------------------------

; Built-in sound presets → file in C:\Windows\Media (single source of truth,
; used by both PlayToastSound and the Edit dialog dropdown).
ToastSoundPresets() {
    static presets := Map(
        "notify", "Windows Notify System Generic.wav",
        "ding",   "Windows Ding.wav",
        "chime",  "Windows Notify.wav",
        "alert",  "Windows Background.wav",
        "error",  "Windows Critical Stop.wav"
    )
    return presets
}

; Play a toast sound. Accepts: a preset name ("notify"...), "default"/""
; (system default), "none" (silent), a bare .wav filename from
; C:\Windows\Media, or a full path.
PlayToastSound(name := "notify") {
    name := Trim(name)
    if (name = "none")
        return
    if (name = "" || name = "default") {
        try SoundPlay("*-1")
        return
    }
    presets := ToastSoundPresets()
    if (presets.Has(name))
        path := A_WinDir "\Media\" presets[name]
    else if (InStr(name, "\"))
        path := name                      ; full path given
    else
        path := A_WinDir "\Media\" name   ; bare filename → assume Media folder

    if (FileExist(path)) {
        try SoundPlay(path)               ; async, doesn't block the sequence
    } else {
        try SoundPlay("*-1")              ; fallback: default system sound
    }
}
