-- Shows files with structured data, such as JSON, as a tree, as a table for a list of records (data.records), or as text. All of them are views of one open text (pdog.open_text), so they share undo and saving.
--
--   data(tools, coloring, view_of, schemas, fonts, drawing) -> a Way. fonts(): what can be chosen as a font, the general ones first; nil if they can't be known. drawing: pdog.viewers.document's, for the texts that `around.render` makes documents of: such a row folds, and holds the document once it's unfolded; nil: they are shown as they are written. coloring: as for open_text.open. view_of(format): "tree" or "text", as set by the user for files of that format; nil: as a tree, unless the file is too large to edit quickly that way. The view
--     that was selected for a file is stored with its window
local changes = require("object_store.change_tracking")
local choosers = require("ui.chooser")
local controls = require("ui.control")
local descriptions = require("data.description")
local helping = require("data.completion")
local fields = require("ui.text_field")
local grid_actions = require("pdog.grid_actions")
local grid_choosers = require("pdog.grid_choosers")
local grid_shown = require("ui.grid_view")
local grids = require("ui.grid")
local invoking = require("actions.action")
local json = require("web.json")
local drawings = require("graphs.drawing")
local graph_view = require("pdog.graph_view")
local language = require("data.language")
local languages = require("data.languages")
local looks = require("ui.style_sheets")
local open_text = require("pdog.open_text")
local records = require("data.records")
local results = require("results")
local named_schema = require("data.named_schema")
local schemas = require("data.schemas")
local selections = require("window.data_exchange")
local settings = require("data.setting")
local shown = require("ui.window_renderer")
local structures = require("data.data_outline")
local text_help = require("pdog.text_help")
local text_place = require("pdog.caret_description")
local things = require("ui.page_description")
local typing = require("ui.text_field_renderer")
local values = require("web.json_validation")
local way = require("pdog.viewer")
local document_way = require("pdog.viewers.document")
local seens = require("pdog.theme")

--: local Entry = language.Entry
--: extends(grid_shown.GridView, shown.DocumentView); extends(grid_shown.Colors, drawings.Colors)
-- known: data.schemas'. path_of(at): the path of the file on disk, or nil. These change the settings: choose(path, address): selects a schema for a file; address nil: removes that selection. allow(host): allows downloads from there. is_chosen(path): whether one is selected. follow(f) -> stop: calls f() after the settings have changed.
local Schemas = {} --: is_interface(Schemas)
Schemas.known = {} --: is_interface_field(Schemas.known, schemas.Schemas)
function Schemas.path_of(file_address)
	--: is(file_address, String)
	--: returns(Optional(String))
end
function Schemas.choose(file_path, schema_address)
	--: is(file_path, String); is(schema_address, Optional(String))
	--: returns(Optional(String))
end
function Schemas.is_chosen(file_path)
	--: is(file_path, String)
	--: returns(Boolean)
end
function Schemas.allow(download_host)
	--: is(download_host, Optional(String))
	--: returns(Optional(String))
end
function Schemas.follow(on_schema_settings_changed)
	--: is(on_schema_settings_changed, Function({}, {}))
	--: returns(Function({}, {}))
end

-- The list that is shown as a table.
--: Seen = { key = String, records = records.Records, grid = grids.Grid, shown = grid_shown.GridView, choosers = Function({}, { List(choosers.Chooser) }) }

-- Logical pixels.
local WIDE, LEAST_HIGH, MOST_HIGH, AROUND, LETTERS, MOST_WIDE = 640, 120, 640, 72, 14, 1000
local GRAPH_WIDE = 1000
-- In text heights: the indentation per level, the space before the names at the first level, and the width of the expand arrow before them.
local LEVEL, BEFORE, MARK = 1.125, 0.5, 1
local NONE = {} --: is(NONE, looks.StyleRule)
-- How many entries of the file's top-level record are searched for a list of records.
local NEAR = 100

local SAID = { name = "said" } --: is(SAID, looks.StyleRule)
local swatches = {} --: is(swatches, Map(looks.StyleRule, Map(Number, looks.StyleRule)))
-- is_general: a default instead of an installed family
--: Family = { name = String, label = String, is_fixed = Boolean, is_general = Boolean }
-- A text that is shown as a document: what draws it, and what it shows and how it looks by now.
--: Unfolded = {
--:   drawn = document_way.Drawn,
--:   content = Optional(String),
--:   worn = Optional(seens.Document),
--:   scale = Number,
--: }
local function swatch_of(color, rule)
	--: is(color, Number); is(rule, looks.StyleRule)
	--: returns(looks.StyleRule)
	local all = swatches[rule] or {} --: is(all, Map(Number, looks.StyleRule))
	local known = all[color]
	if known then return known end
	local new = { name = "mark", min_height_rem = rule.min_height_rem, max_height_rem = rule.max_height_rem, border_color = rule.border_color, corner_radius_rem = rule.corner_radius_rem, background_color = looks.create_color(("swatch-%06x"):format(color % 2 ^ 24), color) } --: is(new, looks.StyleRule)
	all[color] = new
	swatches[rule] = all
	return new
end

local MARKED = { name = "mark" } --: is(MARKED, looks.StyleRule)
-- Copies of rules with a different name. They're cached, because a new table counts as a new rule.
local placed = {} --: is(placed, Map(looks.StyleRule, looks.StyleRule))
local function seen_as(name, rule)
	--: is(name, String); is(rule, looks.StyleRule)
	--: returns(looks.StyleRule)
	local known = placed[rule]
	if known then return known end
	local new = { name = name, padding_inline_start_rem = rule.padding_inline_start_rem, text_color = rule.text_color, font_size_rem = rule.font_size_rem, font_weight = rule.font_weight } --: is(new, looks.StyleRule)
	placed[rule] = new
	return new
end

