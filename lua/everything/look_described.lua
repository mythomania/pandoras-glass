-- The allowed content of look.json, with a description of each setting (data.description).
--
--   look_described(ids) -> its type. ids: the ids of the Ways, which can each have their own look
local arranging = require("everything.arranging")
local descriptions = require("data.description")
local languages = require("data.languages")
local types = require("net.types")

--: local Type = types.Type

local function field(name, type_, about)
	--: is(name, String); is(type_, Type); is(about, Optional(String))
	return { name = name, type = type_, is_required = false, about = about }
end
--: is_function(field, { String, Type, Optional(String) }, { types.Field })
local function number(least, most)
	--: is(least, Number); is(most, Number)
	return { is = "number", is_whole = false, least = least, most = most }
end
--: is_function(number, { Number, Number }, { Type })
local function record(fields)
	--: is(fields, List(types.Field))
	return { is = "record", fields = fields }
end
--: is_function(record, { List(types.Field) }, { Type })

return function(ids)
	--: is(ids, List(String))
	local color, part, ratio, size = { is = "text", format = "color", pattern = descriptions.SIX_DIGITS }, number(0, 1), number(1, 21), number(0, 4)
	--: is(color, Type)
	local orders = {} --: is(orders, List(String))
	for i, one in ipairs(arranging.orders) do orders[i] = one.id end
	local parts = {} --: is(parts, List(String))
	for i, one in ipairs(arranging.parts) do parts[i] = one.id end
	local partial = record({
		field("letters", number(0.5, 4), "Text size, relative to normal."),
		field("space", size, "Spacing, relative to normal."),
		field("round", size, "Roundness of corners, relative to normal. 0: square."),
		field("outline", size, "Width of the outline around text, relative to normal. 0: none."),
		field("opacity", { is = "either", types = { part, record({
			field("window", part, "Opacity of windows."),
			field("finder", part, "Opacity of the search window."),
			field("menu", part, "Opacity of menus."),
			field("marking", part, "Opacity of the marking menu and of the panels for sorting and filtering. Not set: as menus, but at least 0.9, because they are over the text of the window."),
			field("small", part, "Opacity of text previews in folders. Not set: as the window."),
			field("line", part, "Opacity of lines and borders."),
		}) } }, "0: fully transparent, 1: opaque. Open it to set windows and menus separately."),
		field("blur", { is = "boolean" }, "Blur what is behind windows, where the desktop supports it."),
		field("through", { is = "boolean" }, "Clicks on empty space go to what is behind the window."),
		field("sort", record({
			field("by", { is = "text", choices = orders }, "What folders are sorted by."),
			field("direction", { is = "text", choices = { "ascending", "descending" } }, nil),
			field("names", { is = "text", choices = { "natural", "plain" } }, "natural: 2 before 10. plain: 10 before 2."),
			field("folders", { is = "text", choices = { "mixed", "first" } }, "Whether folders come before files."),
		}), "How folders are sorted."),
		field("filter", record({
			field("text", { is = "text" }, "Words in the name."),
			field("kinds", { is = "text" }, "Types of files, separated by spaces, such as \"image video\"."),
			field("modified", { is = "text", choices = arranging.TIME_IDS }, "Date modified."),
			field("size", { is = "text", choices = arranging.SIZE_IDS }, "File size."),
		}), "What folders show at first."),
		field("help", record({
			field("problems", { is = "boolean" }, "Mark errors in the text."),
			field("completion", { is = "boolean" }, "Show suggestions while typing."),
			field("explanations", { is = "boolean" }, "Explain what is under the pointer."),
		}), "Help while editing text."),
		field("editor", record({
			field("line_numbers", { is = "boolean" }, "Not set: in code."),
			field("wrap", { is = "boolean" }, "Wrap long lines at the edge of the window. Not set: yes."),
			field("indent_guides", { is = "boolean" }, "Lines that show the indentation. Not set: in code."),
			field("whitespace", { is = "boolean" }, "Show spaces and tabs. Not set: no."),
			field("same_word", { is = "boolean" }, "Highlight other places with the selected text. Not set: yes."),
			field("position", { is = "boolean" }, "Show line, column and the size of the selection below the window, beside its name. Not set: in code."),
			field("position_always", { is = "boolean" }, "Show them all the time, and not only while the pointer is over the window. Not set: no."),
		}), "Text and code."),
		field("controls", record({
			field("name", { is = "boolean" }, "The name. Messages and questions are always shown."),
			field("handle", { is = "boolean" }, "The handle for moving the window."),
			field("copy_path", { is = "boolean" }, "The button that copies the path."),
			field("info", { is = "boolean" }, "The button that shows the metadata."),
			field("actions", { is = "boolean" }, "Buttons for the most used actions."),
			field("more", { is = "boolean" }, "The menu with all actions."),
			field("tools", { is = "boolean" }, "The tools while editing, and “Done editing”."),
			field("changes", { is = "boolean" }, "“Save”, “Save a copy” and “Discard changes” while there are unsaved changes."),
			field("player", { is = "boolean" }, "The controls for playing."),
			field("speed", { is = "boolean" }, "The playback speed."),
			field("sound_track", { is = "boolean" }, "The audio track."),
			field("subtitles", { is = "boolean" }, "The subtitles."),
			field("filter", { is = "boolean" }, "The filter of folders."),
			field("filter_rows", { is = "boolean" }, "The filter of tables."),
			field("sort", { is = "boolean" }, "The order of folders and tables."),
			field("layout", { is = "boolean" }, "Tiles or list."),
		}), "What is shown beside windows. What is hidden can still be done with the marking menu, by key and in the search window."),
		field("crop", record({
			field("outside", part, "How much what is cropped off is covered with the color “mask”. 0: not at all."),
			field("outline", size, "Width of the line around what is kept, relative to normal. 0: none."),
		}), "Cropping pictures."),
		field("layout", record({
			field("as", { is = "text", choices = { "tiles", "list" } }, "Whether folders are shown as tiles or as a list."),
			field("tiles", { is = "text" }, "What is below the names of the tiles, separated by spaces: " .. table.concat(parts, ", ") .. "."),
			field("list", { is = "text" }, "The columns of the list, separated by spaces: the same."),
		}), "How folders are laid out."),
		field("behind", { is = "text", choices = { "nothing", "color", "checkerboard" } }, "What is behind transparent pictures."),
		field("colors", record({
			field("paper", color, "Background."),
			field("ink", color, "Text."),
			field("pale", color, "Less important text."),
			field("line", color, "Lines and borders."),
			field("accent", color, "Selection and focus."),
			field("mask", color, "What is cropped off."),
		}), "Colors such as #1d2127."),
		field("contrast", record({
			field("plain", ratio, "Text gets an outline below this contrast."),
			field("blurred", ratio, "The same, where the background is blurred."),
		}), "When text gets an outline to stay readable."),
	})
	local of_types = {} --: is(of_types, List(types.Field))
	for i, id in ipairs(ids) do of_types[i] = field(id, partial, nil) end
	local views = {} --: is(views, List(types.Field))
	for i, one in ipairs(languages.formats) do views[i] = field(one.id, { is = "text", choices = { "tree", "text" } }, one.label .. " files. Not set: as a tree, or as text if the file is so large that the tree is slow.") end
	for _, id in ipairs({ "csv", "tsv" }) do views[#views + 1] = field(id, { is = "text", choices = { "table", "text" } }, id:upper() .. " files. Not set: as a table.") end
	local formats = {} --: is(formats, List(types.Field))
	for i, one in ipairs(languages.formats) do formats[i] = field(one.id, { is = "boolean" }, "Use schemas for " .. one.label .. " files.") end
	return record({
		field("as", { is = "text", choices = { "dark", "light" } }, "Theme. Not set: as the system."),
		field("all", partial, "Everywhere."),
		field("light", partial, "Only with the light theme."),
		field("dark", partial, "Only with the dark theme."),
		field("types", { is = "record", fields = of_types, others = partial }, "By type of file."),
		field("things", { is = "record", fields = {}, others = partial }, "By file or folder, with its path as the name."),
		field("views", record(views), "How data files open, by format."),
		field("schemas", record({
			field("on", { is = "boolean" }, "Use schemas, which say what can be in a data file."),
			field("formats", record(formats), "By format."),
			field("files", { is = "record", fields = {}, others = { is = "text" } }, "Name or pattern such as *.app.json, and the address or path of its schema, or none."),
			field("sites", { is = "record", fields = {}, others = { is = "boolean" } }, "Sites from which schemas are always downloaded without asking."),
		}), "Schemas of data files."),
	})
end
