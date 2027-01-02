# The UI layer

`lua/ui/` is a retained UI library: a program describes what to show, and the layer does layout, drawing, input, focus and accessibility.

Programs normally describe their UI with `ui.page_description` (buttons, tables, headings) and style it with `ui.style_sheets`. That works in windows and in web pages (web.md). In a window,
`ui.window_renderer` converts it to the elements of `ui.elements`, which this document is about. Use elements directly only for what `ui.page_description` can't express, such as a terminal. Such a
UI works only in windows.

## Elements

There are four kinds, `text`, `drawing`, `group` and `view` (a scrolling list of any length, which creates only the visible items), and parts, whose elements are created on demand. Only these need
special treatment by the layer. Buttons, checkboxes and lists are behavior, set in the field `control` of any element, and icons and images are drawings. Add a kind only if a function that returns
existing ones can't do it.

## Updates

Data objects report reads and writes with `object_store/change_tracking.lua` (`record_read`, `record_change`). The layer tracks what a part reads and runs it again when that changes; there is nothing
to unsubscribe. Code that reads a lot, such as an index, asks with `list_changed_keys_since(version)` instead.

A part also runs again if its argument or its function is another one. So create part and drawing functions once, outside of parts: a new function each time defeats the caching.

## State and identity

State that another view of the same data should show too belongs to the data. The rest (scroll position, focus, selection, unfinished input with its undo history) is stored in `ui.persistent_state`
under a name, and the program decides where to save it.

- An element's identity is the path of `key`s around it. Elements without a key don't count, so wrapping something in a group changes nothing. Keys must be unique among siblings.
- Two presentations that use the same names share state. For an independent view, use `get_scoped_state`.
- A part can have a `persistent_state` of its own (`create_nested_ui_context`), for a UI embedded in another one, so that its paths, focus and timers stay valid wherever it's shown.
- Text fields undo typing. All other undo is the program's.

## Layout

Layout takes one pass, with no constraint solver, because the height of wrapped text isn't linear in its width.

Lengths in elements are logical pixels. The user's text scale applies to text (and to `em` in style sheets), so don't give anything that contains text a fixed height. In right-to-left mode layouts are
mirrored, but drawings have to mirror themselves.

**Scrolling.** A view stores an item and its offset, never a total height, so nothing visible moves when items elsewhere change size. The item that stays in place is the active one if it's fully
visible, otherwise the focused one, otherwise the first whose top is visible. Consequences:

- The scroll bar's positions go by item count, so it moves unevenly if heights differ a lot.
- An item taller than the view is only held at its top. Show long content as many items.
- When scrolling by more than a view at once, heights are estimated, and scrolling back may end a few pixels off.

**Overlays.** A group with `overlay` is drawn over everything else but keeps its place in the tree for focus, keys and accessibility. If it's modal or has `on_outside_press`, nothing outside gets
pointer events, and keys that nothing inside handles don't reach the elements around it, so Delete in a song's menu can't delete the song. The context menu of a whole window opens in its own popup
(`ui/menu_popup.lua`) and can be larger than the window; other menus of `ui.menu` can't.

## Input

The UI is brought up to date before each event, so an event never acts on an outdated tree. A drag keeps calling the function it started with, even if the element is described again meanwhile.

Commands and their keys are data (`ui/input_bindings.lua`): code refers to commands, never to keys.

**Painting a value.** Pressing a checkbox (or another yes or no control) and dragging sets every similar control that the pointer crosses to the value the press gave the first one. Escape restores
them all. `set_stroke_phase` tells text fields where the stroke begins and ends, so the edits it makes in a text are one undo step. Nothing else that can be painted has undo steps (a chooser's choices
aren't undone at all). The view doesn't scroll when the pointer reaches its edge.

**Not supported in windows:** touch gestures (`ui.window` doesn't ask for touch events; Windows turns touches into pointer events, under Wayland none arrive), pinch on touchpads
(`zwp_pointer_gestures_v1`), and selecting text across several elements.

## Controls

A behavior is a function that returns the record for `control`: role, name, state and event handlers. It doesn't draw. Behaviors follow the
[ARIA Authoring Practices](https://www.w3.org/WAI/ARIA/apg/), and what desktops have in common where ARIA says nothing.

**Selected and active are different.** In lists, commands apply only to the selected items (`list_selected_keys`). The active item is only where the keyboard continues. Mixing them up once made Delete
remove an item that had just been deselected.

A mouse click never closes a submenu, because hovering may have opened it just before. The double click time and other such delays are constants and don't follow the desktop's settings.

## Accessibility

`ui/accessibility_tree.lua` derives an accessibility tree from the same elements, and `ui/atspi.lua` provides it over AT-SPI. It's built only when a screen reader asks. It includes list items that
aren't visible.

A list whose items contain several controls must be a grid (`get_grid_control`, `get_row_control`), since an ARIA list box option can't contain controls. Drawings say nothing by themselves, so give
them a name, or a text alternative for charts. Tried with libatspi and with Orca's log; braille and Orca's own keys are untested.

## Performance

With 100,000 songs in a window of 900×1200 pixels, including drawing: selecting took 0.2 ms, scrolling 1.3 ms (95% below 3.4 ms), the first two frames 39 ms. Selecting all or searching took 10 to
20 ms, longer than a frame at 120 Hz. Nothing runs while nothing happens.

- Every element is visited in each frame, about 5 ms for 24,000 elements even without changes. Put long content in a view.
- **The garbage collector** causes the longest frames, so avoid allocating per frame. A laid-out short text costs about 15 KB, and dragging a scroll bar about 2 MB per frame. A higher `setstepmul`
  shortened the longest frames but made scrolling slower and took more memory, so it's left at the default.

## Testing

`ui/test_window.lua` runs a UI without a window, used as a user would. After each step it checks that the UI shows the current state, which finds what the type checker can't: a missing
`record_read` or `record_change`, a duplicate key, a function created inside a part.
