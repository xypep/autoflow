; =============================================
;   Document.ahk — editing the action list
; =============================================
; Doc.actions is the single source of truth; the ListView only mirrors it.
; Every change goes through SaveSnapshot() first, so it can be undone.

; --- ListView mirror ----------------------------------------------------

RowCells(a) => [Actions.Label(a.type), Actions.Display(a.type, a.value, a.mods), a.delay]

; Append an action to Doc.actions and add its ListView row
AppendAction(a) {
    Doc.actions.Push(a)
    UI.List.Add("", Doc.actions.Length, RowCells(a)*)
}

; Refresh a single ListView row from Doc.actions
UpdateRow(row) {
    UI.List.Modify(row, "", row, RowCells(Doc.actions[row])*)
}

RebuildList() {
    UI.List.Opt("-Redraw")
    UI.List.Delete()
    for i, a in Doc.actions
        UI.List.Add("", i, RowCells(a)*)
    UI.List.Opt("+Redraw")
}

; Selected row, or 0. Says so when nothing is selected and `complain` is set.
SelectedRow(complain := false) {
    row := UI.List.GetNext(0)
    if (row > Doc.actions.Length)
        row := 0
    if (!row && complain)
        MsgBox("Please select an action first.", "Key Flow", "Iconi")
    return row
}

; --- Add / delete / move ------------------------------------------------

AddAction(*) {
    def := CurrentDef()
    if (!def) {
        MsgBox("Please select a valid action type!", "Key Flow", "Icon!")
        return
    }
    value := def.keepSpaces ? UI.Value.Text : Trim(UI.Value.Text)
    if (problem := Actions.Validate(def, value)) {
        MsgBox(problem, "Key Flow", "Icon!")
        return
    }
    delay := Trim(UI.Delay.Value)
    if (!IsInteger(delay) || Integer(delay) < 0) {
        MsgBox("Delay must be a whole number of milliseconds (0 or more).", "Key Flow", "Icon!")
        return
    }
    SaveSnapshot()
    AppendAction(NewAction(def.id, def.auto ? "(auto)" : value, def.mods ? BuildMods() : "", Integer(delay)))
}

DelRow(*) {
    if (!(row := SelectedRow(true)))
        return
    SaveSnapshot()
    Doc.actions.RemoveAt(row)
    RebuildList()
    if (Doc.actions.Length)
        UI.List.Modify(Min(row, Doc.actions.Length), "Select Focus Vis")
}

ClearAll(*) {
    if (Doc.actions.Length = 0)
        return
    if (MsgBox("Really delete all actions?", "Key Flow", "YesNo Icon?") = "Yes") {
        SaveSnapshot()
        Doc.actions := []
        UI.List.Delete()
    }
}

MoveUp(*)   => MoveSelectedRow(-1)
MoveDown(*) => MoveSelectedRow(+1)

; Swap the selected row with its neighbour (dir = -1 up, +1 down)
MoveSelectedRow(dir) {
    row    := SelectedRow()
    target := row + dir
    if (!row || target < 1 || target > Doc.actions.Length)
        return
    SaveSnapshot()
    tmp                 := Doc.actions[row]
    Doc.actions[row]    := Doc.actions[target]
    Doc.actions[target] := tmp
    UpdateRow(row)
    UpdateRow(target)
    UI.List.Modify(target, "Select Focus Vis")
}

; --- Undo / Redo --------------------------------------------------------

; Call BEFORE changing Doc.actions
SaveSnapshot() {
    Doc.undo.Push(CloneActions())
    if (Doc.undo.Length > 50)
        Doc.undo.RemoveAt(1)
    Doc.redo  := []
    Doc.dirty := true
}

Undo(*) => StepHistory(Doc.undo, Doc.redo)
Redo(*) => StepHistory(Doc.redo, Doc.undo)

StepHistory(from, to) {
    if (from.Length = 0)
        return
    to.Push(CloneActions())
    Doc.actions := from.Pop()
    Doc.dirty   := true
    RebuildList()
}

; --- Drag & drop row reordering -----------------------------------------

; LVN_BEGINDRAG
OnListBeginDrag(ctrl, lParam) {
    UI.dragRow := NumGet(lParam, 3 * A_PtrSize, "Int") + 1   ; NMLISTVIEW.iItem
    SetTimer(ListDragLoop, 15)
}

; 1-based row under the mouse cursor, 0 if none
ListRowAtCursor() {
    MouseGetPos(&mx, &my)
    hti := Buffer(24, 0)                    ; LVHITTESTINFO: POINT + flags + iItem + iSubItem + iGroup
    NumPut("Int", mx, "Int", my, hti)
    DllCall("ScreenToClient", "Ptr", UI.List.Hwnd, "Ptr", hti)
    result := SendMessage(0x1012, 0, hti, UI.List.Hwnd)      ; LVM_HITTEST
    return (result >= 0 && result < 0x7FFFFFFF) ? result + 1 : 0
}

ListDragLoop() {
    from := UI.dragRow
    if (!from || GetKeyState("Escape", "P")) {               ; finished or cancelled
        EndListDrag()
        return
    }
    target := ListRowAtCursor()
    if (GetKeyState("LButton", "P")) {                       ; still dragging → live feedback
        ToolTip((target > 0 && target != from)
            ? "  ↕  Move row " from " → " target "  "
            : "  ↕  Dragging row " from "…  ")
        return
    }
    EndListDrag()                                            ; released → drop
    if (target > 0 && target != from && from <= Doc.actions.Length) {
        SaveSnapshot()
        moved := Doc.actions.RemoveAt(from)
        Doc.actions.InsertAt(Min(target, Doc.actions.Length + 1), moved)
        RebuildList()
        UI.List.Modify(Min(target, Doc.actions.Length), "Select Focus Vis")
    }
}

EndListDrag() {
    SetTimer(ListDragLoop, 0)
    ToolTip()
    UI.dragRow := 0
}
