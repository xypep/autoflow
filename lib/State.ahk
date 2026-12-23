; =============================================
;   State.ahk — all mutable application state
; =============================================
; State lives in a few small static classes instead of loose globals, so every
; read/write names its owner (RunState.active, Doc.actions, ...) and no function
; needs a `global` declaration.

; --- Sequence run state -------------------------------------------------
class RunState {
    static busy      := false   ; RunActions is executing (even while it winds down)
    static active    := false   ; the loop should keep going (false = stop requested)
    static paused    := false
    static pausedMs  := 0       ; total time this run has spent paused
    static vars      := Map()   ; $variables of the current run
    static labels    := Map()   ; label name → row number (built once per run)
    static rowCount  := 0       ; number of rows in the running snapshot
    static jump      := 0       ; row requested by a Jump action (0 = none)
    static heldLeft  := false   ; mouse buttons the sequence is holding down
    static heldRight := false
    static minimized := false   ; main window was minimized by StartAuto
}

; --- The edited document (action list + undo history) -------------------
class Doc {
    static actions := []        ; [{type, value, mods, delay}, ...]  type = action id
    static undo    := []
    static redo    := []
    static dirty   := false     ; unsaved changes to the list
    static savedSettings := ""  ; run settings as last saved/loaded (see HasUnsavedChanges)
}

; --- Macro recorder -----------------------------------------------------
class Rec {
    static on        := false
    static hook      := ""      ; InputHook while recording
    static firstRow  := 0       ; first row added by this recording
    static lastTick  := 0       ; time of the previously recorded event
    static downX     := 0       ; left-button press position/time (click vs. drag)
    static downY     := 0
    static downTick  := 0
    static wasDirty  := false   ; Doc.dirty before the recording started
}

; --- Position capture + color picker ------------------------------------
class Picker {
    static capturing := false
    static picking   := false
    static mode      := "ANY"   ; "ANY" or "AVG"
    static regionW   := 1
    static regionH   := 1
    static zoomGui   := ""
    static canvas    := ""
    static infoLabel := ""
    static memDC     := 0       ; GDI objects reused for every magnifier frame
    static memBmp    := 0
    static oldBmp    := 0
    static ZOOM_FACTOR := 8       ; screen px → canvas px
    static CANVAS_SIZE := 160     ; canvas size in px
}

; --- OSD + toast windows ------------------------------------------------
class Overlay {
    ; Click-through (WS_EX_TRANSPARENT) and never focused (WS_EX_NOACTIVATE),
    ; so a sequence can click "through" the overlays.
    static STYLE     := "+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x20 +E0x08000000"
    static osd       := ""
    static osdStatus := ""
    static osdAction := ""
    static osdRepeat := ""
    static toast     := ""
}

; --- Main window controls (filled by BuildMainGui) ----------------------
class UI {
    static Main := ""
    static valueItems  := []     ; unfiltered value list of the current type
    static searchable  := false  ; live search enabled for the current type
    static lastSearch  := ""
    static filtering   := false  ; re-entrancy guard for the value filter
    static valueEdit   := 0      ; hwnd of the value ComboBox's edit field
    static dragRow     := 0      ; row being dragged in the list (0 = none)
}