-- Rules that only differ in the indentation of each level.
local by_level = {} --: is(by_level, Map(String, looks.StyleRule))
local function at_level(name, level, color)
	--: is(name, String); is(level, Number); is(color, Optional(looks.Color))
	--: returns(looks.StyleRule)
	local step = name .. " " .. level .. " " .. (color and color.value or "")
	local known = by_level[step]
	if known then return known end
	local new = { name = name, padding_inline_start_rem = (level - 1) * LEVEL, text_color = color } --: is(new, looks.StyleRule)
	by_level[step] = new
	return new
end


return function(tools, coloring, view_of, schemas_, families_of, drawing)
	--: is(families_of, Optional(Function({}, { List(Family) }))); is(drawing, Optional(document_way.Drawing))
	--: is(schemas_, Schemas)
	--: is(tools, results.EventLoop); is(coloring, open_text.Coloring); is(view_of, Function({ String }, { Optional(String) }))
	local function open(around, told)
		--: is(around, way.ViewerContext)
		--: is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		local format = languages.find_format_by_file_name(around.resource.name)
		if not format then return told(nil) end
		local spoken = format.language
		local function join(base, mine, theirs)
			--: is(base, String); is(mine, String); is(theirs, String)
			local both, twice = settings.join(spoken, base, mine, theirs)
			local first = twice[1]
			if not first then return both, nil end
			local piece, name = first.record_source, "“" .. table.concat(first.names, ".") .. "”"
			return nil, "Another app also changed " .. name .. (piece and #piece < 80 and " (" .. piece:gsub("%s+$", "") .. ")" or "") .. ". Your changes aren't saved."
		end
		--: is(join, open_text.Join)
		open_text.open(around, coloring, join, function(text)
			if not text then return told(nil) end
			local noted, saved, scale = changes.create_change_log(), text.saved, 1
			local chosen = nil --: is(chosen, Optional(String))
			for _, one in ipairs({ "text", "tree", "table", "graph" }) do if saved.as == one then chosen = one end end
			local wanted = chosen or view_of(format.id)
			local is_large = wanted == nil and format.is_large(text.field:get_content())
			local is_text = wanted == "text" or is_large
			if type(saved.scale) == "number" then scale = saved.scale end
			local opened = nil --: is(opened, Optional(List(String)))
			local kept_open = saved.open
			if kept_open then
				local all = {} --: is(all, List(String))
				for _, one in ipairs(values.expect_items(kept_open)) do if type(one) == "string" then all[#all + 1] = one end end
				opened = all
			end
			local function hint() around.show_message(around.is_derived and "View only" or "View only. " .. (around.key("edit") or around.label("edit")) .. ": edit") end
			local structure = structures.new({ field = text.field, language = spoken, description = around.applied and around.applied.description, choice = around.kept:get_list_selection("all"), query_queue = around.kept:get_item_query_queue(), name = around.resource.name, now_ms = around.now_ms, schedule = tools.schedule, show_message = around.show_message, key = around.key, opened = opened, only_looked = hint, is_derived = around.is_derived })
			local list = structure.list
			local searched = nil --: is(searched, Optional(fields.Field))

			local function rule(name)
				--: is(name, String)
				--: returns(looks.StyleRule)
				return around.get_theme("data", around.resource).data(scale)[name] or NONE
			end
			local function field_cell(now, look)
				--: is(now, structures.InlineEdit); is(look, looks.StyleRule)
				--: returns(things.TableCell)
				return { style_rule = look, page_element = { discriminator = "field", key = "typed", accessible_name = now.edited_part == "name" and "Name" or "Value", text_field = now.field, on_editing_ended = structure.done } }
			end

			local sources = {} --: is(sources, Map(String, controls.ItemSource))
			-- other: the current value, if it isn't one of them.
			local function options_of(all, other)
				--: is(all, List(String)); is(other, Optional(String))
				--: returns(controls.ItemSource)
				local texts = { unpack(all) } --: is(texts, List(String))
				if other then table.insert(texts, 1, other) end
				local name = table.concat(texts, "\0")
				local known = sources[name]
				if known then return known end
				local new = { count_items = function() return #texts end, find_key_at = function(i) return texts[i] end, find_index_of = function(key)
					for i, one in ipairs(texts) do if one == key then return i, true end end
					return 1, false
				end, get_name = function(key) return key end } --: is(new, controls.ItemSource)
				sources[name] = new
				return new
			end
			local fixed_only = false
			local font_sources = {} --: is(font_sources, Map(String, controls.ItemSource))
			-- The fonts, each written in itself. Those for code begin with the fixed-width ones, after the general ones. value: the current one, which is there in any case
			local function fonts_of(is_code, value)
				--: is(is_code, Boolean); is(value, Optional(String))
				--: returns(controls.ItemSource)
				local name = (is_code and "code " or "") .. (fixed_only and "fixed " or "") .. (value or "")
				local known = font_sources[name]
				if known then return known end
				local all, places, labels, installed = {}, {}, {}, {} --: is(all, List(String)); is(places, Map(String, Number)); is(labels, Map(String, String)); is(installed, Set(String))
				local function add(one)
					--: is(one, String)
					--: returns()
					if not places[one] then all[#all + 1], places[one] = one, #all + 1 end
				end
				local families = families_of and families_of() or {}
				for _, one in ipairs(families) do labels[one.name], installed[one.name] = one.label, not one.is_general or nil end
				if value and not labels[value] then add(value) end
				for _, one in ipairs(families) do if one.is_general and (one.is_fixed or not fixed_only or one.name == value) then add(one.name) end end
				for _, one in ipairs(families) do if is_code and one.is_fixed then add(one.name) end end
				for _, one in ipairs(families) do if one.is_fixed or not fixed_only or one.name == value then add(one.name) end end
				local new = { count_items = function() return #all end, find_key_at = function(i) return all[i] end, find_index_of = function(key) return places[key] or 1, places[key] ~= nil end,
					get_name = function(key) return labels[key] or key end, get_font_family = function(key) return installed[key] and key or nil end } --: is(new, controls.ItemSource)
				font_sources[name] = new
				return new
			end
			-- Shows a color next to its text.
			local function color_cell(said, look, key)
				--: is(said, String); is(look, looks.StyleRule); is(key, String)
				--: returns(things.TableCell)
				local digits = said:match("^#(%x%x%x%x%x%x)$")
				local value = digits and tonumber(digits, 16)
				if not value then return { style_rule = look, text = said } end
				local children = { { discriminator = "group", key = "mark", style_rule = swatch_of(0xff000000 + value, rule("swatch")), children = {} }, { discriminator = "text", key = "said", style_rule = SAID, text = said } } --: is(children, List(things.PageElement))
				local pick = around.pick_color
				if pick and structure.can_change() then children[3] = { discriminator = "button", key = "pick", text = "Pick from screen", press = function()
					pick(function(color) structure.pick(key, ("#%06x"):format(color % 2 ^ 24)) end)
				end } end
				return { style_rule = look, page_element = { discriminator = "group", key = "color", style_rule = rule("color"), children = children } }
			end

			-- The texts that are unfolded, by the key of their entry, with what draws them once they were seen.
			local unfolded, documents = {}, {} --: is(unfolded, Set(String)); is(documents, Map(String, Unfolded))
			local kept_unfolded = saved.unfolded
			for _, one in ipairs(kept_unfolded and values.expect_items(kept_unfolded) or {}) do if type(one) == "string" then unfolded[one] = true end end
			local function rendered_of(line)
				--: is(line, structures.Line)
				--: returns(Optional(way.Rendered))
				local render, one = around.render, line.entry
				if not drawing or not render or not around.is_derived or one.node_type ~= "text" or line.unset then return nil end
				-- Of derived data, what is shown is the value itself.
				return render(structure.names(line), structure.shown(one))
			end
			local function fold(key, is_open)
				--: is(key, String); is(is_open, Boolean)
				--: returns()
				unfolded[key] = is_open or nil
				local known = documents[key]
				if known and not is_open then
					known.drawn.close()
					documents[key] = nil
				end
				noted:record_change("unfolded")
				around.on_state_changed()
			end
			local function document_of(key)
				--: is(key, String)
				--: returns(shown.DocumentView)
				local draws = drawing
				if not draws then error("nothing draws documents here", 0) end
				local known = documents[key]
				if not known then
					local new = { drawn = draws.draw(around, function() end, "document " .. key), content = nil, worn = nil, scale = 0 } --: is(new, Unfolded)
					documents[key] = new
					known = documents[key]
				end
				local look, line = around.get_theme("text", around.resource).document, structure.line(key)
				if known.worn ~= look or known.scale ~= scale then
					known.worn, known.scale = look, scale
					known.drawn.wear(look, scale)
				end
				local rendered = line and rendered_of(line)
				if rendered and known.content ~= rendered.content then
					known.content = rendered.content
					known.drawn.show(rendered.content, rendered.format, function(why) if why then around.show_message(why) end end)
				end
				return known.drawn.shown
			end

			local function row(key)
				--: is(key, String)
				--: returns(List(things.TableCell))
				local line, now, out = structure.line(key), structure.typing(), {}
				--: is(out, List(things.TableCell))
				if not line then return { { style_rule = rule("value"), text = "" } } end
				local one, level, unset, options = line.entry, line.level, line.unset, structure.can_change() and descriptions.choices(line.data_type) or nil
				if one.node_type == "comment" then return { { style_rule = at_level("comment", level + 1, rule("comment").text_color), text = structure.shown(one) } } end
				local typed = now and now.key == key and now or nil
				noted:record_read("unfolded")
				local rendered = not typed and rendered_of(line) or nil
				-- The name, or the position in a list.
				local name_look, holds = at_level("name", level, nil), one.node_type == "record" or one.node_type == "list"
				if typed and typed.edited_part == "name" then out[1] = field_cell(typed, name_look)
				else
					local children = {} --: is(children, List(things.PageElement))
					if (holds or unset and line.is_expanded ~= nil) and one.count > 0 then children[1] = { discriminator = "group", key = "mark", style_rule = MARKED, children = { { discriminator = "text", key = "sign", style_rule = rule(line.is_expanded and "open" or "closed"), text = "" } } }
					elseif rendered then children[1] = { discriminator = "group", key = "mark", style_rule = MARKED, children = { { discriminator = "text", key = "sign", style_rule = rule(unfolded[key] and "open" or "closed"), text = "" } } } end
					local said = one.name
					children[#children + 1] = { discriminator = "text", key = "said", style_rule = said and not unset and rule("said") or seen_as("said", rule("number")), text = said or one.index > 0 and tostring(one.index - 1) or "" }
					out[1] = { style_rule = name_look, page_element = { discriminator = "group", key = "in", style_rule = rule("in"), children = children } }
				end
				-- The value.
				local look, is_font = rule("value"), families_of ~= nil and descriptions.is_font(line.data_type)
				local missing = nil --: is(missing, Optional(String))
				if typed and typed.edited_part == "value" then out[2] = field_cell(typed, look)
				elseif one.key == "new" then out[2] = { style_rule = look, text = "" }
				elseif rendered and unfolded[key] then out[2] = { style_rule = look, page_element = { discriminator = "document", key = "rendered", document_name = key, accessible_name = one.name or "" } }
				elseif rendered then out[2] = { style_rule = seen_as("value", rule("much")), text = rendered.summary }
				elseif options and options[1] ~= "true" then
					local now = unset and unset.default_text or not unset and structure.typed_of(one) or nil
					local is_known = false
					for _, each in ipairs(options) do is_known = is_known or each == now end
					out[2] = { style_rule = look, page_element = { discriminator = "group", key = "of", children = { { discriminator = "one_of", key = "one", accessible_name = one.name or "", item_source = options_of(options, not is_known and now or nil), selected_key = now, set_selected_key = function(text) if text ~= now then structure.pick(key, text) end end } } } }
				elseif is_font then
					noted:record_read("font list")
					local now, type_ = unset and unset.default_text or not unset and structure.typed_of(one) or nil, line.data_type
					local is_known = false
					for _, each in ipairs(families_of and families_of() or {}) do is_known = is_known or each.name == now end
					if now and not is_known and not now:find("^~?/") then missing = "Not installed" end
					if not structure.can_change() then out[2] = { style_rule = unset and seen_as("value", rule("much")) or look, page_element = { discriminator = "text", key = "said", style_rule = SAID, text = now or "not set", font_family = is_known and now or nil } }
					else out[2] = { style_rule = look, page_element = { discriminator = "group", key = "of", style_rule = rule("font"), children = { { discriminator = "one_of", key = "one", accessible_name = one.name or "Font", item_source = fonts_of(type_ ~= nil and type_.discriminator == "text" and type_.format == "code font", now), selected_key = now, set_selected_key = function(text) if text ~= now then structure.pick(key, text) end end },
						{ discriminator = "check", key = "only", text = "Fixed-width only", checked_state = fixed_only and "true" or "false", set_checked = function(is_on)
							fixed_only = is_on
							noted:record_change("font list")
						end } } } } end
				elseif unset then
					local pale = seen_as("value", rule("much"))
					local text_ = unset.default_text or line.is_expanded == nil and "not set" or ""
					local color = descriptions.is_color(line.data_type) and unset.default_text
					out[2] = color and color_cell(color, pale, key) or { style_rule = pale, text = text_ }
				elseif holds then
					local much = one.count == 0 and (one.node_type == "record" and "{ }" or "[ ]") or one.count == 1 and "1 entry" or one.count .. " entries"
					if not line.is_expanded and one.count > 0 then much = structure.shown(one) .. "  " .. much end
					out[2] = { style_rule = seen_as("value", rule("much")), text = much }
				elseif one.node_type == "yes or no" and structure.can_change() then
					local said = structure.shown(one)
					out[2] = { style_rule = look, page_element = { discriminator = "check", key = "yes", text = said, checked_state = said:lower() == "true" and "true" or "false", set_checked = function() structure.press(key) end } }
				elseif one.node_type == "nothing" or one.node_type == "yes or no" or one.node_type == "number" then out[2] = { style_rule = look, text = structure.shown(one) }
				elseif descriptions.is_color(line.data_type) then out[2] = color_cell(structure.shown(one), look, key)
				else out[2] = { style_rule = look, text = structure.shown(one) } end
				local why, note = line.error_message or one.error_message or missing, one.trailing_comment
				if one.info_message then note = one.info_message .. (note and "  " .. note or "") end
				local described = around.applied and around.applied.description
				local more = described and described.find_value_note
				if more and not note and not unset and not holds then note = more(structure.names(line), structure.typed_of(one) or "") end
				if why or note then out[3] = { style_rule = why and seen_as("note", rule("wrong")) or rule("note"), text = why or note or "" } end
				return out
			end
			-- Clicking the arrow expands or collapses the entry.
			list.list_options.on_press_before_list = function(key, p)
				local line = structure.line(key)
				if not line or p.is_shift_pressed or p.is_ctrl_pressed then return false end
				local folds = rendered_of(line) ~= nil
				if not folds and (line.is_expanded == nil or line.entry.count == 0 and not line.unset) then return false end
				local em = around.person.get_text_style(16).size * scale
				if p.x > (BEFORE + (line.level - 1) * LEVEL + MARK) * em then return false end
				if folds then fold(key, not unfolded[key]) else structure.toggle(key) end
				return true
			end
			-- Enter and the arrows fold a text that is a document, as they open a record.
			local first_key = list.list_options.on_key_before_list
			list.list_options.on_key_before_list = function(e)
				local meant = structure.active()
				local key = meant and not e.is_ctrl_pressed and not e.is_alt_pressed and not e.is_shift_pressed and (e.key_name == "enter" or e.key_name == "right" or e.key_name == "left") and meant.key
				local line = key and structure.line(key)
				if key and line and rendered_of(line) and (e.key_name == "enter" or (e.key_name == "right") ~= (unfolded[key] == true)) then
					if not e.is_repeat then fold(key, not unfolded[key]) end
					return true
				end
				return first_key ~= nil and first_key(e)
			end

			local function end_search()
				searched = nil
				noted:record_change("page")
				list:request_focus()
			end
			local function search()
				local own = searched or fields.new({ text = "", now_ms = around.now_ms }, nil)
				searched = own
				own.edited_text:select_all()
				own:request_focus()
				noted:record_change("page")
			end
			-- The schema ------------------------------------------------------------------------------
			local found, is_getting, is_put_off, wants_more, shows_unset = nil, false, saved.no_schema == true, false, saved.unset == true --: is(found, Optional(schemas.SchemaLookupResult))
			local tried = {} --: is(tried, Set(String))
			local function here()
				--: returns(Optional(String))
				return not around.is_derived and schemas_.path_of(around.get_address()) or nil
			end
			local function told_schema() end
			local function get(all, said)
				--: is(all, List(String)); is(said, Optional(String))
				--: returns()
				if is_getting then return end
				is_getting = true
				noted:record_change("page")
				schemas_.known.download_schemas(all, function(why)
					is_getting = false
					if why then around.show_message(why) elseif said then around.show_message(said) end
					told_schema()
				end)
			end
			-- In the text view, a LanguageAssistant reads the text. read: what it has read last. described: what the tree goes by.
			local read, described, remove_helper = nil, nil, nil --: is(read, Optional(language.Doc)); is(described, Optional(descriptions.Description)); is(remove_helper, Optional(Function({}, {})))
			local function help_with_text(so)
				--: is(so, Boolean)
				--: returns()
				local remove = remove_helper
				remove_helper, read = nil, nil
				if remove then remove() end
				if not so or around.is_derived then return end
				remove_helper = text_help(around, tools, text.field, "data"):add_assistant(helping.new({ event_loop = tools, description = function(_, doc)
					if read ~= doc then
						read = doc
						-- It may name another schema now.
						if not around.applied then tools.schedule(told_schema, tools.now_ms()) end
					end
					return around.applied and around.applied.description or found and found.description
				end }))
			end
			-- Which schema it goes by now.
			function told_schema()
				if around.applied or around.is_derived then return end
				local doc = is_text and read or not is_text and structure.doc() or nil
				if not doc then return end
				local begins, named = named_schema(spoken, doc)
				local before, now = found, schemas_.known.find_schema(format.id, here(), begins, named)
				found = now
				if not is_text and described ~= now.description then
					described = now.description
					structure.describe(described)
				end
				local help = text.field.help
				if help and (before and before.description) ~= now.description then help:request_problems_again() end
				local all = {} --: is(all, List(String))
				for _, one in ipairs(now.missing_schema_urls) do if schemas_.known.is_always(one) and not tried[one] then tried[one], all[#all + 1] = true, one end end
				if #all > 0 then get(all, nil) end
				noted:record_change("page")
			end
			local function schema_things(sheet)
				--: is(sheet, looks.StyleSheet)
				--: returns(List(things.PageElement))
				local out, now = {}, found --: is(out, List(things.PageElement))
				if not now or around.applied then return out end
				if is_getting then return { { discriminator = "text", key = "schema", style_rule = sheet.path, text = "Downloading schema…" } } end
				if now.error_message then out[1] = { discriminator = "text", key = "schema_wrong", style_rule = sheet.trouble, text = now.error_message } end
				if #now.missing_schema_urls == 0 or is_put_off and not wants_more or now.description and not wants_more then return out end
				-- The whole address, as asking there tells whoever is there that this file was opened.
				out[#out + 1] = { discriminator = "text", key = "schema", style_rule = sheet.path, text = (now.description and "Related schemas:\n" or now.origin == "file" and "Schema named in this file: " or "Schema for files with this name: ") .. table.concat(now.missing_schema_urls, "\n") }
				local function button(key, text_, press)
					--: is(key, String); is(text_, String); is(press, Function({}, {}))
					--: returns()
					out[#out + 1] = { discriminator = "button", key = key, style_rule = sheet.choice, text = text_, press = press }
				end
				button("schema_get", "Download", function() get(now.missing_schema_urls, nil) end)
				local site = schemas_.known.site(now.missing_schema_urls[1] or "")
				local is_one = true
				for _, one in ipairs(now.missing_schema_urls) do is_one = is_one and schemas_.known.site(one) == site end
				if is_one then button("schema_always", "Always download from " .. site, function()
					local why = schemas_.allow(site)
					if why then around.show_message(why) end
					get(now.missing_schema_urls, nil)
				end) end
				button("schema_everything", "Always load everything from the web", function()
					local why = schemas_.allow(nil)
					if why then around.show_message(why) end
					get(now.missing_schema_urls, nil)
				end)
				button("schema_not", "Not now", function()
					is_put_off, wants_more = true, false
					noted:record_change("page")
					around.on_state_changed()
				end)
				return out
			end
			local function structure_page()
				--: returns(things.Page)
				local sheet, now = around.get_theme("data", around.resource).data(scale), searched
				local top, path, wrong, many = text.top(sheet), structure.path(), structure.wrong(), structure.mistakes()
				--: is(top, List(things.PageElement))
				if now then
					top[#top + 1] = { discriminator = "field", key = "search", accessible_name = "Find", text_field = now, is_search_field = true, on_editing_ended = function(how)
						if how == "enter" then
							structure.find(now:get_text())
							now:request_focus()
							noted:record_change("page")
						elseif how == "escape" then end_search() end
					end }
				end
				if path ~= "" or not around.is_derived then top[#top + 1] = { discriminator = "text", key = "path", style_rule = sheet.path, text = path == "" and "Whole file" or path } end
				for _, one in ipairs(schema_things(sheet)) do top[#top + 1] = one end
				local about = structure.about()
				if about then top[#top + 1] = { discriminator = "text", key = "about", style_rule = sheet.path, text = about } end
				if wrong then top[#top + 1] = { discriminator = "text", key = "wrong", style_rule = sheet.trouble, text = wrong } end
				if many and many > 0 then top[#top + 1] = { discriminator = "button", key = "next_mistake", style_rule = sheet.choice, text = (many == 1 and "1 error" or many .. " errors") .. ": go to next", press = structure.next_mistake } end
				return { title = around.resource.name, style_sheet = sheet, header_elements = top, main_element = { discriminator = "table", key = "all", style_rule = sheet.table, row_style_rule = sheet.row, accessible_name = around.resource.name, columns = { { name = "Name" }, { name = "Value" }, { name = "Note" } }, item_source = list.list_options.item_source, create_row_cells = row, list_box = list } }
			end

			local tool = { id = "structure", is_active_after_undo = true, usage_hint = "Enter: edit value · Insert: add · Delete: delete · Alt+↑ ↓: move", activate = function() structure.let_change(true) end, finish = function() structure.let_change(false) end, cancel_current_operation = function()
				if structure.give_up() then return true end
				if not searched then return false end
				end_search()
				return true
			end } --: is(tool, way.Tool)
			local seen = nil --: is(seen, Optional(Seen))
			local cells = { id = "cells", is_active_after_undo = true, usage_hint = "Enter: edit cell · Insert: add row · Delete: clear", activate = function()
				structure.let_change(true)
				if seen then seen.grid:set_editable(true) end
			end, finish = function()
				local now = seen
				if now then
					now.shown:finish_cell_edit()
					now.grid:set_editable(false)
				end
				structure.let_change(false)
			end, cancel_current_operation = function()
				local now = seen
				if not now or not now.grid.edited_cell then return false end
				now.grid:cancel_cell_edit()
				return true
			end } --: is(cells, way.Tool)
			-- What is shown as a graph: its entry's key, and the text that it was read from.
			local graph, graph_key, graph_of = nil, "", nil --: is(graph, Optional(graph_view.GraphView)); is(graph_of, Optional(String))
			local tree_tools, table_tools = { tool }, { cells } --: is(tree_tools, List(way.Tool)); is(table_tools, List(way.Tool))
			local function tools_now()
				--: returns(Optional(List(way.Tool)))
				if is_text then return text.tools end
				if graph or around.is_derived then return nil end
				return seen and table_tools or tree_tools
			end
			-- The list of records that contains the active entry or is the active entry, or else the only one in the file; nil: none.
			local function list_here()
				--: returns(Optional(String))
				local doc, one = structure.doc(), structure.active()
				local key = one and one.key or ""
				while key ~= "" do
					local there = structure.entry_of(key)
					if there and there.node_type == "list" and records.is_table(doc, doc.get_container_content(there.value_from, there.key)) then return key end
					key = key:match("^(.*)/") or ""
				end
				local whole = doc.get_container_content(language.WHOLE, "")
				local top = whole.entry(1)
				if whole.count == 1 and top and top.node_type == "list" and records.is_table(doc, doc.get_container_content(top.value_from, top.key)) then return top.key end
				if records.is_table(doc, whole) then return "" end
				-- The only one in the file's top-level record.
				local found, inside = nil, whole.count == 1 and top and top.node_type == "record" and doc.get_container_content(top.value_from, top.key) or nil --: is(found, Optional(String))
				for i = 1, math.min(NEAR, inside and inside.count or 0) do
					local each = inside and inside.entry(i)
					if each and each.node_type == "list" and records.is_table(doc, doc.get_container_content(each.value_from, each.key)) then
						if found then return nil end
						found = each.key
					end
				end
				return found
			end
			local history = { text = "typing", can = text.history.can, step = text.history.step, steps = text.history.steps } --: is(history, way.History)
			local view = nil --: is(view, Optional(way.View))
			local show
			-- Not in the browser, which can't draw it.
			local function graph_here()
				--: returns(Optional(language.Entry))
				if format.id ~= "json" or around.link_to then return nil end
				local doc, one, chain = structure.doc(), structure.active(), {} --: is(chain, List(language.Entry))
				local key = one and one.key or ""
				while key ~= "" do
					chain[#chain + 1] = structure.entry_of(key)
					key = key:match("^(.*)/") or ""
				end
				return graph_view.find_graph(doc, chain)
			end
			local function open_graph(one)
				--: is(one, language.Entry)
				--: returns(Boolean)
				local doc = structure.doc()
				local new, why = graph_view.read(doc, one)
				if not new then
					around.show_message("Can't show the graph: " .. (why or "it can't be read"))
					return false
				end
				graph_key, graph_of = one.key, doc.get_text_range(one.value_from, one.value_to)
				graph = graph_view.new({ around = around, graph = new, name = around.resource.name, wrote = function() noted:record_change("page") end })
				graph.ask()
				return true
			end
			local is_ours = false
			-- key: that of the list. grid: the grid's saved state.
			local function open_list(key, grid_was)
				--: is(key, String); is(grid_was, Optional(json.Json))
				--: returns(Boolean)
				local grid = nil --: is(grid, Optional(grids.Grid))
				local own = records.new({ event_loop = tools, list = key, language = spoken, structure = { doc = structure.doc, entry_of = structure.entry_of, apply_edit_parts = function(parts, after, kind)
					is_ours = true
					structure.put(parts, after, kind)
					is_ours = false
				end }, on_table_changed = function(what) if grid then grid:handle_table_change(what) end end, show_message = around.show_message })
				if not own.is_record_list() then return false end
				local edit = around.key("edit")
				local new = grids.new({ event_loop = tools, table = own.table(), table_writer = own.table_editor, saved_state = grid_was, show_message = around.show_message, read_only_message = "View only. " .. (edit and "Press " .. edit .. " to edit." or "Choose “" .. around.label("edit") .. "” to edit."), open_cell = function(row, column)
					-- Records and lists in a cell are shown in the tree.
					local one = own.entry(row, column)
					if not one or one.node_type ~= "record" and one.node_type ~= "list" or one.key == row then return end
					structure.go_to(one.key)
					show("tree")
				end })
				grid = new
				new:set_editable(structure.can_change())
				new.is_focus_requested = true
				seen = { key = key, records = own, grid = new, choosers = grid_choosers.new(new, around), shown = grid_shown.new(new, { user_preferences = around.person, ui_state = around.kept, accessible_name = around.resource.name, text_size_px = LETTERS * scale, get_colors = function() return around.get_theme("table", around.resource).cells end }) }
				new:activate_first_visible_cell()
				return true
			end
			-- as: "text", "tree", "table" or "graph".
			show = function(as)
				--: is(as, String)
				--: returns()
				local now, was = view, seen
				if was and not was.shown:finish_cell_edit() then return end
				if was then was.grid:end_cut(nil) end
				local key = as == "table" and list_here() or nil
				if as == "table" and not key then return end
				local drawn = as == "graph" and graph_here() or nil
				if as == "graph" and not (drawn and open_graph(drawn)) then return end
				if as ~= "tree" or was or graph or is_text then around.edited(false) end
				seen, searched = nil, nil
				if as ~= "graph" then graph = nil end
				if key then
					structure.give_up()
					if not open_list(key, nil) then return end
					structure.go_to(key)
				end
				if as == "text" then
					opened = structure.out()
					structure.to_text()
					text.field:request_focus()
				end
				local was_text = is_text
				is_text, is_large, chosen = as == "text", false, as
				if is_text ~= was_text then help_with_text(is_text) end
				if now then now.tools = tools_now() end
				if as == "tree" then
					if was_text then structure.from_text() else list:request_focus() end
					told_schema()
				end
				noted:record_change("page")
				around.on_state_changed()
			end
			-- The text was changed by undo, or by another program.
			local is_coming, is_others = false, false
			text.field.edited_text:subscribe_to_changes(function()
				if is_coming then return end
				is_coming, is_others = true, not is_ours
				tools.schedule(function()
					is_coming = false
					local now = seen
					if graph then
						structure.from_text()
						local one, doc = structure.entry_of(graph_key), structure.doc()
						if one and doc.get_text_range(one.value_from, one.value_to) == graph_of then return end
						if one and open_graph(one) then return noted:record_change("page") end
						return show("tree")
					end
					if not now then return told_schema() end
					if not is_others then return end
					if now.records.is_record_list() then now.records.read_again() else show("tree") end
				end, tools.now_ms())
			end)
			local list_was = saved.list
			if chosen == "table" and type(list_was) == "string" and open_list(list_was, saved.grid) then structure.go_to(list_was)
			elseif chosen == "graph" then
				structure.from_text()
				local one = type(saved.graph) == "string" and structure.entry_of(saved.graph) or graph_here()
				if not one or not open_graph(one) then chosen = "tree" end
			elseif is_text then text.field:request_focus() else structure.from_text() end
			structure.show_unset(shows_unset)
			if is_text then help_with_text(true) end
			told_schema()
			local stop_following = schemas_.follow(told_schema)
			history.can = function(is_forth)
				if not text.history.can(is_forth) then return false end
				local on = text.field.edited_text
				local all = is_forth and on.redo_stack or on.undo_stack
				local last = all[#all]
				-- Kinds of typing are single words; other kinds are descriptions.
				history.text = last and open_text.step_text(last.edit_category) or "typing"
				return true
			end
			history.step = function(is_forth)
				structure.give_up()
				local now = seen
				if now then
					now.grid:cancel_cell_edit()
					return text.history.step(is_forth)
				end
				if not is_text then structure.to_text() end
				local is_done = text.history.step(is_forth)
				if not is_text then structure.from_text() end
				return is_done
			end

			local made = { page = function()
				noted:record_read("page")
				local now = seen
				if now then
					now.grid.changes:record_read("about")
					local data_sheet = around.get_theme("data", around.resource).data(scale)
					local top, path = text.top(data_sheet), structure.path()
					top[#top + 1] = { discriminator = "text", key = "path", style_rule = data_sheet.path, text = path == "" and "Whole file" or path }
					return { title = around.resource.name, style_sheet = around.get_theme("table", around.resource).table(scale), header_elements = top, main_element = { discriminator = "document", key = "cells", document_name = "table", accessible_name = around.resource.name } }
				end
				local drawn = graph
				if drawn then
					local sheet = around.get_theme("data", around.resource).data(scale)
					return drawn.page(sheet, around.get_theme("table", around.resource).cells, text.top(sheet))
				end
				if not is_text then return structure_page() end
				local sheet = around.get_theme("text", around.resource).text(scale)
				local above = schema_things(around.get_theme("data", around.resource).data(scale))
				if is_large then
					above[#above + 1] = { discriminator = "text", key = "large", style_rule = sheet.trouble, text = "Large file: opened as text." }
					above[#above + 1] = { discriminator = "button", key = "as_tree", style_rule = sheet.choice, text = around.label("as_structure"), press = function() show("tree") end }
				end
				return text.page(sheet, above)
			end, documents = function(name)
				if name ~= "table" then return document_of(name) end
				local now = seen
				if not now then error("there is no table", 0) end
				return now.shown
			end, point = function(box_of, x, y)
				local now, box = seen, box_of(function(path) return path:find("/grid$") ~= nil end)
				if not now or not box or x < box.x or y < box.y or x >= box.x + box.width or y >= box.y + box.height then return end
				now.shown:finish_cell_edit()
				now.shown:select_cell_at_point(x - box.x, y - box.y)
			end, size = function()
				local now = seen
				if now then
					local w, h = now.shown:compute_content_size()
					return math.floor(math.max(WIDE, math.min(MOST_WIDE, w + AROUND))), math.floor(math.max(LEAST_HIGH, math.min(MOST_HIGH, h + AROUND)))
				end
				if graph then return GRAPH_WIDE, MOST_HIGH end
				local lines, source = 1, list.list_options.item_source
				for i = 1, math.min(source.count_items(), 40) do
					local key = source.find_key_at(i)
					local line = key and structure.line(key)
					lines = lines + (line and (line.entry.error_message or line.entry.trailing_comment or line.entry.info_message) and 1.75 or 1)
				end
				if structure.mistakes() ~= 0 then lines = lines + 2 end
				local high = lines * around.person.get_text_style(16).size * 1.75 + AROUND
				return WIDE, math.floor(math.max(LEAST_HIGH, math.min(MOST_HIGH, high)))
			end, close = function(tell)
				local now = seen
				if now then
					now.shown:finish_cell_edit()
					now.grid:end_cut(nil)
				end
				stop_following()
				for _, one in pairs(documents) do one.drawn.close() end
				structure.close()
				text.field:set_help(nil)
				text.close(tell)
			end, closing = text.closing, is_shared = text.is_shared, unsaved = text.unsaved, given = text.tell_unsaved_text_content, notes = function()
				noted:record_read("page")
				if not is_text then return nil, false end
				return text_place(around, text.field)
			end, text = function()
				if not is_text then structure.to_text() end
				return text.field
			end, serialize_state = function()
				if not is_text then structure.to_text() end
				local open_now = {} --: is(open_now, List(json.Json))
				-- In the text view, the text isn't parsed just for this.
				for i, key in ipairs(is_text and opened or structure.out()) do open_now[i] = key end
				local fields_, now = { scale = scale, as = chosen, open = { discriminator = "list", items = open_now } }, seen --: is(fields_, Map(String, json.Json))
				if now then fields_.list, fields_.grid = now.key, now.grid:serialize_state() end
				local folded_out = {} --: is(folded_out, List(json.Json))
				for key in pairs(unfolded) do folded_out[#folded_out + 1] = key end
				table.sort(folded_out, function(a, b) return tostring(a) < tostring(b) end)
				if #folded_out > 0 then fields_.unfolded = { discriminator = "list", items = folded_out } end
				if graph then fields_.graph = graph_key end
				if is_put_off then fields_.no_schema = true end
				if shows_unset then fields_.unset = true end
				return text.out(fields_)
			end, actions = function()
				local out, of_text = {}, {} --: is(out, List(invoking.Action)); is(of_text, Set(String))
				if not is_text then for _, one in ipairs(typing.list_available_commands(text.field)) do of_text[one.id] = true end end
				for _, one in ipairs(text.actions()) do if not of_text[one.id] then out[#out + 1] = one end end
				local function add(id, run)
					--: is(id, String); is(run, Function({}, {}))
					--: returns()
					out[#out + 1] = { id = id, required_parameters = {}, run = function(_, context)
						run()
						context.finish()
					end }
				end
				local now = seen
				if now then
					-- End typing in a cell first, so that its value is included, for example when saving.
					for _, one in ipairs(out) do
						local run = one.run
						one.run = function(given, context)
							now.shown:finish_cell_edit()
							return run(given, context)
						end
					end
				end
				local function add_schema_actions()
					local about, path = found, here()
					if not about or around.applied then return end
					if #about.missing_schema_urls > 0 and (about.description or is_put_off) and not wants_more then add("more_schemas", function()
						wants_more = true
						noted:record_change("page")
					end) end
					if #about.downloaded_schema_urls > 0 then add("update_schema", function() get(about.downloaded_schema_urls, "Schema updated") end) end
					if not path then return end
					out[#out + 1] = { id = "choose_schema", required_parameters = { { name = "text", value_type = "text" } }, run = function(given, context)
						local address = given.text
						if type(address) == "string" and address:find("%S") then
							local why, now_ = schemas_.choose(path, (address:gsub("^%s+", ""):gsub("%s+$", ""))), found
							is_put_off = false
							if why then around.show_message(why) elseif now_ and now_.origin == "file" then around.show_message("The schema named in the file takes precedence.") end
						end
						context.finish()
					end }
					if schemas_.is_chosen(path) then add("remove_schema", function()
						local why = schemas_.choose(path, nil)
						if why then around.show_message(why) end
					end) end
				end
				if is_text then add_schema_actions() end
				if is_text or now then
					add("as_structure", function() show("tree") end)
					if now then add("as_text", function() show("text") end) end
					if now then grid_actions.add_grid_actions(out, now.grid, now.shown, around) end
					return out
				end
				local drawn = graph
				if drawn then
					add("as_text", function() show("text") end)
					add("as_structure", function() show("tree") end)
					add("find_entry", drawn.search)
					add("copy_value", drawn.copy_value)
					return out
				end
				local one, can = structure.active(), structure.can_change()
				if graph_here() then add("as_graph", function() show("graph") end) end
				add("as_text", function() show("text") end)
				if list_here() then add("list_as_table", function() show("table") end) end
				add("find_entry", search)
				if structure.mistakes() ~= 0 or found and found.description then add("next_mistake", structure.next_mistake) end
				if found and found.description and not around.applied then
					add(shows_unset and "hide_unset" or "show_unset", function()
						shows_unset = not shows_unset
						structure.show_unset(shows_unset)
						around.on_state_changed()
					end)
				end
				add_schema_actions()
				if one and one.node_type ~= "comment" then add("copy_value", function()
					around.copy(selections.create_text_source(structure.value_of(one)))
					around.show_message("Copied: " .. structure.title(one))
				end) end
				if one then add("copy_entry_path", function()
					around.copy(selections.create_text_source(structure.path()))
					around.show_message("Copied: " .. structure.path())
				end) end
				local begin = around.begin_edit
				if not can then
					if begin and tools_now() then
						add("add_entry", function()
							begin()
							structure.add()
						end)
						if structure.removing() then add("remove_entry", function()
							begin()
							structure.remove()
						end) end
					end
					return out
				end
				add("add_entry", structure.add)
				if structure.removing() then add("remove_entry", structure.remove) end
				if not one or one.node_type == "comment" then return out end
				if one.node_type ~= "record" and one.node_type ~= "list" then
					add("change_value", function() structure.change("value") end)
					if one.node_type ~= "text" then add("make_text", function() structure.make("text") end) end
					if one.node_type == "text" and structure.can_be(one, "number") then add("make_number", function() structure.make("number") end) end
				end
				if one.name then add("change_name", function() structure.change("name") end) end
				add("entry_up", function() structure.move(-1) end)
				add("entry_down", function() structure.move(1) end)
				return out
			end, choosers = function()
				noted:record_read("page")
				return seen and seen.choosers() or {}
			end, label = function(id)
				local now = seen
				if now then return grid_actions.label(id, now.grid) end
				return id == "remove_entry" and structure.removing() or nil
			end, tools = tools_now(), history = history, find_large_image = function() return graph and graph.large() end, cancel = function() return graph ~= nil and graph.end_search() end, zoom = function(by)
				if graph then
					if by then graph.plane:zoom_by(by) else graph.plane:reset_zoom() end
					return
				end
				scale = by and math.max(0.5, math.min(4, scale * by)) or 1
				if seen then seen.shown:set_text_size(LETTERS * scale) end
				noted:record_change("page")
				around.on_state_changed()
			end, is_paper = true, check_for_changes = text.looked, reload = text.reload, shows_as = function() return is_text and "as_text" or graph and "as_graph" or not seen and "as_structure" or nil end, default_of = function(id)
				local value, setting_of = id == "as_structure" and "tree" or id == "as_text" and "text" or nil, around.view_setting
				local setting = setting_of and setting_of(format.id)
				if not value or not setting then return nil end
				local usual = setting.value or format.is_large(text.field:get_content()) and "text" or "tree"
				local out = { label = format.label, is_now = usual == value, set = function() setting.set(value) end } --: is(out, way.Default)
				return out
			end } --: is(made, way.View)
			view = made
			told(made)
		end)
	end
	local own = { id = "data", supported_type_name = "files.file.File", open = open } --: is(own, way.Viewer)
	return own
end
