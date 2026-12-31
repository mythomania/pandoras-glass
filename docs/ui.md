# The UI layer

`lua/ui/` is a retained UI library: a program describes what to show, and the layer does layout, drawing, input, focus and accessibility.

Normally a program describes its UI with `ui.page_description` (buttons, tables, headings) and styles it with `ui.style_sheets`. This works in windows and web pages and is documented in web.md. In a window, `ui.window_renderer` converts it to the elements of `ui.elements`, which this document is about.
Use elements directly only for something `ui.page_description` can't express, such as a terminal; this works only in windows.

## Elements

| Kind | |
|---|---|
| `text` | text with line wrapping, optionally editable |
| `drawing` | a function that draws into a `draw.display_list` for a given size |
| `group` | children and a layout manager, such as `layout_functions.create_row_layout()` |
| `view` | a scrolling window onto a list of any length; only visible items are created |
| `part` | a component: a function that returns an element and only runs again when needed |

These are the only kinds, because only these need special treatment by the layer. Buttons, checkboxes and lists are behavior, given by the field `control`, which any element can have; icons and images are drawings.
Add a new kind only if a function that returns existing ones can't do it.

## Updates

Data objects report reads and writes, using `object_store/change_tracking.lua`:

```lua
function Songs:get(id)
	self.changes:read(id)
	return self.by_id[id]
end
-- wherever it's changed
self.changes:wrote(id)
```

The layer records what a part reads and runs it again when one of these keys is written. There is nothing to unsubscribe. Code that reads a lot, such as an index of all songs, asks for the keys changed `since(version)` instead.

A part also runs again if `argument` or the function itself has changed. So create part and drawing functions once, outside of parts: a new function each time defeats the caching.

If an item isn't loaded yet, the source's `find_key_at(index)` returns `nil` and starts loading. The view shows a placeholder until the source reports the change.

## State and identity

If another view of the same data should show it too, it belongs to the data. Otherwise it belongs to the UI and is stored in `ui.persistent_state` under a name: scroll position, focus, selection, active item, half-typed text with its undo history.

- `ui_state:create_saved_state()` returns everything as plain data, `persistent_state.new(saved)` restores it. The program decides where to store it. Passwords are never included.
- A second presentation of the same view uses the same names and so shares the state. An independent view uses `ui_state:get_scoped_state("name")`.
- An element's identity is the path of the `key`s around it. Elements without a key don't count, so wrapping something in a group changes nothing. Keys must be unique among siblings.
- The focused item of a list stays alive when it's scrolled out of view. If the focused element disappears, the focus returns to where it came from, or to the nearest focusable ancestor.

Undo isn't part of the layer. Text fields undo typing; everything else is up to the program.

**Embedded UIs:** a part of a tree can have a `ui.persistent_state` of its own (`ui_state:create_nested_ui_context()`, `PartElement.nested_ui_context`), so that its paths, state, focus and timers are apart from those around it and stay valid when it's shown elsewhere. `pdog/embedded_viewer.lua` shows whole things that way.

## Layout

Layout takes one pass. A layout manager asks each child for its minimum and preferred width (`measure_intrinsic_widths`), measures it at a given width (`measure`) and positions it (`set_position`). Results are cached until something inside changes. There is no constraint solver, because the height of wrapped text isn't linear in its width.

- Lengths are logical pixels; text sizes include the user's text scale. Only text sizes scale, so don't give anything that contains text a fixed height.
- In right-to-left mode layouts are mirrored. Drawings have to do it themselves.

**Scrolling.** A view only stores an item and its offset, never a total height, so nothing visible moves when items elsewhere change size. The anchor is the focused or active item if it's visible, otherwise the first item whose top is visible. Consequences:

- The scroll bar shows positions by item count, so it moves unevenly if heights differ a lot.
- An item taller than the view is only anchored at its top. Show long content as many items.
- When scrolling by more than one view at once, heights are estimated, and scrolling back may end a few pixels off.

**Overlays.** A group with `overlay` is drawn over everything else but keeps its place in the tree for focus, keys and accessibility. Its `measure_and_place` function chooses the position and `on_outside_press` handles clicks outside. Unhandled keys don't leave an overlay, so Delete in a song's menu can't delete the song.
The context menu of a whole window opens in its own popup (`ui/menu_popup.lua`) and can be larger than the window. Other menus can't.

## Input

| | Receives it |
|---|---|
| press | the innermost pressable element, on release. Nobody, if the pointer has left it or the element has moved |
| drag | an element with `on_drag` immediately, if it isn't also pressable; otherwise after 4 px (10 px by finger) |
| wheel | the innermost view that can still scroll in that direction; it keeps receiving until a pause of 150 ms. Shift scrolls horizontally, Ctrl zooms a plane |
| context menu (right button, menu key, Shift+F10) | the innermost element with `open_context_menu` |
| keys | the input method, the focused element, then its ancestors up to the edge of a menu or dialog. Unhandled arrow and page keys scroll; Tab moves the focus |
| raw pointer and keys | elements with `on_pointer_input` and `should_capture_key`, such as a terminal, come first |

The UI is brought up to date before each event, so an event never acts on an outdated tree. A drag keeps calling the function it started with, even if the element is described again meanwhile.

