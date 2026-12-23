#Requires AutoHotkey v2.0
#SingleInstance Force
#Warn

; =============================================
;   Unit tests for the GUI-free parts of Key Flow
; =============================================
; Run:   AutoHotkey64.exe /ErrorStdOut tests\RunTests.ahk
; Prints one line per failure and a summary; the exit code is the number of
; failed checks (0 = all passed).

#Include ..\lib\State.ahk
#Include ..\lib\Helpers.ahk
#Include ..\lib\Actions.ahk
#Include ..\lib\Handlers.ahk
#Include ..\lib\Engine.ahk
#Include ..\lib\Profile.ahk
#Include Stubs.ahk

class T {
    static passed := 0, failed := 0, group := ""

    static Eq(actual, expected, what) {
        if (actual == expected) {
            this.passed++
            return
        }
        this.failed++
        Print("FAIL [" this.group "] " what "`n       expected: <" expected ">`n       actual:   <" actual ">")
    }
    static True(cond, what)  => this.Eq(cond ? 1 : 0, 1, what)
    static False(cond, what) => this.Eq(cond ? 1 : 0, 0, what)
}

Print(text) {
    try FileAppend(text "`n", "*", "UTF-8")
}

; A failing check must never leave a dialog open on a build machine
OnError(ReportError)
ReportError(err, mode) {
    Print("ERROR: " err.Message " — " err.What " (" err.File ":" err.Line ")")
    ExitApp(99)
}

Actions.Init()
RunAllTests()
Print("")
Print(T.passed " passed, " T.failed " failed")
ExitApp(T.failed)

Check(id, value) => Actions.Validate(Actions.Get(id), value)

