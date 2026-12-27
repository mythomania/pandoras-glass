-- The allowed content of settings.toml, with a description of each setting (data.description).
--
--   settings_described.type(ids, cards, commands) -> its type. ids: the ids of the Ways, which can each have their own look. cards: the PCI ids of the graphics cards. commands: the ids that keys can be bound to
--   settings_described.holds(names) -> what counts where a setting isn't there, as data.description's, for those that everything.look doesn't know; nil: it isn't known
local descriptions = require("data.description")
local effects = require("backdrop.effects")
local indexed_folders = require("everything.indexed_folders")
local languages = require("data.languages")
local look_settings = require("everything.look_settings")
local notations = require("colors.notation")
local sharings = require("everything.sharing")
local types = require("net.types")

local M = {}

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

local BOOLEAN, TEXT = { is = "boolean" }, { is = "text" } --: is(BOOLEAN, Type); is(TEXT, Type)
local TEXTS = { is = "list", of = TEXT } --: is(TEXTS, Type)

-- Of one of everything.look_settings.
local function type_of(one)
	--: is(one, look_settings.Setting)
	local kind = one.kind
	if kind == "color" then return { is = "text", format = "color", pattern = descriptions.SIX_DIGITS } end
	if kind == "switch" or kind == "bit" then return BOOLEAN end
	if kind == "number" or kind == "whole" then return { is = "number", is_whole = kind == "whole", least = one.least, most = one.most } end
	if kind == "edges" then return { is = "list", of = { is = "number", is_whole = true, least = 0, most = look_settings.MOST_EDGE }, least = 4, most = 4 } end
	local text = #one.choices > 0 and { is = "text", choices = one.choices } or TEXT --: is(text, Type)
	if kind == "words" then return { is = "list", of = text } end
	return text
end
--: is_function(type_of, { look_settings.Setting }, { Type })