**Painting a value.** A press on a control that holds a yes or no (a `control` with `set_checked`: every checkbox, and the entries of a chooser's group "any"), dragged on by 4 px, is a stroke. The pressed control gets the value a click would give it, and every control like it that the pointer then crosses is set to that value, not switched. The controls like it are those at the same place in a sibling of a keyed element around it: the other checkboxes of its group, or the same checkbox in the other rows of its list; the first one the pointer reaches settles which. The pointer needn't be on the control: its row counts. Escape puts everything back. `kept:stroke` tells the text fields where a stroke begins and ends, so that the edits it makes in a text are one undo step. Nothing else that can be painted has undo steps yet (a chooser's choices aren't undone at all), so nothing else is told. Controls showing "mixed" aren't painted, and neither are radio buttons or menu items. The view doesn't scroll when the pointer reaches its edge.

Commands and their keys are data (`ui/input_bindings.lua`): code refers to commands, never to keys. The key `character` stands for any that types one. A binding with `is_fallback` only applies to a key that neither what has the focus nor another binding has a use for.

**Not supported:** touch in windows (the window reports it, but the layer ignores it), pinch gestures on touchpads (`zwp_pointer_gestures_v1`), and selecting text across several elements.

## Controls

A behavior is a function that returns the record for `control`: role, name, state and event handlers. It doesn't draw. Behaviors follow the [ARIA Authoring Practices](https://www.w3.org/WAI/ARIA/apg/), and what desktops have in common where ARIA says nothing.

**Selected and active are different.** In lists, commands apply only to the selected items (`list_box:list_selected_keys()`). The active item is only where the keyboard continues. Mixing them up once made Delete remove an item that had just been deselected.

| Key in a list | |
|---|---|
| arrows, Home, End, Page Up, Page Down | move and select; with Ctrl only move; with Shift extend the selection |
| Space, Ctrl+Space, Shift+Space | select, toggle, extend to the active item |
| Ctrl+A, Escape | select all, select none |
| letters | go to the next item that starts with them; 1 s of pause starts over |
| Enter | open the selected items |

**Submenus** open after 250 ms of hovering or by click. A click never closes them, because it may come just after the hover opened them; a tap does. While the pointer moves towards an open submenu, it stays open even if the pointer crosses other items. Escape closes only the submenu.

The double click limit is 400 ms and 8 px. These times are constants and don't follow the desktop's settings.

Searching with Ctrl+F (`ui/search.lua`) covers documents and every editable text of several lines. In texts, Ctrl+H also replaces and Ctrl+G goes to a line ("12" or "12:5"); `ui/field_search.lua` does the work. In web pages, Ctrl+F is left to the browser.

## Accessibility

`ui/accessibility_tree.lua` derives an accessibility tree from the same description, and `ui/atspi.lua` provides it over AT-SPI. It's built only when a screen reader asks, so it costs nothing otherwise. It includes list items that aren't visible: item 50,000 can be read, selected and scrolled to.

A list whose items contain several cells must be a table (`list_box:get_grid_control()`, `list_box:get_row_control(key)`), since a list box option can't contain controls. Drawings say nothing by themselves, so give them a name, or a text alternative for charts. Tested with libatspi and with Orca's log; braille and Orca's own keys are untested.

## Performance

With 100,000 songs in a window of 900×1200 pixels, including drawing: selecting takes 0.2 ms, scrolling 1.3 ms (95% below 3.4 ms), the first two frames 39 ms. Selecting all or searching takes 10 to 20 ms, which is longer than a frame at 120 Hz. Nothing runs while nothing happens.

- Every element is visited in each frame: about 5 ms for 24,000 elements, even without changes. Put long content in a view.
- **The garbage collector** causes the longest frames, so avoid allocating per frame. A laid-out short text costs about 15 KB, and dragging a scroll bar about 2 MB per frame. A higher `setstepmul` shortened the longest frames but made scrolling slower and took more memory, so it's left at the default.

## Testing

`ui/test_window.lua` runs a UI without a window and is used like a user would: `test_window:press_element("button", "Undo")`. After each step it checks whether the UI shows the current state. This finds mistakes the type checker can't: a missing `changes:read`, a duplicate key, a function created inside a part.

## Modules

| | |
|---|---|
| `page_description`, `style_sheets`, `layout_styles`, `window_renderer`, `window_styles`, `markup`, `style_sheet_css`, `page` | shared descriptions for windows and pages (web.md) |
| `elements`, `control`, `layout_functions`, `element_tree`, `input` | elements, controls' types, layout functions, updating and drawing, events |
| `behaviors`, `list`, `menu`, `select`, `radios`, `grid`, `zoomable_plane`, `type_ahead` | controls |
| `input_bindings`, `palette`, `marking_menu` | commands and keys, command palette, marking menus |
| `attached_popup`, `adjacent_controls`, `window_border`, `menu_popup` | popups attached to a window, controls next to it, window edges, window menus |
| `persistent_state`, `choice`, `text_field`, `scroll_position`, `interaction_state` | UI state |
| `accessibility_tree`, `atspi` | accessibility |
| `window`, `user_preferences` | windows; text scale, direction and fonts |
