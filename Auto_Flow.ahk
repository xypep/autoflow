#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn
CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"

; =============================================
;   Key Flow — AutoHotkey v2
; =============================================
; Entry point. The code lives in lib\ (keep that folder next to this file):
;
;   State.ahk       all mutable state, grouped in small classes
;   Helpers.ahk     pure helper functions (unit-tested)
;   Actions.ahk     the action registry — every action type is defined there
;   Handlers.ahk    what each action does at run time
;   Engine.ahk      start / pause / stop and the run loop
;   Document.ahk    editing the action list, undo / redo, drag & drop
;   Profile.ahk     saving and loading profiles
;   MainGui.ahk     the main window
;   EditDialog.ahk  the "Edit Action" dialog
;   Picker.ahk      position capture and color picker
;   Recorder.ahk    macro recorder
;   Overlay.ahk     OSD, toast notifications, sounds

#Include lib\State.ahk
#Include lib\Helpers.ahk
#Include lib\Actions.ahk
#Include lib\Handlers.ahk
#Include lib\Engine.ahk
#Include lib\Document.ahk
#Include lib\Profile.ahk
#Include lib\MainGui.ahk
#Include lib\EditDialog.ahk
#Include lib\Picker.ahk
#Include lib\Recorder.ahk
#Include lib\Overlay.ahk

A_MaxHotkeysPerInterval := 300      ; a fast mouse wheel in the color picker is not a runaway hotkey

Actions.Init()
BuildMainGui()
OnExit(OnAppExit)

; Never exit with a mouse button the sequence pressed still held down
OnAppExit(*) {
    ReleaseHeldButtons()
    return 0
}

; =============================================
;   Hotkeys
; =============================================
; The $ prefix keeps a sequence that itself sends F6–F8 from triggering them.
$F6:: StartAuto()
$F7:: PauseAuto()
$F8:: StopAuto()

#HotIf CaptureHotkeyActive()
+Space:: StartCapture()

#HotIf ListHotkeysActive()
^z:: Undo()
^y:: Redo()
#HotIf