RunAllTests() {

    ; ---------------------------------------------------------------------
    T.group := "conversion"
    T.Eq(SafeInt(" 42 "), 42, "SafeInt trims")
    T.Eq(SafeInt("abc", 7), 7, "SafeInt fallback")
    T.Eq(SafeInt("", 3), 3, "SafeInt empty")
    T.Eq(SafeNum("1.5"), 1.5, "SafeNum float")
    T.True(HasLeadingInt("250 ms"), "HasLeadingInt ok")
    T.False(HasLeadingInt("2s"), "HasLeadingInt rejects 2s")
    T.Eq(ParseCount("3 ticks"), 3, "ParseCount preset")
    T.Eq(ParseCount("250ms"), 250, "ParseCount without a space")
    T.Eq(ParseCount(0), 0, "ParseCount zero")
    T.Eq(ParseCount("2.0"), 2, "ParseCount computed variable")
    for junk in ["", "$pause", "fast", "2s", "-5"]
        T.Eq(ParseCount(junk), "", "ParseCount rejects <" junk ">")
    T.Eq(ParseSpeed("2x"), 2, "ParseSpeed 2x")
    T.Eq(ParseSpeed("0.25x"), 0.25, "ParseSpeed 0.25x")
    T.Eq(ParseSpeed("0x"), 1, "ParseSpeed guards zero")
    T.Eq(ParseSpeed("junk"), 1, "ParseSpeed fallback")
    T.Eq(Round(500 / ParseSpeed("2x")), 250, "2x speed halves a delay")
    T.Eq(Round(500 / ParseSpeed("0.5x")), 1000, "0.5x speed doubles a delay")
    T.Eq(Clamp(5, 0, 3), 3, "Clamp high")
    T.Eq(Clamp(-5, 0, 3), 0, "Clamp low")

    ; ---------------------------------------------------------------------
    T.group := "coords"
    c := ParseCoords("960 540")
    T.True(c && c[1] = 960 && c[2] = 540, "plain coords")
    c := ParseCoords(" -100   25 ")
    T.True(c && c[1] = -100 && c[2] = 25, "negative + extra spaces")
    c := ParseCoords("960,540")
    T.True(c && c[1] = 960 && c[2] = 540, "comma separated")
    T.Eq(ParseCoords("960"), "", "one number is invalid")
    T.Eq(ParseCoords("a b"), "", "letters are invalid")
    T.Eq(ParseCoords("1 2 3"), "", "three numbers are invalid")
    f := SplitFields(" a | b |c ")
    T.True(f.Length = 3 && f[1] = "a" && f[2] = "b" && f[3] = "c", "SplitFields trims")
    f := SplitFields("t | a | b | c", 2)
    T.True(f.Length = 2 && f[2] = "a | b | c", "SplitFields maxParts keeps the rest")

    ; ---------------------------------------------------------------------
    T.group := "keys"
    T.Eq(KeyToSend("F5", "^"), "^{F5}", "function key with modifier")
    T.Eq(KeyToSend("Arrow Up"), "{Up}", "friendly name")
    T.Eq(KeyToSend("Page Down"), "{PgDn}", "friendly name 2")
    T.Eq(KeyToSend("Up"), "{Up}", "recorded key name is not typed as text")
    T.Eq(KeyToSend("PgDn"), "{PgDn}", "recorded PgDn")
    T.Eq(KeyToSend("NumpadEnter"), "{NumpadEnter}", "recorded NumpadEnter")
    T.Eq(KeyToSend("a", "+"), "+a", "single letter")
    T.Eq(KeyToSend("!"), "{!}", "modifier symbol is escaped")
    T.Eq(KeyToSend("{Up 3}"), "{Up 3}", "raw Send syntax passes through")
    T.Eq(KeyToSend("hello"), "hello", "plain text passes through")
    T.Eq(ComboToSend("Ctrl+C  (Copy)"), "^c", "combo preset")
    T.Eq(ComboToSend("Ctrl+Shift+Z  (Redo)"), "^+z", "combo two modifiers")
    T.Eq(ComboToSend("Alt+F4  (Close Window)"), "!{F4}", "combo with named key")
    T.Eq(ComboToSend("Ctrl+Shift+Esc  (Task Manager)"), "^+{Escape}", "combo Esc")
    T.Eq(ComboToSend("Win+D  (Show Desktop)"), "#d", "combo Win")
    T.Eq(ComboToSend("Ctrl+Alt+K"), "^!k", "typed combo")
    T.Eq(ComboToSend("^c"), "^c", "raw combo passes through")
    T.Eq(ModsFromFlags(1, 0, 1, 0), "^+", "ModsFromFlags")
    T.Eq(ModsLabel("^!+#"), "Ctrl+Alt+Shift+Win+", "ModsLabel")

    ; ---------------------------------------------------------------------
    T.group := "variables"
    vars := Map("counter", 5, "name", "Ada")
    T.Eq(ExpandVars("n=$counter!", vars), "n=5!", "ExpandVars known")
    T.Eq(ExpandVars("costs $5 or $unknown", vars), "costs $5 or $unknown", "ExpandVars leaves unknown names")
    T.Eq(ExpandVars("$name$counter", vars), "Ada5", "ExpandVars adjacent")
    T.Eq(ExpandVars("no vars", vars), "no vars", "ExpandVars no dollar")
    T.Eq(VarName(" $counter "), "counter", "VarName strips $")
    T.True(CompareValues(5, "==", "5"), "numeric ==")
    T.True(CompareValues("10", ">", "9"), "numeric > (not text order)")
    T.True(CompareValues(3, "<=", 3), "<=")
    T.True(CompareValues("abc", "==", "ABC"), "text == ignores case")
    T.True(CompareValues("abc", "!=", "abd"), "text !=")
    T.False(CompareValues(1, "??", 1), "unknown operator is false")
    T.True(CompareValues("", "==", 0), "empty counts as 0 next to a number")
    T.True(CompareValues(1, ">", ""), "number > empty")
    T.False(CompareValues("", "==", "abc"), "empty is not equal to text")
    T.Eq(KeyToSend("Sleep"), "Sleep", "Sleep is never sent as the Sleep key")
    T.Eq(KeyToSend("Home"), "{Home}", "key names are still sent as keys")
    T.False(Actions.Get("Run PowerShell").expand, "Run PowerShell does not expand $variables")
    T.True(IsCompareOp(">="), "IsCompareOp")
    T.False(IsCompareOp("=>"), "IsCompareOp rejects")

    ; ---------------------------------------------------------------------
    T.group := "escaping"
    for sample in ["plain", "a|b", "back\slash", "\p literal", "x\|y", "line1`nline2", "§ 5 BGB", "  spaces  ", "\\\"]
        T.Eq(UnescapeField(EscapeField(sample)), sample, "round-trip <" sample ">")
    T.False(InStr(EscapeField("a|b`nc"), "|") || InStr(EscapeField("a|b`nc"), "`n"), "escaped text has no | or newline")
    T.Eq(StripEmoji("⌨️ Press Key"), "Press Key", "StripEmoji")
    T.Eq(StripEmoji("🖱️ Var: Mouse Pos"), "Var: Mouse Pos", "StripEmoji 2")

    ; ---------------------------------------------------------------------
    T.group := "powershell"
    T.Eq(Base64Utf16("dir"), "ZABpAHIA", "Base64Utf16")
    T.Eq(Base64Utf16(""), "", "Base64Utf16 empty")
    cmd := PowerShellCommandLine('Get-Process | Out-File "C:\my file.txt"')
    T.True(InStr(cmd, "-EncodedCommand ") && !InStr(cmd, '"'), "commands are encoded — no quoting problems")
    cmd := PowerShellCommandLine("C:\My Scripts\job.ps1")
    T.True(InStr(cmd, '-File "C:\My Scripts\job.ps1"'), ".ps1 path runs with -File, quoted")
    cmd := PowerShellCommandLine("C:\A\JOB.PS1")
    T.True(InStr(cmd, "-File "), ".ps1 detection ignores case")

    ; ---------------------------------------------------------------------
    T.group := "registry"
    T.Eq(Actions.defs.Length, 50, "number of action types")
    ids := Map(), ids.CaseSense := "Off"
    for def in Actions.defs {
        T.False(ids.Has(def.id), "unique id " def.id)
        ids[def.id] := true
        T.True(def.HasOwnProp("run"), def.id " has a handler")
        T.Eq(StripEmoji(def.label), def.id, def.id " label strips to its id")
        T.Eq(Actions.Resolve(def.label), def.id, def.id " resolves from its label")
    }
    T.Eq(Actions.Resolve("press key"), "Press Key", "Resolve ignores case")
    T.Eq(Actions.Resolve("Something New"), "Something New", "unknown types are kept")
    T.Eq(Actions.Get("nope"), "", "Get unknown")
    T.True(Actions.Get("Run PowerShell").danger && Actions.Get("Kill Process").danger, "dangerous actions are flagged")
    T.False(Actions.Get("Press Key").danger, "harmless actions are not flagged")
    T.Eq(Actions.Display("Copy", "(auto)", ""), "—", "Display auto")
    T.Eq(Actions.Display("Press Key", "F5", "^"), "Ctrl+F5", "Display Press Key")
    T.Eq(Actions.Display("Drag", "1 2 | 3 4", ""), "(1 2) → (3 4)", "Display Drag")
    T.Eq(Actions.Display("Var: Set If", "c|>=|10|0", ""), "if c >= 10  →  c = 0", "Display Set If")
    T.Eq(Actions.Display("Jump If", "c|<|10|loop", ""), "if c < 10  →  loop", "Display Jump If")
    T.Eq(Actions.Display("Jump To", "3", ""), "→ row 3", "Display Jump row")
    T.Eq(Actions.Display("Jump To", "loop", ""), "→ label loop", "Display Jump label")
    T.Eq(Actions.Display("Open URL", "https://example.com/a/b", ""), "example.com", "Display URL")
    T.Eq(Actions.Display("Find Image", "C:\img\ok.png", ""), "ok.png", "Display file name")
    T.Eq(Actions.Display("Mystery", "v", ""), "v", "Display unknown type")
    for def in Actions.defs {
        if (def.HasOwnProp("presetsFn"))
            continue
        for preset in def.presets {
            if (!InStr(preset, "C:\path\to"))
                T.Eq(Actions.Validate(def, preset), "", def.id " preset is valid: " preset)
        }
    }

    ; ---------------------------------------------------------------------
    T.group := "validation"
    T.Eq(Check("Copy", ""), "", "auto types need no value")
    T.True(Check("Type Text", "") != "", "empty value rejected")
    T.Eq(Check("Left Click", "Current Position"), "", "click current position")
    T.Eq(Check("Left Click", "960 540"), "", "click coords")
    T.True(Check("Left Click", "960;") != "", "click junk rejected")
    T.Eq(Check("Left Click", "$mx $my"), "", "click with variables is checked at run time")
    T.True(Check("Drag", "1 2") != "", "drag needs two points")
    T.Eq(Check("Wait (ms)", "250"), "", "wait number")
    T.True(Check("Wait (ms)", "2s") != "", "wait '2s' rejected")
    T.Eq(Check("Wait for Color", "5 5 | FF0000"), "", "color short form")
    T.Eq(Check("Wait for Color", "5 5 | ff0000 | 3 3 | AVG | 2000 | jump loop"), "", "color long form")
    T.True(Check("Wait for Color", "5 5 | red") != "", "color name rejected")
    T.True(Check("Wait for Color", "5 5 | FF0000 | 3 3 | MAX") != "", "bad mode rejected")
    T.True(Check("Wait for Color", "5 5 | FF0000 | 3 3 | ANY | 10 | explode") != "", "bad timeout action rejected")
    T.Eq(Check("Var: Set", "counter | 0"), "", "var set")
    T.True(Check("Var: Set", "counter") != "", "var set needs a value")
    T.True(Check("Var: Set If", "c | => | 1 | 2") != "", "bad operator rejected")
    T.Eq(Check("Jump If", "c | < | 10 | loop"), "", "jump if")
    T.True(Check("Jump If", "c | < | 10") != "", "jump if needs a target")
    T.Eq(Check("Repeat Key", "F5 | 3"), "", "repeat key")
    T.Eq(Check("Repeat Key", "F5 | $n"), "", "repeat key with variable")
    T.True(Check("Repeat Key", "F5 | many") != "", "repeat count must be a number")

    for bad in ["my-var", "my var", "zähler"] {
        T.True(Check("Var: Set", bad " | 0") != "", "var set rejects name <" bad ">")
        T.True(Check("Var: From Clipboard", bad) != "", "from clipboard rejects name <" bad ">")
        T.True(Check("Var: Win Title", bad) != "", "win title rejects name <" bad ">")
        T.True(Check("Var: Mouse Pos", "mx | " bad) != "", "mouse pos rejects second name <" bad ">")
        T.True(Check("Jump If", bad " | < | 10 | loop") != "", "jump if rejects name <" bad ">")
    }
    T.Eq(Check("Var: Set", "$my_var2 | 0"), "", "valid name, leading $ tolerated")

    ; ---------------------------------------------------------------------
    T.group := "profile"
    list := [
        NewAction("Press Key", "F5", "^", 500),
        NewAction("Type Text", "  a|b \ c  ", "", 0),
        NewAction("Type Text", "§ 5 BGB", "", 10),
        NewAction("Copy", "(auto)", "", 30),
        NewAction("Run PowerShell", 'Write-Host "hi" | Out-Null', "", 40)
    ]
    text := SerializeProfile(list, Map("Repetitions", "3", "Speed", "2x"))
    T.Eq(SubStr(text, 1, 12), "#KEYFLOW v3`n", "v3 header")
    parsed := ParseProfile(text)
    T.Eq(parsed.version, 3, "version")
    T.Eq(parsed.actions.Length, list.Length, "all actions come back")
    for i, a in list {
        if (i > parsed.actions.Length)
            break
        b := parsed.actions[i]
        T.Eq(b.type, a.type, "row " i " type")
        T.Eq(b.value, a.value, "row " i " value")
        T.Eq(b.mods, a.mods, "row " i " mods")
        T.Eq(b.delay, a.delay, "row " i " delay")
    }
    T.Eq(parsed.settings.Get("Repetitions", ""), "3", "setting Repetitions")
    T.Eq(parsed.settings.Get("Speed", ""), "2x", "setting Speed")

    ; v2 file: escaped fields, no settings; a "§" in the value must survive
    parsed := ParseProfile("#KEYFLOW v2`r`nType Text|1000||§ 5 BGB`r`nLeft Click|500||960 540`r`n")
    T.Eq(parsed.actions.Length, 2, "v2 line count")
    T.Eq(parsed.actions[1].type, "Type Text", "v2: § line keeps its type")
    T.Eq(parsed.actions[1].value, "§ 5 BGB", "v2: § line keeps its value")
    T.Eq(parsed.actions[1].delay, 1000, "v2: § line keeps its delay")
    T.Eq(parsed.settings.Count, 0, "v2 has no settings")

    ; v1 file: no header, unescaped, value may contain pipes
    parsed := ParseProfile("Press Key|500|^|F5`nVar: Set If|0||counter|==|5|0`n")
    T.Eq(parsed.version, 1, "v1 version")
    T.Eq(parsed.actions.Length, 2, "v1 line count")
    T.Eq(parsed.actions[2].value, "counter|==|5|0", "v1 keeps pipes in the value")

    ; oldest format: type§value§delay§mods, types may still carry the emoji
    parsed := ParseProfile("⌨️ Press Key§F5§500§^`nType Text§Hello§100`n")
    T.Eq(parsed.actions.Length, 2, "legacy line count")
    T.Eq(parsed.actions[1].type, "Press Key", "legacy type resolved")
    T.Eq(parsed.actions[1].mods, "^", "legacy mods")
    T.Eq(parsed.actions[2].delay, 100, "legacy delay")

    ; junk never throws and never produces actions
    parsed := ParseProfile("this is not`na profile at all`n|||`n")
    T.Eq(parsed.actions.Length, 1, "only the 4-field line parses")
    parsed := ParseProfile("")
    T.Eq(parsed.actions.Length, 0, "empty file")
    parsed := ParseProfile("#KEYFLOW v3`nPress Key|-5|^|F5`n")
    T.Eq(parsed.actions[1].delay, 0, "negative delay is clamped")

    T.Eq(DescribeRiskyActions([NewAction("Press Key", "F5")]), "", "harmless profile has no warning")
    T.True(InStr(DescribeRiskyActions(list), "Row 5") > 0, "risky rows are listed")
    T.Eq(DescribeRiskyActions([NewAction("Open Program", "Notepad")]), "", "built-in app names need no warning")
    for value in ["cmd.exe /c del x", "C:\Tools\app.exe", "$cmd"]
        T.True(DescribeRiskyActions([NewAction("Open Program", value)]) != "", "Open Program is risky: " value)

    ; run settings count as unsaved changes
    Stub.settings := Map("Repetitions", "1")
    MarkSaved()
    T.False(HasUnsavedChanges(), "clean after MarkSaved")
    Stub.settings := Map("Repetitions", "5")
    T.True(HasUnsavedChanges(), "changed setting is unsaved")
    Stub.settings := Map("Repetitions", "1")
    T.False(HasUnsavedChanges(), "changing it back is clean again")
    Doc.dirty := true
    T.True(HasUnsavedChanges(), "changed list is unsaved")
    MarkSaved()

    ; ---------------------------------------------------------------------
    T.group := "flow"
    steps := [NewAction("Label", "Loop"), NewAction("Press Key", "a"), NewAction("Label", "end"), NewAction("Label", "loop")]
    labels := BuildLabelMap(steps)
    T.Eq(labels.Get("loop", 0), 1, "first label wins, case-insensitive")
    T.Eq(ResolveJumpTarget("2", labels, 4), 2, "row number")
    T.Eq(ResolveJumpTarget(" END ", labels, 4), 3, "label name")
    T.Eq(ResolveJumpTarget("9", labels, 4), 0, "row out of range")
    T.Eq(ResolveJumpTarget("0", labels, 4), 0, "row zero")
    T.Eq(ResolveJumpTarget("nowhere", labels, 4), 0, "unknown label")

    ; ---------------------------------------------------------------------
    T.group := "handlers"
    RunState.vars.Clear(), RunState.active := true
    DoVarSet("counter | 2")
    DoVarMath("counter | 3", 1)
    T.Eq(RunState.vars["counter"], 5, "Set + Add")
    DoVarMath("counter | $counter", -1)
    T.Eq(RunState.vars["counter"], 0, "Sub with a variable amount")
    DoVarSet("copy | value is $counter")
    T.Eq(RunState.vars["copy"], "value is 0", "Set expands variables in the value")
    DoVarSetIf("counter | == | 0 | 10")
    T.Eq(RunState.vars["counter"], "10", "Set If true")
    DoVarSetIf("counter | < | 5 | 99")
    T.Eq(RunState.vars["counter"], "10", "Set If false")
    DoVarRandom("r | 7 | 3")
    T.True(RunState.vars["r"] >= 3 && RunState.vars["r"] <= 7, "Random tolerates swapped bounds")
    DoVarMath("fresh | 1.5", 1)
    T.Eq(RunState.vars["fresh"], 1.5, "Add starts missing variables at 0")

    RunState.labels := labels, RunState.rowCount := 4, RunState.jump := 0
    DoJumpIf("counter | >= | 10 | end")
    T.Eq(RunState.jump, 3, "Jump If true → label row")
    RunState.jump := 0
    DoJumpIf("counter | < | 10 | end")
    T.Eq(RunState.jump, 0, "Jump If false → no jump")
    RequestJump("2")
    T.Eq(RunState.jump, 2, "Jump To row")
    RunState.jump := 0
    RequestJump("missing")
    T.Eq(RunState.jump, 0, "Jump to a missing target is skipped")
    T.True(Stub.warnings.Length > 0, "…and reported")

    ; DoAction: expands variables for normal actions, not for Var actions
    Stub.sent := []
    Actions.Get("Type Text").run := (a, v) => Stub.sent.Push(v)
    DoAction(NewAction("Type Text", "n=$counter"))
    T.Eq(Stub.sent.Length ? Stub.sent[1] : "", "n=10", "DoAction expands $variables")
    DoAction(NewAction("Unknown Type", "x"))
    T.Eq(Stub.sent.Length, 1, "unknown action types are skipped")

    ; RunSleep: stops early, and reports whether the run is still active
    RunState.active := true, RunState.paused := false
    started := A_TickCount
    T.True(RunSleep(120), "RunSleep returns true while running")
    T.True(A_TickCount - started >= 100, "RunSleep waits")
    SetTimer(() => RunState.active := false, -100)
    started := A_TickCount
    T.False(RunSleep(5000), "RunSleep returns false once stopped")
    T.True(A_TickCount - started < 1500, "Stop interrupts a long sleep")

    ; Values that turn out unusable at run time are skipped and reported
    RunState.active := true, RunState.vars.Clear()
    for id, value in Map("Wait (ms)", "$nope", "Scroll Up", "$nope", "Scroll Down", "$nope", "Volume Up", "$nope",
            "Volume Down", "$nope", "Repeat Key", "F5 | $nope", "Wait for Color", "5 5 | FF0000 | 1 1 | ANY | $nope") {
        Stub.warnings := []
        started := A_TickCount
        DoAction(NewAction(id, value))
        T.Eq(Stub.warnings.Length, 1, id " reports an unset variable")
        T.True(A_TickCount - started < 500, id " is skipped, not run with a default")
    }

    ; An unreadable image is reported
    badImage := A_Temp "\keyflow_test_bad.png"
    try FileDelete(badImage)
    FileAppend("not an image", badImage)
    Stub.warnings := []
    DoFindImage(badImage)
    T.Eq(Stub.warnings.Length, 1, "Find Image reports an unreadable image")
    FileDelete(badImage)

    ; Paused time does not use up the Wait for Color timeout. The position is far
    ; off-screen, so the color never matches: 300 ms timeout + ~600 ms pause.
    ; (If the pause counted, the wait would end at ~750 ms.)
    SetTimer(() => RunState.paused := true, -100)
    SetTimer(() => RunState.paused := false, -700)
    started := A_TickCount
    DoWaitForColor("-30000 -30000 | 123456 | 1 1 | ANY | 300 | continue")
    T.True(A_TickCount - started >= 810, "pause extends the Wait for Color timeout (" (A_TickCount - started) " ms)")
}
