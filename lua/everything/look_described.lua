-- The allowed content of look.json, with a description of each setting (data.description).
--
--   look_described(ids, cards) -> its type. ids: the ids of the Ways, which can each have their own look. cards: the PCI ids of the graphics cards
local arranging = require("everything.arranging")
local descriptions = require("data.description")
local effects = require("backdrop.effects")
local filling = require("ui.filling")
local languages = require("data.languages")
local notations = require("colors.notation")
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

local MODES = "fit: all of it is visible. cover: without empty space, so some of it can be cut off. stretch: to the shape of the window. center: at its original size. tile: repeated. mirrored_tile: repeated, with every second one mirrored. "
	.. "nine_patch: the corners stay as they are and the rest is stretched. tiled_nine_patch: the rest is repeated."
local INSETS = "Width of the edges of a nine-patch, in pixels of the picture: one number, or top, right, bottom and left. Not set: as the marks in a .9.png file say, or a third."

return function(ids, cards)
	--: is(ids, List(String)); is(cards, List(String))
	local color, part, ratio, size = { is = "text", format = "color", pattern = descriptions.SIX_DIGITS }, number(0, 1), number(1, 21), number(0, 4)
	--: is(color, Type)
	local orders = {} --: is(orders, List(String))
	for i, one in ipairs(arranging.orders) do orders[i] = one.id end
	local parts = {} --: is(parts, List(String))
	for i, one in ipairs(arranging.parts) do parts[i] = one.id end
	local function font(format)
		--: is(format, String)
		local one = { is = "text", format = format } --: is(one, Type)
		return record({
			field("family", one, "Name of an installed font, sans-serif, serif or monospace for the system's default, or the path of a font file."),
			field("fallback", { is = "list", of = one }, "Fonts for characters that the font doesn't have, in this order. The system's order comes after them."),
			field("size", number(0.5, 4), "Size of this font, relative to normal, for fonts that look small or large."),
			field("weight", number(1, 1000), "400: regular, 700: bold."),
			field("features", { is = "record", fields = {}, others = number(0, 65535) }, "OpenType features by their four letters, such as ss01 or liga. 1: on, 0: off."),
			field("axes", { is = "record", fields = {}, others = number(-32768, 32767) }, "Axes of variable fonts by their four letters, such as opsz."),
		})
	end
	--: is_function(font, { String }, { Type })
	local kinds, methods, values, by_name = {}, {}, {}, {} --: is(kinds, List(String)); is(methods, List(String)); is(values, List(types.Field)); is(by_name, Map(String, Number))
	for i, kind in ipairs(effects.KINDS) do
		kinds[i] = kind.id
		for _, one in ipairs(kind.methods or {}) do methods[#methods + 1] = one end
		for _, one in ipairs(kind.values) do
			local at = by_name[one.name]
			local before = at and values[at]
			local old = before and before.type
			if before and old and old.is == "number" then
				-- Several kinds have a value of this name.
				before.type = { is = "number", is_whole = one.is_whole, least = math.min(old.least or one.least, one.least), most = math.max(old.most or one.most, one.most) }
				before.about = "Strength of noise and lenses. Not set: the usual one of the effect."
			else
				values[#values + 1] = field(one.name, { is = "number", is_whole = one.is_whole, least = one.least, most = one.most }, one.about)
				by_name[one.name] = #values
			end
		end
	end
	local effect = { field("kind", { is = "text", choices = kinds }, "Type of effect."), field("method", { is = "text", choices = methods }, "Blur: how it's calculated. gaussian: smooth. dual: faster for a large radius.") }
	for _, one in ipairs(values) do effect[#effect + 1] = one end
	local list = { is = "list", of = record(effect) } --: is(list, Type)
	local pixels = { is = "number", is_whole = true, least = 0, most = 65535 } --: is(pixels, Type)
	local mode, insets = { is = "text", choices = filling.MODES }, { is = "either", types = { pixels, { is = "list", of = pixels, least = 4, most = 4 } } } --: is(mode, Type); is(insets, Type)
	local partial = record({
		field("font", font("font"), "Font of text."),
		field("code_font", font("code font"), "Font of code. It doesn't have to be fixed-width."),
		field("letters", number(0.5, 4), "Text size, relative to normal."),
		field("space", size, "Spacing, relative to normal."),
		field("round", size, "Roundness of corners, relative to normal. 0: square."),
		field("outline", size, "Width of the outline around text, relative to normal. 0: none."),
		field("opacity", { is = "either", types = { part, record({
			field("window", part, "Opacity of windows."),
			field("finder", part, "Opacity of the search window."),
			field("menu", part, "Opacity of menus."),
			field("marking", part, "Opacity of the marking menu. Not set: as menus, but at least 0.9, because it is over the text of the window."),
			field("panel", part, "Opacity of panels, such as for sorting and filtering, and of suggestions while typing. Not set: as the marking menu."),
			field("small", part, "Opacity of text previews in folders. Not set: as the window."),
			field("line", part, "Opacity of lines and borders."),
		}) } }, "0: fully transparent, 1: opaque. Open it to set windows and menus separately."),
		field("backdrop", { is = "either", types = { list, record({
			field("window", list, "Behind windows."),
			field("finder", list, "Behind the search window."),
			field("menu", list, "Behind menus and controls."),
			field("marking", list, "Behind the marking menu. Not set: as menus."),
			field("panel", list, "Behind panels. Not set: as the marking menu."),
		}) } }, "Effects on what is behind translucent windows and menus, such as blur, applied in order."),
		field("blur", { is = "boolean" }, "Blur what is behind windows and menus. For more control, use backdrop."),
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
			field("changed_lines", { is = "boolean" }, "Mark lines that changed since the last commit of the Git repository. Not set: yes."),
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
		field("model", record({
			field("light", { is = "number", is_whole = false, least = 0, most = 10 }, "How strong the light is. 1: as usual, 0: none."),
			field("around", { is = "number", is_whole = false, least = 0, most = 10 }, "How strong the light from all around is. 1: as usual."),
			field("light_side", { is = "number", is_whole = false, least = -180, most = 180 }, "Where the light comes from, in degrees to the right of the front of the scene (its +z axis), seen from above. Negative: from the left."),
			field("light_height", { is = "number", is_whole = false, least = -90, most = 90 }, "How high the light stands, in degrees above the ground."),
			field("field", { is = "number", is_whole = false, least = 1, most = 170 }, "Angle of view of the free camera, in degrees."),
			field("file_camera", { is = "boolean" }, "Open a model at the first camera of its file."),
			field("smooth", { is = "number", is_whole = true, least = 1, most = 3 }, "How smooth edges are. 1: as they are drawn. 2: as usual. 3: smoothest, and slowest."),
		}), "3D models."),
		field("layout", record({
			field("as", { is = "text", choices = { "tiles", "list" } }, "Whether folders are shown as tiles or as a list."),
			field("tiles", { is = "text" }, "What is below the names of the tiles, separated by spaces: " .. table.concat(parts, ", ") .. "."),
			field("list", { is = "text" }, "The columns of the list, separated by spaces: the same."),
		}), "How folders are laid out."),
		field("picture", record({
			field("mode", mode, "How a picture fills its window. " .. MODES),
			field("insets", insets, INSETS),
		}), "Pictures."),
		field("behind", { is = "either", types = { { is = "text", choices = { "nothing", "color", "checkerboard" } }, record({
			{ name = "file", type = { is = "text" }, is_required = true, about = "Path of the picture." },
			field("mode", mode, "How it fills the window. Not set: cover. " .. MODES),
			field("scale", { is = "number", is_whole = false, least = 1 / 64, most = 32 }, "Size in the modes that don't fit it to the window. 1: its original size."),
			field("insets", insets, INSETS),
		}) } }, "What is behind transparent pictures: nothing, color, checkerboard, or another picture."),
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
	of_types[#of_types + 1] = field("interface", partial, "Search, menus and dialogs. Toolbars only take the fonts.")
	local views = {} --: is(views, List(types.Field))
	for i, one in ipairs(languages.formats) do views[i] = field(one.id, { is = "text", choices = { "tree", "text" } }, one.label .. " files. Not set: as a tree, or as text if the file is so large that the tree is slow.") end
	for _, id in ipairs({ "csv", "tsv" }) do views[#views + 1] = field(id, { is = "text", choices = { "table", "text" } }, id:upper() .. " files. Not set: as a table.") end
	local formats = {} --: is(formats, List(types.Field))
	for i, one in ipairs(languages.formats) do formats[i] = field(one.id, { is = "boolean" }, "Use schemas for " .. one.label .. " files.") end
	local graphics = { "none", "auto" }
	--: is(graphics, List(String))
	for _, id in ipairs(cards) do graphics[#graphics + 1] = id end
	local written, shown = {}, {} --: is(written, List(String)); is(shown, List(String))
	for i, one in ipairs(notations.all) do written[i], shown[i] = one.id, one.id .. ": " .. one.label end
	return record({
		field("graphics_card", { is = "text", choices = graphics }, "Graphics card that draws windows. none: the processor draws them. auto: the card that the desktop uses. Or the PCI ID of a card."),
		field("color_notation", { is = "text", choices = written }, "How picked colors are written: " .. table.concat(shown, ", ") .. "."),
		field("model_limits", record({
			field("memory_mb", { is = "number", is_whole = false, least = 16, most = 16384 }, "Memory, in MB, that the process may take that reads a 3D model. Usually 512."),
			field("read_seconds", { is = "number", is_whole = false, least = 1, most = 3600 }, "How long reading a 3D model may take. Usually 20."),
			field("geometry_mb", { is = "number", is_whole = false, least = 1, most = 16384 }, "The most geometry of a 3D model, in MB, that is drawn. Usually 256."),
			field("draw_seconds", { is = "number", is_whole = false, least = 1, most = 600 }, "How long one picture of a 3D model may take before it's given up. Usually 10."),
			field("texture_side", { is = "number", is_whole = true, least = 1, most = 8192 }, "The most pixels along the longer side of a picture on a 3D model. A larger one is shown less sharp. Usually 2048."),
			field("textures_mb", { is = "number", is_whole = false, least = 1, most = 16384 }, "The most that all pictures on a 3D model take, in MB. Above it the largest are shown less sharp. Usually 256."),
		}), "Limits for 3D models."),
		field("preview_drops_mb", { is = "number", is_whole = false, least = 0, most = 512 }, "Largest picture, in MB, that is previewed in a folder while it's dragged from another application. 0: never."),
		field("jpeg_quality", { is = "number", is_whole = true, least = 1, most = 100 }, "Quality of an edited JPEG picture that has to be encoded again as a whole, as when its left or top edge was cropped. 100: best, and largest. Not set: as the file was."),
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
