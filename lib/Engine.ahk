; =============================================
;   Engine.ahk — running a sequence
; =============================================

StartAuto(*) {
    if (RunState.busy)
        return
    if (Rec.on) {
        MsgBox("Stop the recording before starting the sequence!", "Key Flow", "Icon!")
        return
    }
    if (Doc.actions.Length = 0) {
        MsgBox("No actions in the list!", "Key Flow", "Icon!")
        return
    }
    RunState.busy   := true
    RunState.active := true
    RunState.paused := false
    RunState.pausedMs := 0
    RunState.jump   := 0
    RunState.vars.Clear()
    SetStatus("RUNNING")

    ; Started from our own window? Get it out of the way, otherwise the first
    ; keystrokes and clicks of the sequence would land in Key Flow itself.
    RunState.minimized := WinActive("ahk_id " UI.Main.Hwnd) ? true : false
    if (RunState.minimized)
        UI.Main.Minimize()

    SetTimer(RunActions, -50)
}

RunActions() {
    ; Work on a snapshot: editing the list while it runs cannot break the run.
    try {
        list := CloneActions()
        RunState.labels   := BuildLabelMap(list)
        RunState.rowCount := list.Length
        cfg      := ReadRunSettings()
        runCount := 0
        CreateOSD()
        if (RunState.minimized)
            RunSleep(400)                       ; let the previous window take focus
        while (RunState.active) {
            i := 1
            while (i <= list.Length && RunSleep(0)) {
                a := list[i]
                HighlightRow(i)
                UpdateOSD(a.type, runCount + 1, cfg.maxRuns)
                try {
                    DoAction(a)
                } catch as e {
                    ShowToast("Key Flow", "Stopped — row " i " (" a.type ") failed:`n" e.Message, 6000, "error")
                    RunState.active := false
                    break
                }
                ; Delay after the step: faster speed = shorter delay
                stepDelay := Round(a.delay / cfg.speed)
                stepDelay += (cfg.jitter > 0) ? Random(-cfg.jitter, cfg.jitter) : 0
                RunSleep(Max(0, stepDelay))
                if (RunState.jump > 0) {
                    i := RunState.jump
                    RunState.jump := 0
                } else {
                    i++
                }
            }
            runCount++
            if (!RunState.active || (cfg.maxRuns > 0 && runCount >= cfg.maxRuns))
                break
            RunSleep(cfg.loopWait)
        }
    } finally {
        FinishRun()                             ; always leave a clean state, even after an error
    }
}

; Reset everything a run touched. Safe to call more than once.
FinishRun() {
    ReleaseHeldButtons()
    RunState.active := false
    RunState.paused := false
    RunState.jump   := 0
    DestroyOSD()
    SetStatus("STOPPED")
    try UI.List.Modify(0, "-Select")
    if (RunState.minimized) {
        RunState.minimized := false
        try UI.Main.Restore()
    }
    RunState.busy := false              ; last: a new run must not start before cleanup is done
}

; Execute one action: look up its definition, expand $variables, run it.
DoAction(a) {
    def := Actions.Get(a.type)
    if (!def)
        return                                   ; unknown type (newer profile?) → skip
    value := (a.value = "(auto)") ? "" : a.value
    if (def.expand)
        value := ExpandVars(value)
    handler := def.run
    handler(a, value)
}

; Interruptible sleep: returns early when the sequence is stopped and holds
; (without using up the remaining time) while it is paused.
; Returns true if the sequence is still running afterwards.
RunSleep(ms) {
    deadline := A_TickCount + ms
    while (RunState.active) {
        if (RunState.paused) {
            pauseStart := A_TickCount
            while (RunState.paused && RunState.active)
                Sleep(50)
            pausedFor := A_TickCount - pauseStart
            deadline += pausedFor
            RunState.pausedMs += pausedFor      ; lets callers with their own deadline do the same
        }
        left := deadline - A_TickCount
        if (left <= 0)
            break
        Sleep(Min(50, left))
    }
    return RunState.active
}

PauseAuto(*) {
    if (!RunState.busy || !RunState.active)
        return
    RunState.paused := !RunState.paused
    SetStatus(RunState.paused ? "PAUSED" : "RUNNING")
    SetOSDStatus(RunState.paused ? "Paused" : "Running")
}

; Only signals the loop; RunActions notices within ~50 ms and cleans up itself.
StopAuto(*) {
    RunState.active := false
    RunState.paused := false
}
