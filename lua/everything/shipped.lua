-- What the program begins with, as data, and the only place where any of it is said: what people can do and what that is called, by which keys and movements, where it is in the marking menu, and
-- what is around a thing. All of it a person can have otherwise: what they have changed is kept beside it and lies over it.
local bindings = require("ui.bindings")

local M = {}

-- What people do by hand, by the action's id: that of a function of an interface is its name, and the others are the program's and the Ways'. What isn't here is for programs, and nobody sees it.
--   label: what it's called. begins_with: the field of the thing that a text to be typed begins as. asks: what it is that is to be typed. only_chosen: by a key it's only for what is
--   chosen in something, and never for all of that. is_here: by a key it's about the window, whatever is chosen in it. of_interface: it's a function of the interfaces, as they have it
--: Person = { label = String, begins_with = Optional(String), asks = Optional(String), only_chosen = Optional(Boolean), is_here = Optional(Boolean), of_interface = Optional(Boolean) }
M.people = {
	open = { label = "Open", only_chosen = true },
	rename = { label = "Rename", begins_with = "name", asks = "New name", of_interface = true },
	move_to = { label = "Move to…", of_interface = true },
	add_folder = { label = "New folder", asks = "Name of the new folder", of_interface = true },
	remove = { label = "Remove", only_chosen = true },
	copy = { label = "Copy" },
	take = { label = "Take", only_chosen = true },
	put = { label = "Put here", is_here = true },
	undo = { label = "Undo", is_here = true },
	redo = { label = "Redo", is_here = true },
	find = { label = "Find", is_here = true },
	close = { label = "Put away", is_here = true },
	crop = { label = "Crop" },
	show_all = { label = "Show all of it" },
	larger = { label = "Larger", is_here = true },
	smaller = { label = "Smaller", is_here = true },
}
--: is(M.people, Map(String, Person))

-- scope: "thing": a window with a thing; "menu" and "palette": while that is open. pointer: "right:down": that button goes down; "handle", "name", "part": those controls beside a thing, with ":click"
-- or ":drag"; "thing:drag": what is under the pointer is pulled away. A Way's page and its lists have the keys of their own kind (ARIA) besides.
M.bindings = {
	{ id = "cancel", scope = "thing", keys = { "escape" }, in_text = true },
	{ id = "menu", scope = "thing", keys = { "menu", "shift+f10" }, pointer = { "right:down", "handle:click" }, in_text = true },
	{ id = "carry", scope = "thing", pointer = { "handle:drag", "thing:drag" } },
	{ id = "change part", scope = "thing", pointer = { "part:drag" } },
	{ id = "find", scope = "thing", keys = { "ctrl+k", "ctrl+space" }, in_text = true },
	{ id = "open", scope = "thing", keys = { "enter" } },
	{ id = "rename", scope = "thing", keys = { "f2" }, pointer = { "name:click" }, in_text = true },
	{ id = "remove", scope = "thing", keys = { "delete" } },
	{ id = "add_folder", scope = "thing", keys = { "ctrl+shift+n" } },
	{ id = "take", scope = "thing", keys = { "ctrl+x" } },
	{ id = "copy", scope = "thing", keys = { "ctrl+c" } },
	{ id = "put", scope = "thing", keys = { "ctrl+v" } },
	{ id = "put beside", scope = "thing", keys = { "ctrl+v" }, in_text = true },
	{ id = "undo", scope = "thing", keys = { "ctrl+z" } },
	{ id = "redo", scope = "thing", keys = { "ctrl+shift+z", "ctrl+y" } },
	{ id = "close", scope = "thing", keys = { "ctrl+w" }, in_text = true },
	{ id = "larger", scope = "thing", keys = { "ctrl+=", "ctrl++", "ctrl+shift+=" }, in_text = true },
	{ id = "smaller", scope = "thing", keys = { "ctrl+-" }, in_text = true },
	{ id = "menu 1", scope = "menu", keys = { "up" } },
	{ id = "menu 3", scope = "menu", keys = { "right" } },
	{ id = "menu 5", scope = "menu", keys = { "down" } },
	{ id = "menu 7", scope = "menu", keys = { "left" } },
	{ id = "menu next", scope = "menu", keys = { "tab" } },
	{ id = "menu before", scope = "menu", keys = { "shift+tab" } },
	{ id = "menu run", scope = "menu", keys = { "enter", "space" } },
	{ id = "menu close", scope = "menu", keys = { "escape", "menu" } },
	{ id = "palette next", scope = "palette", keys = { "down" }, in_text = true },
	{ id = "palette before", scope = "palette", keys = { "up" }, in_text = true },
	{ id = "palette run", scope = "palette", keys = { "enter" }, in_text = true },
	{ id = "palette close", scope = "palette", keys = { "escape", "ctrl+w", "ctrl+k" }, in_text = true },
	{ id = "put beside", scope = "palette", keys = { "ctrl+v" }, in_text = true },
}
--: is(M.bindings, List(bindings.Binding))

-- Where actions are in the marking menu until use or the person says otherwise: 1 is up, then clockwise. By what shows the thing; "" for all others.
M.slots = {
	[""] = { "take", "rename", "redo", "close", "put", "remove", "undo", "find" },
	thing = { "take", "rename", "redo", "open", "put", "remove", "undo", "find" },
	folder = { "add_folder", "rename", "redo", "close", "put", "remove", "undo", "find" },
	picture = { "take", "rename", "show_all", "close", "crop", "remove", "undo", "find" },
}
--: is(M.slots, Map(String, List(String)))

-- What is around a thing, by the name of one of everything.around: nothing.
M.around = "nothing"

return M
