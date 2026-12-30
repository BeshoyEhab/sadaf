# New widget editor ("Arrange widgets")

Why: dragging was slow and unreliable. One drag of the clock rebuilt 42 widgets, remade 52 outlines and read all
positions 118 times. A widget moved towards the end landed one place too far. A drop on the desktop made a window by accident.

## How it works now
1. **Nothing is rebuilt.** A host keeps its widgets by instance (`WidgetHostCore.widgetFor`) and hands them to the frame
   that shows them. During a drag the layout does not change at all: frames only get a shift (`WidgetFrame.shiftX/Y`).
2. **The real widget follows the mouse** (a live picture of it), the others slide aside, and it glides into its place on
   release. Only then the layout is written, once.
3. **It lands only in the bar or an existing panel or window.** Elsewhere it slides back. Its card makes an own window
   or panel on purpose.
4. **One panel** lists what is in use and what can be added, with undo, redo, reset and Done. Dropping onto it removes.
5. **Card and keys:** settings, size, move, remove; arrow keys, Delete, Tab, Ctrl+Z, Escape.

## Parts
| Part | Where |
|---|---|
| Places, shifts and steps, without QML | `LayoutDrop.js`, `tests/layout_edit_math_test.js` |
| Keeping widgets | `WidgetHostCore.qml`, `WidgetFrame.qml` |
| Session | `LayoutEditor.qml` |
| Drawing and mouse | `LayoutEditorCanvas.qml`, `LayoutEditorPanel.qml`, `LayoutWidgetCard.qml` |
| A real mouse in the whole shell | `tests/shell_start_test.sh`, "arranging widgets with the mouse" |

`LayoutDrop.arrange` knows nothing about the bar, so D11 can use it for cards in panels.
