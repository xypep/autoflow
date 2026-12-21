# Key Flow (autoflow)

A GUI tool for building and running Windows automation sequences with keys, mouse, text, variables and more, written in **AutoHotkey v2**.

You build a list of actions (press a key, click at a position, wait for a color, open a program, …), then run it once, several times or in an endless loop.

---

## Features

- **50 action types**: keyboard, mouse, text, clipboard, windows, processes, PowerShell, notifications
- **Variables** (`$name`) with set, add, subtract, conditional set, random, clipboard, mouse position and window title, usable in almost every value
- **Flow control** with Label, Jump To, Jump If, Repeat Key and Stop Sequence
- **Screen vision**: Wait for Color (pixel or region, with timeout handling) and Find Image
- **Position capture** and **color picker** with magnifier
- **Macro recorder** for keys, clicks and drags with real timing
- **Run settings**: repetitions, pause between runs, random jitter, speed factor
- **Editing**: double-click to edit, drag & drop reordering, undo/redo (50 steps), input validation
- **Profiles**: save and load sequences, including run settings, as `.txt`
- **Live OSD** showing the current action and repetition while running

---

## Requirements

- Windows 10 / 11
- [AutoHotkey **v2.0**](https://www.autohotkey.com/). v1.1 will **not** work.

## Getting Started

1. Install AutoHotkey v2.
2. Download or clone this repository. Keep the `lib\` folder next to `Auto_Flow.ahk`; the script does not run from the single file alone.
3. Double-click `Auto_Flow.ahk`.

The window opens with a few example actions already in the list.

### Quick Start

1. Choose an **Action Type**.
2. Pick or type a **Value**. Many types have presets, and long lists can be searched by typing.
3. Set the **Delay (ms)**, which is the pause *after* this action.
4. Click **➕ Add**.
5. Press **F6** or **▶ START**.

If you start a run while the Key Flow window is active, it minimizes itself for the run, so the first keys and clicks go to the window behind it, and comes back when the run ends.

---

## Hotkeys

| Key | Action | Scope |
|---|---|---|
| `F6` | Start sequence | Global |
| `F7` | Pause / resume | Global |
| `F8` | Stop | Global |
| `Shift+Space` | Capture mouse position | Key Flow window, while a position-taking action is selected |
| `Ctrl+Z` / `Ctrl+Y` | Undo / Redo | Key Flow window, except while typing in a text field |
| `Esc` | Cancel capture, color pick, recording or row drag | While active |

Pause and Stop take effect within about 50 ms, even in the middle of a long delay, `Wait (ms)` or `Wait for Color`. A paused delay or `Wait for Color` timeout continues with its remaining time.

A sequence that itself sends `F6`, `F7` or `F8` does not trigger these hotkeys.

---

## Run Settings

| Setting | Description |
|---|---|
| **Repetitions** | How many times the whole list runs. `0` = endless loop |
| **Pause between runs (ms)** | Wait time between two repetitions |
| **Jitter (±ms)** | Random offset added to every step delay |
| **Speed** | Step delays are divided by this factor: `2x` runs twice as fast, `0.5x` half as fast. Applies to the Delay column, not to `Wait (ms)` actions |

Variables are reset every time a run starts. Run settings are saved with a profile.

---

## Action Reference

Coordinates are **screen coordinates** (`x y`). Fields are separated by `|`.

### Keys

| Type | Value | Example |
|---|---|---|
| ⌨️ Press Key | Key name, plus Ctrl/Alt/Shift/Win checkboxes | `F5`, `Enter`, `a`, `PgDn` |
| 🔗 Hotkey Combo | Preset combo, or type your own | `Ctrl+S  (Save)`, `Ctrl+Alt+K` |

To lock the PC use **🔒 Lock PC**; Windows does not accept a simulated `Win+L`.

### Mouse

| Type | Value | Example |
|---|---|---|
| 🖱️ Left / Right / Double / Middle Click | `Current Position` or `x y` | `960 540` |
| 🖱️ Hold / Release Left, Hold / Release Right | none | — |
| 🖱️ Drag | `x1 y1 \| x2 y2` | `100 200 \| 400 500` |
| ➡️ Move Mouse | `x y` | `500 300` |
| 🔼 Scroll Up / 🔽 Scroll Down | Number of ticks | `3 ticks` |
| 🎨 Wait for Color | `x y \| RRGGBB \| w h \| ANY/AVG \| timeout ms \| on timeout` | `500 300 \| FF0000 \| 5 5 \| ANY \| 10000 \| stop` |

**Wait for Color** waits until the color appears. Only `x y | RRGGBB` is required.

| Field | Meaning | Default |
|---|---|---|
| `w h` | Size of the region around the position | `1 1` |
| `ANY` / `AVG` | `ANY`: at least one pixel in the region matches exactly. `AVG`: the region's average color matches exactly | `ANY` |
| `timeout ms` | How long to wait | `10000` |
| `on timeout` | `continue`, `stop`, or `jump <row or label>` | `continue` |

Mouse buttons still held by **Hold Left / Hold Right** are released automatically when a run ends or is stopped.

### Text & Input

| Type | Value |
|---|---|
| 💬 Comment | Any text. Does nothing, useful for notes and section markers |
| ✏️ Type Text | Text to type. Leading and trailing spaces are kept |
| 📋 Copy / 📋 Paste / ✂️ Cut / ↩️ Undo / 🔲 Select All | none (sends `Ctrl+C/V/X/Z/A`) |

### System

| Type | Value | Example |
|---|---|---|
| ⏳ Wait (ms) | Milliseconds | `2000 ms` |
| 🚀 Open Program | Friendly name, exe name or full path | `Notepad`, `C:\Tools\app.exe` |
| 🔊 Volume Up / 🔉 Volume Down | Steps | `2 steps` |
| 🔇 Mute Toggle, 📸 Screenshot, 🔒 Lock PC | none | — |
| 🔔 Notification | `title \| message`. The sound can be chosen in the edit dialog | `Key Flow \| Counter: $counter` |
| 📜 Run PowerShell | Command or path to a `.ps1` file (runs hidden) | `ipconfig /flushdns` |
| 🌐 Open URL | URL (`https://` is added if missing) | `www.example.com` |

### Windows & Processes

| Type | Value |
|---|---|
| ➖ Minimize / ⬜ Maximize / ❌ Close Window | `Current Window` or a process name like `notepad.exe` |
| 🔫 Kill Process | Process name or full path. Force-closes **every** instance without asking |

### Variables

| Type | Value | Effect |
|---|---|---|
| 📊 Var: Set | `name \| value` | `name = value` |
| 📊 Var: Add | `name \| amount` | `name += amount` |
| 📊 Var: Sub | `name \| amount` | `name -= amount` |
| 📊 Var: Set If | `name \| op \| check \| newvalue` | If `name op check`, then `name = newvalue` |
| 📊 Var: Random | `name \| min \| max` | Random whole number, inclusive |
| 📋 Var: From Clipboard | `name` | Stores the clipboard text |
| 🖱️ Var: Mouse Pos | `xName \| yName` | Stores the current mouse position |
| 🪟 Var: Win Title | `name` | Stores the active window's title |

**Variable names** may contain letters (A-Z), digits and `_`. Other names are rejected, because `$name` could not read them back.

**Reading variables.** `$name` is replaced by the variable's value in the value of every action except **Run PowerShell**, for example `Type Text` `Hello $user`, `Left Click` `$mx $my`, `Wait (ms)` `$pause`, `Repeat Key` `F5 | $n`.

- The only field that is never expanded is the variable **name** of a Var action or Jump If. Their other fields are expanded: Set value, Add/Sub amount, Set If check and new value, Random min and max, Jump If value and target.
- Unknown names are left as they are, so text like `$5` survives.
- **Run PowerShell is not expanded.** `$name` is PowerShell's own variable syntax, and inserting variable content (for example clipboard text) into a command line would be an injection risk.

**Comparisons** (Set If, Jump If) use `== != > < >= <=`. They compare numerically when both sides are numbers, otherwise as case-insensitive text. A variable that was never set, or is empty, counts as `0` next to a number.

### Flow

| Type | Value | Effect |
|---|---|---|
| 🔁 Repeat Key | `key \| count` | Presses the key `count` times |
| 🏷️ Label | Name | A named jump target. Does nothing by itself |
| 🔁 Jump To | Row number or Label name | Continues at that row (unconditional) |
| 🔀 Jump If | `name \| op \| value \| target` | Jumps to the row number or Label when the comparison is true |
| 🛑 Stop Sequence | none | Ends the run |

Prefer **Labels** over row numbers: a row number points somewhere else as soon as rows are moved or deleted, a Label does not. Label names are not case-sensitive; if a name exists twice, the first one is used. A jump to a target that does not exist is skipped and reported in a toast.

**Example: press F5 ten times, one second apart**

| # | Type | Value | Delay |
|---|---|---|---|
| 1 | 📊 Var: Set | `counter \| 0` | 0 |
| 2 | 🏷️ Label | `loop` | 0 |
| 3 | ⌨️ Press Key | `F5` | 1000 |
| 4 | 📊 Var: Add | `counter \| 1` | 0 |
| 5 | 🔀 Jump If | `counter \| < \| 10 \| loop` | 0 |

### Vision

| Type | Value |
|---|---|
| 🔍 Find Image | Path to a `.png` / `.bmp` / `.gif` file. Searches all monitors and clicks the **center** of the match. If not found, the step is skipped |

---

## Tools

### Position Capture

For click, move and drag types, click **🎯 Capture Position** or press `Shift+Space`, then click anywhere on screen. The position is filled in and also copied to the clipboard. For **Drag**, capture twice: the first click sets the start, the second sets the end.

The capturing click is swallowed. It is **not** passed to the app under the cursor, so capturing the position of a button does not press it.

### Color Picker

For **Wait for Color**, click **🎨 Pick Color**. A magnifier follows the cursor.

| Input | Effect |
|---|---|
| Left click | Pick position and color (the click is swallowed) |
| `Shift` + scroll | Resize the sample region (`Shift+Alt` for bigger steps) |
| `Tab` or `M` | Toggle `ANY` / `AVG` mode |
| `Esc` | Cancel |

Timeout fields already in the value are kept when you pick again.

### Macro Recorder

Click **⏺ Record Macro**. The window minimizes and the recorder captures:
- **Key presses** including Ctrl/Alt/Shift/Win
- **Left clicks** and **right clicks** with their position
- **Left-button drags** (press, move, release)

Your input still reaches the active window while recording. The real time between two events becomes the delay of the earlier action, so playback keeps the original rhythm.

Press `Esc` to stop. Recorded actions are appended to the list, and a single **Undo** removes the whole recording.

### Editing the List

- **Double-click** a row to edit it. The edit dialog is modal: the main window is locked until you save or cancel.
- **Drag & drop** rows, or use **▲ Up / ▼ Dn**, to reorder.
- **🗑️ Del** removes the selected row, **🧹 All** clears the list.
- **Undo / Redo** keeps up to 50 steps.
- Values are **validated** on Add and on Save. Bad coordinates, a wait like `2s`, an unknown operator and similar mistakes are rejected with a message. Values containing a `$variable` are checked at run time instead.
- Closing the window with unsaved changes to the list or the run settings asks whether to save first.

At run time, a step that cannot be carried out (for example invalid coordinates or a count that uses a variable that was never set) is **skipped and reported in a toast**. It is never executed "somewhere else". If an action fails with an error, the run stops and the toast names the row.

---

## Profiles

**💾 Save Profile** and **📂 Load Profile** store the action list and the run settings as a UTF-8 text file:

```text
#KEYFLOW v3
@Jitter=0
@LoopDelay=1000
@Repetitions=1
@Speed=1x
Press Key|500|^|F5
Type Text|1000||Hello World!
Left Click|500||960 540
```

Lines starting with `@` are run settings. Every other line is `type|delay|mods|value`; `|`, `\` and line breaks inside fields are escaped.

- `.txt` is appended if you save without an extension.
- Older files (v2, v1 and the original `§` format) still load.
- Loading can be undone with `Ctrl+Z`.
- A file that contains no actions leaves your current list untouched.
- A profile that contains **Run PowerShell**, **Kill Process** or **Open Program** actions (other than the built-in app names such as `Notepad`) lists them and asks for confirmation before it is loaded.

---

## ⚠️ Safety

Some actions can do real damage when a sequence misbehaves or runs in an endless loop:

- **🔫 Kill Process** force-closes every instance of a program without asking, so unsaved work is lost.
- **📜 Run PowerShell** runs commands hidden with `-ExecutionPolicy Bypass`. Commands are passed with `-EncodedCommand`, so quotes in a command cannot change what is executed. The presets no longer contain shutdown, restart or process-killing commands.
- **Profiles are programs.** Only load profiles you trust, and read the confirmation list when one contains PowerShell, Kill Process or Open Program actions. `Open Program` accepts a full command line, so it can run anything.
- **Clicks and keystrokes** go to whatever window is active.

Built-in safeguards: `F8` stops within about 50 ms, held mouse buttons are released when a run ends, and the OSD and toasts are click-through, so they never intercept a click or take focus.

Test new sequences with **Repetitions = 1** and keep `F8` in reach.

---

## Known Limitations

- **Wait for Color** matches exactly; there is no color tolerance.
- **Find Image** has no tolerance and no retry. It searches once and moves on.
- **Jump targets given as row numbers** shift when rows are moved or deleted. Use Labels.
- There are no nested loop or if blocks; loops are built from Label + Jump If.
- The **recorder** does not record scrolling, middle clicks or mouse movement without a button.
- Pause and Stop cannot interrupt a single action that is already executing, such as one drag or one launched program.
- Sound presets and the sound list rely on the files in `C:\Windows\Media`.

---

## Project layout

`Auto_Flow.ahk` is the entry point (includes, startup, hotkeys). The code lives in `lib\`:

| File | Contents |
|---|---|
| `State.ahk` | All mutable state, grouped in small classes |
| `Helpers.ahk` | Pure helper functions (unit-tested) |
| `Actions.ahk` | The action registry: every action type is defined there |
| `Handlers.ahk` | What each action does at run time |
| `Engine.ahk` | Start / pause / stop and the run loop |
| `Document.ahk` | Editing the action list, undo / redo, drag & drop |
| `Profile.ahk` | Saving and loading profiles |
| `MainGui.ahk` | The main window |
| `EditDialog.ahk` | The "Edit Action" dialog |
| `Picker.ahk` | Position capture and color picker |
| `Recorder.ahk` | Macro recorder |
| `Overlay.ahk` | OSD, toast notifications, sounds |

### Adding an action

1. Add one `A.Define({ ... })` block in `RegisterActions()` in `lib\Actions.ahk` (id, icon, presets, hint, `validate`, `display`, `run`).
2. If it needs more than a one-liner, put the handler function in `lib\Handlers.ahk` and call it from `run`.
3. Use `RunWarn()` in the handler to skip a step that cannot be carried out.
4. Add the id to the count check and any new pure logic to `tests\RunTests.ahk`.
5. Nothing else changes: the dropdown, list display, edit dialog and profile format pick the definition up automatically.

## Tests

The GUI-free parts (helpers, registry, validation, profile format, variable and jump handlers, interruptible sleep) have unit tests:

```bat
AutoHotkey64.exe /ErrorStdOut tests\RunTests.ahk
```

The script prints one line per failed check and a summary. The exit code is the number of failed checks (`0` = all passed).

A GitHub Actions workflow in `.github/workflows/tests.yml` validates the main script and runs the tests on Windows.

`tests\GuiSmoke.ahk` is a manual end-to-end check that is not part of CI. It opens the real window and drives it for about 20 seconds: every action type, editing, complete runs (loop, stop, pause, speed), capture, color picker and recorder. It moves the mouse, so leave the PC alone while it runs.

## License

[MIT](LICENSE)
