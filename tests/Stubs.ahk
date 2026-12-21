; Stand-ins for the GUI-side functions the engine calls, so the engine and the
; handlers can be tested without opening a window.

class Stub {
    static warnings := []
    static sent     := []
    static settings := Map()
}

RunWarn(msg) => Stub.warnings.Push(msg)
ShowToast(title, msg, durationMs := 3000, sound := "notify") => Stub.warnings.Push(title ": " msg)
CreateOSD() => 0
DestroyOSD() => 0
UpdateOSD(actionId, repCur, repMax) => 0
SetOSDStatus(text) => 0
SetStatus(state) => 0
HighlightRow(row) => 0
ReadRunSettings() => { maxRuns: 1, loopWait: 0, jitter: 0, speed: 1 }
CurrentSettings() => Stub.settings
ApplySettings(settings) => 0
SaveSnapshot() => 0
RebuildList() => 0