function M.type(ids, cards, commands)
	--: is(ids, List(String)); is(cards, List(String)); is(commands, List(String))
	local function font(format)
		--: is(format, String)
		local one = { is = "text", format = format } --: is(one, Type)
		return record({
			field("family", one, "Name of an installed font, sans-serif, serif or monospace for the system's default, or the path of a font file."),
			field("fallback_families", { is = "list", of = one }, "Fonts for characters that the font doesn't have, in this order. The system's order comes after them."),
			field("size_scale", number(0.5, 4), "Size of this font, relative to normal, for fonts that look small or large."),
			field("weight", number(1, 1000), "400: regular, 700: bold."),
			field("opentype_features", { is = "record", fields = {}, others = number(0, 65535) }, "OpenType features by their four letters, such as ss01 or liga. 1: on, 0: off."),
			field("variation_axes", { is = "record", fields = {}, others = number(-32768, 32767) }, "Axes of variable fonts by their four letters, such as opsz."),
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
	-- Sections in the order of look_settings, with what is in none of them between the fonts and those.
	local general, sections = {}, {} --: is(general, List(types.Field)); is(sections, List(types.Field))
	for _, one in ipairs(look_settings.SECTIONS) do
		local inside = {} --: is(inside, List(types.Field))
		if one.name == "backdrop_effects" then
			for _, surface in ipairs(effects.SURFACES) do inside[#inside + 1] = field(look_settings.SURFACES[surface] or surface, list, surface == "marking" and "Not set: as menus." or surface == "panel" and "Not set: as the marking menu." or nil) end
		end
		for _, setting in ipairs(look_settings.all) do if setting.section == one.name then inside[#inside + 1] = field(setting.name, type_of(setting), setting.about ~= "" and setting.about or nil) end end
		local type_ = one.name == "font" and font("font") or one.name == "code_font" and font("code font") or record(inside) --: is(type_, Type)
		sections[#sections + 1] = field(one.name, type_, one.about)
	end
	for _, setting in ipairs(look_settings.all) do if setting.section == "" then general[#general + 1] = field(setting.name, type_of(setting), setting.about) end end
	for i, one in ipairs(general) do table.insert(sections, 2 + i, one) end
	local partial = record(sections) --: is(partial, Type)
	local of_types = {} --: is(of_types, List(types.Field))
	for i, id in ipairs(ids) do of_types[i] = field(id, partial, nil) end
	of_types[#of_types + 1] = field("interface", partial, "Search, menus and dialogs. Toolbars only take the fonts.")
	local views = {} --: is(views, List(types.Field))
	for i, one in ipairs(languages.formats) do views[i] = field(one.id, { is = "text", choices = { "tree", "text" } }, one.label .. " files. Not set: as a tree, or as text if the file is so large that the tree is slow.") end
	local web_rule = record({
		field("scheme", { is = "text", choices = { "https", "http" } }, "https: only encrypted."),
		field("host", TEXT, "One host, such as img.example.org."),
		field("domain", TEXT, "A domain with all hosts below it, such as example.org."),
		field("path", TEXT, "The beginning of the path, up to a “/” or all of it, such as /badges."),
		field("kind", { is = "text", choices = { "picture", "schema" } }, "What is loaded."),
	})
	views[#views + 1] = field("markdown", { is = "text", choices = { "formatted", "text" } }, "Markdown files. Not set: formatted, or as text if the file is very large.")
	views[#views + 1] = field("board", { is = "text", choices = { "board", "text" } }, "Drawings of Excalidraw and JSON Canvas files. Not set: as a board.")
	for _, id in ipairs({ "csv", "tsv" }) do views[#views + 1] = field(id, { is = "text", choices = { "table", "text" } }, id:upper() .. " files. Not set: as a table.") end
	local formats = {} --: is(formats, List(types.Field))
	for i, one in ipairs(languages.formats) do formats[i] = field(one.id, { is = "boolean" }, "Use schemas for " .. one.label .. " files.") end
	local graphics = { "none", "auto" }
	--: is(graphics, List(String))
	for _, id in ipairs(cards) do graphics[#graphics + 1] = id end
	local written, shown = {}, {} --: is(written, List(String)); is(shown, List(String))
	for i, one in ipairs(notations.all) do written[i], shown[i] = one.id, one.id .. ": " .. one.label end
	local bindings_ = {} --: is(bindings_, List(types.Field))
	for i, id in ipairs(commands) do bindings_[i] = field(id, TEXTS, nil) end
	local function either_list(one)
		--: is(one, Type)
		return { is = "either", types = { one, { is = "list", of = one } } }
	end
	--: is_function(either_list, { Type }, { Type })
	return record({
		field("graphics_card", { is = "text", choices = graphics }, "Graphics card that draws windows. none: the processor draws them. auto: the card that the desktop uses. Or the PCI ID of a card."),
		field("color_notation", { is = "text", choices = written }, "How picked colors are written: " .. table.concat(shown, ", ") .. "."),
		field("model_limits", record({
			field("max_reader_memory_mebibytes", { is = "number", is_whole = false, least = 16, most = 16384 }, "Memory that the process may take that reads a 3D model. Usually 512."),
			field("max_read_seconds", { is = "number", is_whole = false, least = 1, most = 3600 }, "How long reading a 3D model may take, by the clock. Usually 20."),
			field("max_geometry_mebibytes", { is = "number", is_whole = false, least = 1, most = 16384 }, "The most geometry of a 3D model that is drawn. Usually 256."),
			field("max_draw_seconds_per_frame", { is = "number", is_whole = false, least = 1, most = 600 }, "How long one picture of a 3D model may take before it's given up. Usually 10."),
			field("max_texture_size_pixels", { is = "number", is_whole = true, least = 1, most = 8192 }, "The longer side of a texture of a 3D model. A larger one is shown less sharp. Usually 2048."),
			field("max_texture_memory_mebibytes", { is = "number", is_whole = false, least = 1, most = 16384 }, "The most that all textures of a 3D model take. Above it the largest are shown less sharp. Usually 256."),
			field("max_web_page_geometry_mebibytes", { is = "number", is_whole = false, least = 1, most = 16384 }, "The most geometry of a 3D model that a web page loads by itself. Above it the page shows a picture of the model and offers to load it anyway. Usually 64."),
			field("max_web_page_texture_memory_mebibytes", { is = "number", is_whole = false, least = 1, most = 16384 }, "The most that all textures of a 3D model take in a web page. Above it the largest are shown less sharp. Usually 64."),
		}), "Limits for 3D models."),
		field("max_drag_preview_megabytes", { is = "number", is_whole = false, least = 0, most = 512 }, "Largest picture, in MB, that is previewed in a folder while it's dragged from another application. 0: never."),
		field("edited_jpeg_quality", { is = "number", is_whole = true, least = 1, most = 100 }, "Quality of an edited JPEG picture that has to be encoded again as a whole, as when its left or top edge was cropped. 100: best, and largest. Not set: as the file was."),
		field("appearance", record({
			field("color_scheme", { is = "text", choices = { "dark", "light" } }, "Not set: as the system."),
			field("default", partial, "Everywhere."),
			field("light", partial, "Only with the light color scheme."),
			field("dark", partial, "Only with the dark color scheme."),
			field("by_type", { is = "record", fields = of_types, others = partial }, "By type of file."),
			field("by_path", { is = "record", fields = {}, others = partial }, "By file or folder, with its path as the name."),
		}), "Colors, fonts, transparency, and how things are shown. What is said of a type counts more than the default, and of a path more than of its type."),
		field("default_view", record(views), "How files open, by format."),
		field("json_schemas", record({
			field("enabled", BOOLEAN, "Use schemas, which say what can be in a data file."),
			field("enabled_by_format", record(formats), "By format."),
			field("by_file_name", { is = "record", fields = {}, others = TEXT }, "Name or pattern such as *.app.json, and the address or path of its schema, or none."),
		}), "JSON Schemas of data files (JSON, YAML, TOML and similar)."),
		field("web_access", record({
			field("allow", { is = "list", of = web_rule }, "What is loaded from the web without asking, such as pictures in a document. An entry with nothing in it, {}: everything."),
			field("block", { is = "list", of = web_rule }, "What is never loaded, even if “allow” has it."),
		}), "Loading from the web. A server that is asked learns when a file is opened and the network address of this computer."),
		field("clipboard_history", record({
			field("enabled", BOOLEAN, "Remember what is copied."),
			field("record_other_programs", BOOLEAN, "Also what is copied in other programs."),
			field("excluded_programs", TEXTS, "IDs of programs whose copies are never remembered, such as org.keepassxc.KeePassXC."),
			field("max_format_mebibytes", number(0, 65536), "Larger copies aren't remembered."),
			field("max_total_mebibytes", number(0, 1048576), "When there is more, the oldest copies are removed."),
			field("rules", { is = "list", of = record({
				field("when", record({
					field("program", either_list(TEXT), "ID of the program."),
					field("origin", either_list({ is = "text", choices = { "this program", "another program" } }), nil),
					field("mime_type", either_list(TEXT), "MIME type of what was copied, such as image/png."),
					field("secret", BOOLEAN, "Marked as a password."),
					field("encrypted_disk", BOOLEAN, "It's a file on an encrypted disk."),
					field("removable_disk", BOOLEAN, "It's a file on a removable disk."),
					field("hour", either_list({ is = "number", is_whole = true, least = 0, most = 23 }), "Hour of the day."),
				}), "All of it has to match. Empty: everything matches."),
				{ name = "remember", type = { is = "text", choices = { "no", "until the program ends", "on disk" } }, is_required = true, about = nil },
				field("days", number(0, 36500), "How long it's remembered. Not set: until there is too much."),
			}) }, "What is remembered, and for how long. The first rule that matches counts. They replace the usual rules."),
		}), "Clipboard history."),
		field("sharing", record({
			field("enabled", BOOLEAN, "Share files and folders with browsers on other devices."),
			field("listen_addresses", TEXTS, "Where others can connect: localhost, 0.0.0.0 for all networks, an IP address, or the path of a socket."),
			field("port", { is = "number", is_whole = true, least = 0, most = 65535 }, nil),
			field("public_addresses", TEXTS, "Addresses under which a proxy makes this computer reachable, such as https://example.org."),
			field("allow_changes_without_encryption", BOOLEAN, "Let devices change files although others in the network could read along."),
			field("keep_previous_versions", BOOLEAN, "Move the previous version to the trash when a device changes a file."),
		}), "Sharing with other devices."),
		field("search_index", record({
			field("index_after_first_search", BOOLEAN, "Index a folder after the first search in it, unless it's encrypted, removable or on another computer."),
			field("excluded_file_names", TEXTS, "Names and patterns of files that are never indexed. Not set: those that usually have passwords or keys."),
			field("folders", { is = "record", fields = {}, others = record({
				field("allow_readable_copy", BOOLEAN, "Index it although it's encrypted, removable or on another computer. The index has a readable copy of its texts."),
				field("paused", BOOLEAN, nil),
			}) }, "Indexed folders, with the path as the name."),
		}), "Search in the contents of files."),
		field("notebooks", { is = "record", fields = {}, others = record({
			field("format", { is = "text", choices = { "obsidian", "logseq", "org" } }, "obsidian: Markdown files."),
			field("journal_title_format", TEXT, "Logseq: how the title of a day is written."),
			field("journal_file_name_format", TEXT, "Logseq: how the file of a day is called."),
			field("journal_folder", TEXT, "Logseq: the folder with the days."),
		}) }, "Folders with notes, with the path as the name."),
		field("desktop", record({
			field("keep_running_without_windows", BOOLEAN, "Keep running after the last window is closed."),
			field("accept_drops_on_desktop", BOOLEAN, "Open what is dropped on empty space of the desktop. Clicks there don't reach other programs then."),
			field("global_search_shortcut", BOOLEAN, "Ask the desktop for a shortcut that opens the search window from anywhere."),
			field("global_shortcuts", TEXTS, "Actions that the desktop is asked for a shortcut from anywhere for, such as [\"capture_screen\"]. Where the desktop has no such shortcuts, bind a key to: everything do capture_screen"),
			field("global_shelf_shortcut", BOOLEAN, "Ask the desktop for a shortcut that opens the shelf from anywhere, also during a drag."),
		}), "The desktop around the windows."),
		field("key_bindings", { is = "record", fields = bindings_, others = TEXTS }, "Keys by command, such as [\"ctrl+shift+z\"]. An empty list removes them. Not set: the usual ones."),
		field("pointer_bindings", { is = "record", fields = bindings_, others = TEXTS }, "The same for pointer inputs, such as [\"right:down\"]."),
	})
end
--: is_function(M.type, { List(String), List(String), List(String) }, { Type })

local USUAL = {
	["clipboard_history.enabled"] = "true", ["clipboard_history.record_other_programs"] = "true", ["clipboard_history.max_format_mebibytes"] = "64", ["clipboard_history.max_total_mebibytes"] = "2048",
	["sharing.enabled"] = "false", ["sharing.port"] = ("%d"):format(sharings.PORT), ["sharing.listen_addresses"] = "[\"" .. sharings.HERE .. "\"]", ["sharing.public_addresses"] = "[]", ["sharing.allow_changes_without_encryption"] = "false", ["sharing.keep_previous_versions"] = "true",
	["search_index.index_after_first_search"] = "false", ["search_index.excluded_file_names"] = indexed_folders.PRIVATE,
	["desktop.keep_running_without_windows"] = "false", ["desktop.accept_drops_on_desktop"] = "false", ["desktop.global_search_shortcut"] = "false", ["desktop.global_shelf_shortcut"] = "false", ["desktop.global_shortcuts"] = "[]",
} --: is(USUAL, Map(String, String))
function M.holds(names)
	--: is(names, List(String))
	return USUAL[table.concat(names, ".")]
end
--: is_function(M.holds, { List(String) }, { Optional(String) })

return M
