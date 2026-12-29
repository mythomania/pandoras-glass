-- Shows files with structured data, such as JSON, as a tree, as a table for a list of records (data.records), or as text. All of them are views of one open text (everything.open_text), so they share undo and saving.
--
--   data(tools, coloring, view_of, schemas, fonts, drawing) -> a Way. fonts(): what can be chosen as a font, the general ones first; nil if they can't be known. drawing: everything.ways.document's, for the texts that `around.render` makes documents of: such a row folds, and holds the document once it's unfolded; nil: they are shown as they are written. coloring: as for open_text.open. view_of(format): "tree" or "text", as set by the user for files of that format; nil: as a tree, unless the file is too large to edit quickly that way. The view
--     that was selected for a file is stored with its window
local changes = require("things.changes")
local choosers = require("ui.chooser")
local controls = require("ui.control")
local descriptions = require("data.description")
local helping = require("data.helping")
local fields = require("ui.field")
local grid_actions = require("everything.grid_actions")
local grid_choosers = require("everything.grid_choosers")
local grid_shown = require("ui.grid_shown")
local grids = require("ui.grid")
local invoking = require("actions.invoking")
local json = require("web.json")
local drawings = require("graphs.drawing")
local graph_view = require("everything.graph_view")
local language = require("data.language")
local languages = require("data.languages")
local looks = require("ui.looks")
local open_text = require("everything.open_text")
local records = require("data.records")
local results = require("results")
local named_schema = require("data.named_schema")
local schemas = require("data.schemas")
local selections = require("window.selections")
local settings = require("data.setting")
local shown = require("ui.shown")
local structures = require("data.structure")
local text_help = require("everything.text_help")
local text_place = require("everything.text_place")
local things = require("ui.things")
local typing = require("ui.typing")
local values = require("web.values")
local way = require("everything.way")
local document_way = require("everything.ways.document")
local seens = require("everything.seen")

--: local Entry = language.Entry
--: extends(grid_shown.Shown, shown.Shown); extends(grid_shown.Colors, drawings.Colors)
-- known: data.schemas'. path_of(at): the path of the file on disk, or nil. These change the settings: choose(path, address): selects a schema for a file; address nil: removes that selection. allow(host): allows downloads from there. is_chosen(path): whether one is selected. follow(f) -> stop: calls f() after the settings have changed.
--: Schemas = { known = schemas.Schemas, path_of = Function({ String }, { Optional(String) }), choose = Function({ String, Optional(String) }, { Optional(String) }), is_chosen = Function({ String }, { Boolean }), allow = Function({ Optional(String) }, { Optional(String) }), follow = Function({ Function({}, {}) }, { Function({}, {}) }) }
-- The list that is shown as a table.
--: Seen = { key = String, records = records.Records, grid = grids.Grid, shown = grid_shown.Shown, choosers = Function({}, { List(choosers.Chooser) }) }

-- Logical pixels.
local WIDE, LEAST_HIGH, MOST_HIGH, AROUND, LETTERS, MOST_WIDE = 640, 120, 640, 72, 14, 1000
local GRAPH_WIDE = 1000
-- In text heights: the indentation per level, the space before the names at the first level, and the width of the expand arrow before them.
local LEVEL, BEFORE, MARK = 1.125, 0.5, 1
local NONE = {} --: is(NONE, looks.Rule)
-- How many entries of the file's top-level record are searched for a list of records.
local NEAR = 100

local SAID = { name = "said" } --: is(SAID, looks.Rule)
local swatches = {} --: is(swatches, Map(looks.Rule, Map(Number, looks.Rule)))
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
	--: is(color, Number); is(rule, looks.Rule)
	local all = swatches[rule] or {} --: is(all, Map(Number, looks.Rule))
	local known = all[color]
	if known then return known end
	local new = { name = "mark", least_h = rule.least_h, most_h = rule.most_h, line = rule.line, round = rule.round, fill = looks.color(("swatch-%06x"):format(color % 2 ^ 24), color) } --: is(new, looks.Rule)
	all[color] = new
	swatches[rule] = all
	return new
end
--: is_function(swatch_of, { Number, looks.Rule }, { looks.Rule })

local MARKED = { name = "mark" } --: is(MARKED, looks.Rule)
-- Copies of rules with a different name. They're cached, because a new table counts as a new rule.
local placed = {} --: is(placed, Map(looks.Rule, looks.Rule))
local function seen_as(name, rule)
	--: is(name, String); is(rule, looks.Rule)
	local known = placed[rule]
	if known then return known end
	local new = { name = name, before = rule.before, color = rule.color, size = rule.size, weight = rule.weight } --: is(new, looks.Rule)
	placed[rule] = new
	return new
end
--: is_function(seen_as, { String, looks.Rule }, { looks.Rule })

-- Rules that only differ in the indentation of each level.
local by_level = {} --: is(by_level, Map(String, looks.Rule))
local function at_level(name, level, color)
	--: is(name, String); is(level, Number); is(color, Optional(looks.Color))
	local step = name .. " " .. level .. " " .. (color and color.value or "")
	local known = by_level[step]
	if known then return known end
	local new = { name = name, before = (level - 1) * LEVEL, color = color } --: is(new, looks.Rule)
	by_level[step] = new
	return new
end
--: is_function(at_level, { String, Number, Optional(looks.Color) }, { looks.Rule })


return function(tools, coloring, view_of, schemas_, families_of, drawing)
	--: is(families_of, Optional(Function({}, { List(Family) }))); is(drawing, Optional(document_way.Drawing))
	--: is(schemas_, Schemas)
	--: is(tools, results.Tools); is(coloring, open_text.Coloring); is(view_of, Function({ String }, { Optional(String) }))
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		local format = languages.of(around.thing.name)
		if not format then return told(nil) end
		local spoken = format.language
		local function join(base, mine, theirs)
			--: is(base, String); is(mine, String); is(theirs, String)
			local both, twice = settings.join(spoken, base, mine, theirs)
			local first = twice[1]
			if not first then return both, nil end
			local piece, name = first.piece, "“" .. table.concat(first.names, ".") .. "”"
			return nil, "Another app also changed " .. name .. (piece and #piece < 80 and " (" .. piece:gsub("%s+$", "") .. ")" or "") .. ". Your changes aren't saved."
		end
		--: is(join, open_text.Join)
		open_text.open(around, coloring, join, function(text)
			if not text then return told(nil) end
			local noted, saved, scale = changes.new(), text.saved, 1
			local chosen = nil --: is(chosen, Optional(String))
			for _, one in ipairs({ "text", "tree", "table", "graph" }) do if saved.as == one then chosen = one end end
			local wanted = chosen or view_of(format.id)
			local is_large = wanted == nil and format.is_large(text.field:version())
			local is_text = wanted == "text" or is_large
			if type(saved.scale) == "number" then scale = saved.scale end
			local opened = nil --: is(opened, Optional(List(String)))
			local kept_open = saved.open
			if kept_open then
				local all = {} --: is(all, List(String))
				for _, one in ipairs(values.items(kept_open)) do if type(one) == "string" then all[#all + 1] = one end end
				opened = all
			end
			local function hint() around.say(around.is_derived and "View only" or "View only. " .. (around.key("edit") or around.label("edit")) .. ": edit") end
			local structure = structures.new({ field = text.field, language = spoken, description = around.applied and around.applied.description, choice = around.kept:choice("all"), asking = around.kept:asking(), name = around.thing.name, now_ms = around.now_ms, wake = tools.wake, say = around.say, key = around.key, opened = opened, only_looked = hint, is_derived = around.is_derived })
			local list = structure.list
			local searched = nil --: is(searched, Optional(fields.Field))

			local function rule(name)
				--: is(name, String)
				return around.seen("data", around.thing).data(scale)[name] or NONE
			end
			--: is_function(rule, { String }, { looks.Rule })
			local function field_cell(now, look)
				--: is(now, structures.Typing); is(look, looks.Rule)
				return { look = look, thing = { kind = "field", key = "typed", label = now.what == "name" and "Name" or "Value", field = now.field, done = structure.done } }
			end
			--: is_function(field_cell, { structures.Typing, looks.Rule }, { things.Cell })

			local sources = {} --: is(sources, Map(String, controls.Source))
			-- other: the current value, if it isn't one of them.
			local function options_of(all, other)
				--: is(all, List(String)); is(other, Optional(String))
				local texts = { unpack(all) } --: is(texts, List(String))
				if other then table.insert(texts, 1, other) end
				local name = table.concat(texts, "\0")
				local known = sources[name]
				if known then return known end
				local new = { count = function() return #texts end, key_at = function(i) return texts[i] end, index_of = function(key)
					for i, one in ipairs(texts) do if one == key then return i, true end end
					return 1, false
				end, name = function(key) return key end } --: is(new, controls.Source)
				sources[name] = new
				return new
			end
			--: is_function(options_of, { List(String), Optional(String) }, { controls.Source })
			local fixed_only = false
			local font_sources = {} --: is(font_sources, Map(String, controls.Source))
			-- The fonts, each written in itself. Those for code begin with the fixed-width ones, after the general ones. value: the current one, which is there in any case
			local function fonts_of(is_code, value)
				--: is(is_code, Boolean); is(value, Optional(String))
				local name = (is_code and "code " or "") .. (fixed_only and "fixed " or "") .. (value or "")
				local known = font_sources[name]
				if known then return known end
				local all, places, labels, installed = {}, {}, {}, {} --: is(all, List(String)); is(places, Map(String, Number)); is(labels, Map(String, String)); is(installed, Set(String))
				local function add(one)
					--: is(one, String)
					if not places[one] then all[#all + 1], places[one] = one, #all + 1 end
				end
				local families = families_of and families_of() or {}
				for _, one in ipairs(families) do labels[one.name], installed[one.name] = one.label, not one.is_general or nil end
				if value and not labels[value] then add(value) end
				for _, one in ipairs(families) do if one.is_general and (one.is_fixed or not fixed_only or one.name == value) then add(one.name) end end
				for _, one in ipairs(families) do if is_code and one.is_fixed then add(one.name) end end
				for _, one in ipairs(families) do if one.is_fixed or not fixed_only or one.name == value then add(one.name) end end
				local new = { count = function() return #all end, key_at = function(i) return all[i] end, index_of = function(key) return places[key] or 1, places[key] ~= nil end,
					name = function(key) return labels[key] or key end, letters = function(key) return installed[key] and key or nil end } --: is(new, controls.Source)
				font_sources[name] = new
				return new
			end
			--: is_function(fonts_of, { Boolean, Optional(String) }, { controls.Source })
			-- Shows a color next to its text.
			local function color_cell(said, look, key)
				--: is(said, String); is(look, looks.Rule); is(key, String)
				local digits = said:match("^#(%x%x%x%x%x%x)$")
				local value = digits and tonumber(digits, 16)
				if not value then return { look = look, text = said } end
				local children = { { kind = "group", key = "mark", look = swatch_of(0xff000000 + value, rule("swatch")), children = {} }, { kind = "text", key = "said", look = SAID, text = said } } --: is(children, List(things.Thing))
				local pick = around.pick_color
				if pick and structure.can_change() then children[3] = { kind = "button", key = "pick", text = "Pick from screen", press = function()
					pick(function(color) structure.pick(key, ("#%06x"):format(color % 2 ^ 24)) end)
				end } end
				return { look = look, thing = { kind = "group", key = "color", look = rule("color"), children = children } }
			end
			--: is_function(color_cell, { String, looks.Rule, String }, { things.Cell })

			-- The texts that are unfolded, by the key of their entry, with what draws them once they were seen.
			local unfolded, documents = {}, {} --: is(unfolded, Set(String)); is(documents, Map(String, Unfolded))
			local kept_unfolded = saved.unfolded
			for _, one in ipairs(kept_unfolded and values.items(kept_unfolded) or {}) do if type(one) == "string" then unfolded[one] = true end end
			local function rendered_of(line)
				--: is(line, structures.Line)
				local render, one = around.render, line.entry
				if not drawing or not render or not around.is_derived or one.kind ~= "text" or line.unset then return nil end
				-- Of derived data, what is shown is the value itself.
				return render(structure.names(line), structure.shown(one))
			end
			--: is_function(rendered_of, { structures.Line }, { Optional(way.Rendered) })
			local function fold(key, is_open)
				--: is(key, String); is(is_open, Boolean)
				unfolded[key] = is_open or nil
				local known = documents[key]
				if known and not is_open then
					known.drawn.close()
					documents[key] = nil
				end
				noted:wrote("unfolded")
				around.keep()
			end
			--: is_function(fold, { String, Boolean }, {})
			local function document_of(key)
				--: is(key, String)
				local draws = drawing
				if not draws then error("nothing draws documents here", 0) end
				local known = documents[key]
				if not known then
					local new = { drawn = draws.draw(around, function() end, "document " .. key), content = nil, worn = nil, scale = 0 } --: is(new, Unfolded)
					documents[key] = new
					known = documents[key]
				end
				local look, line = around.seen("text", around.thing).document, structure.line(key)
				if known.worn ~= look or known.scale ~= scale then
					known.worn, known.scale = look, scale
					known.drawn.wear(look, scale)
				end
				local rendered = line and rendered_of(line)
				if rendered and known.content ~= rendered.content then
					known.content = rendered.content
					known.drawn.show(rendered.content, rendered.format, function(why) if why then around.say(why) end end)
				end
				return known.drawn.shown
			end
			--: is_function(document_of, { String }, { shown.Shown })

			local function row(key)
				--: is(key, String)
				local line, now, out = structure.line(key), structure.typing(), {}
				--: is(out, List(things.Cell))
				if not line then return { { look = rule("value"), text = "" } } end
				local one, level, unset, options = line.entry, line.level, line.unset, structure.can_change() and descriptions.choices(line.type) or nil
				if one.kind == "comment" then return { { look = at_level("comment", level + 1, rule("comment").color), text = structure.shown(one) } } end
				local typed = now and now.key == key and now or nil
				noted:read("unfolded")
				local rendered = not typed and rendered_of(line) or nil
				-- The name, or the position in a list.
				local name_look, holds = at_level("name", level, nil), one.kind == "record" or one.kind == "list"
				if typed and typed.what == "name" then out[1] = field_cell(typed, name_look)
				else
					local children = {} --: is(children, List(things.Thing))
					if (holds or unset and line.is_open ~= nil) and one.count > 0 then children[1] = { kind = "group", key = "mark", look = MARKED, children = { { kind = "text", key = "sign", look = rule(line.is_open and "open" or "closed"), text = "" } } }
					elseif rendered then children[1] = { kind = "group", key = "mark", look = MARKED, children = { { kind = "text", key = "sign", look = rule(unfolded[key] and "open" or "closed"), text = "" } } } end
					local said = one.name
					children[#children + 1] = { kind = "text", key = "said", look = said and not unset and rule("said") or seen_as("said", rule("number")), text = said or one.index > 0 and tostring(one.index - 1) or "" }
					out[1] = { look = name_look, thing = { kind = "group", key = "in", look = rule("in"), children = children } }
				end
				-- The value.
				local look, is_font = rule("value"), families_of ~= nil and descriptions.is_font(line.type)
				local missing = nil --: is(missing, Optional(String))
				if typed and typed.what == "value" then out[2] = field_cell(typed, look)
				elseif one.key == "new" then out[2] = { look = look, text = "" }
				elseif rendered and unfolded[key] then out[2] = { look = look, thing = { kind = "document", key = "rendered", document = key, label = one.name or "" } }
				elseif rendered then out[2] = { look = seen_as("value", rule("much")), text = rendered.summary }
				elseif options and options[1] ~= "true" then
					local now = unset and unset.holds or not unset and structure.typed_of(one) or nil
					local is_known = false
					for _, each in ipairs(options) do is_known = is_known or each == now end
					out[2] = { look = look, thing = { kind = "group", key = "of", children = { { kind = "one_of", key = "one", label = one.name or "", source = options_of(options, not is_known and now or nil), value = now, set = function(text) if text ~= now then structure.pick(key, text) end end } } } }
				elseif is_font then
					noted:read("font list")
					local now, type_ = unset and unset.holds or not unset and structure.typed_of(one) or nil, line.type
					local is_known = false
					for _, each in ipairs(families_of and families_of() or {}) do is_known = is_known or each.name == now end
					if now and not is_known and not now:find("^~?/") then missing = "Not installed" end
					if not structure.can_change() then out[2] = { look = unset and seen_as("value", rule("much")) or look, thing = { kind = "text", key = "said", look = SAID, text = now or "not set", letters = is_known and now or nil } }
					else out[2] = { look = look, thing = { kind = "group", key = "of", look = rule("font"), children = { { kind = "one_of", key = "one", label = one.name or "Font", source = fonts_of(type_ ~= nil and type_.is == "text" and type_.format == "code font", now), value = now, set = function(text) if text ~= now then structure.pick(key, text) end end },
						{ kind = "check", key = "only", text = "Fixed-width only", checked = tostring(fixed_only), set = function(is_on)
							fixed_only = is_on
							noted:wrote("font list")
						end } } } } end
				elseif unset then
					local pale = seen_as("value", rule("much"))
					local text_ = unset.holds or line.is_open == nil and "not set" or ""
					local color = descriptions.is_color(line.type) and unset.holds
					out[2] = color and color_cell(color, pale, key) or { look = pale, text = text_ }
				elseif holds then
					local much = one.count == 0 and (one.kind == "record" and "{ }" or "[ ]") or one.count == 1 and "1 entry" or one.count .. " entries"
					if not line.is_open and one.count > 0 then much = structure.shown(one) .. "  " .. much end
					out[2] = { look = seen_as("value", rule("much")), text = much }
				elseif one.kind == "yes or no" and structure.can_change() then
					local said = structure.shown(one)
					out[2] = { look = look, thing = { kind = "check", key = "yes", text = said, checked = said:lower() == "true" and "true" or "false", set = function() structure.press(key) end } }
				elseif one.kind == "nothing" or one.kind == "yes or no" or one.kind == "number" then out[2] = { look = look, text = structure.shown(one) }
				elseif descriptions.is_color(line.type) then out[2] = color_cell(structure.shown(one), look, key)
				else out[2] = { look = look, text = structure.shown(one) } end
				local why, note = line.why or one.why or missing, one.behind
				if one.note then note = one.note .. (note and "  " .. note or "") end
				local described = around.applied and around.applied.description
				local more = described and described.note
				if more and not note and not unset and not holds then note = more(structure.names(line), structure.typed_of(one) or "") end
				if why or note then out[3] = { look = why and seen_as("note", rule("wrong")) or rule("note"), text = why or note or "" } end
				return out
			end
			--: is_function(row, { String }, { List(things.Cell) })
			-- Clicking the arrow expands or collapses the entry.
			list.o.pressed = function(key, p)
				local line = structure.line(key)
				if not line or p.shift or p.ctrl then return false end
				local folds = rendered_of(line) ~= nil
				if not folds and (line.is_open == nil or line.entry.count == 0 and not line.unset) then return false end
				local em = around.person.style(16).size * scale
				if p.x > (BEFORE + (line.level - 1) * LEVEL + MARK) * em then return false end
				if folds then fold(key, not unfolded[key]) else structure.toggle(key) end
				return true
			end
			-- Enter and the arrows fold a text that is a document, as they open a record.
			local first_key = list.o.first
			list.o.first = function(e)
				local meant = structure.active()
				local key = meant and not e.ctrl and not e.alt and not e.shift and (e.key == "enter" or e.key == "right" or e.key == "left") and meant.key
				local line = key and structure.line(key)
				if key and line and rendered_of(line) and (e.key == "enter" or (e.key == "right") ~= (unfolded[key] == true)) then
					if not e.again then fold(key, not unfolded[key]) end
					return true
				end
				return first_key ~= nil and first_key(e)
			end

			local function end_search()
				searched = nil
				noted:wrote("page")
				list:ask()
			end
			local function search()
				local own = searched or fields.new({ text = "", now_ms = around.now_ms }, nil)
				searched = own
				own.on:select_all()
				own:ask()
				noted:wrote("page")
			end
			-- The schema ------------------------------------------------------------------------------
			local found, is_getting, is_put_off, wants_more, shows_unset = nil, false, saved.no_schema == true, false, saved.unset == true --: is(found, Optional(schemas.Found))
			local tried = {} --: is(tried, Set(String))
			local function here() return not around.is_derived and schemas_.path_of(around.at()) or nil end
			--: is_function(here, {}, { Optional(String) })
			local function told_schema() end
			local function get(all, said)
				--: is(all, List(String)); is(said, Optional(String))
				if is_getting then return end
				is_getting = true
				noted:wrote("page")
				schemas_.known.get(all, function(why)
					is_getting = false
					if why then around.say(why) elseif said then around.say(said) end
					told_schema()
				end)
			end
			--: is_function(get, { List(String), Optional(String) }, {})
			-- In the text view, a Helper reads the text. read: what it has read last. described: what the tree goes by.
			local read, described, remove_helper = nil, nil, nil --: is(read, Optional(language.Doc)); is(described, Optional(descriptions.Description)); is(remove_helper, Optional(Function({}, {})))
			local function help_with_text(so)
				--: is(so, Boolean)
				local remove = remove_helper
				remove_helper, read = nil, nil
				if remove then remove() end
				if not so or around.is_derived then return end
				remove_helper = text_help(around, tools, text.field, "data"):add(helping.new({ tools = tools, description = function(_, doc)
					if read ~= doc then
						read = doc
						-- It may name another schema now.
						if not around.applied then tools.wake(told_schema, tools.now_ms()) end
					end
					return around.applied and around.applied.description or found and found.description
				end }))
			end
			--: is_function(help_with_text, { Boolean }, {})
			-- Which schema it goes by now.
			function told_schema()
				if around.applied or around.is_derived then return end
				local doc = is_text and read or not is_text and structure.doc() or nil
				if not doc then return end
				local begins, named = named_schema(spoken, doc)
				local before, now = found, schemas_.known.find(format.id, here(), begins, named)
				found = now
				if not is_text and described ~= now.description then
					described = now.description
					structure.describe(described)
				end
				local help = text.field.help
				if help and (before and before.description) ~= now.description then help:ask_again() end
				local all = {} --: is(all, List(String))
				for _, one in ipairs(now.needs) do if schemas_.known.is_always(one) and not tried[one] then tried[one], all[#all + 1] = true, one end end
				if #all > 0 then get(all, nil) end
				noted:wrote("page")
			end
			local function schema_things(sheet)
				--: is(sheet, looks.Sheet)
				local out, now = {}, found --: is(out, List(things.Thing))
				if not now or around.applied then return out end
				if is_getting then return { { kind = "text", key = "schema", look = sheet.path, text = "Downloading schema…" } } end
				if now.why then out[1] = { kind = "text", key = "schema_wrong", look = sheet.trouble, text = now.why } end
				if #now.needs == 0 or is_put_off and not wants_more or now.description and not wants_more then return out end
				-- The whole address, as asking there tells whoever is there that this file was opened.
				out[#out + 1] = { kind = "text", key = "schema", look = sheet.path, text = (now.description and "Related schemas:\n" or now.origin == "file" and "Schema named in this file: " or "Schema for files with this name: ") .. table.concat(now.needs, "\n") }
				local function button(key, text_, press)
					--: is(key, String); is(text_, String); is(press, Function({}, {}))
					out[#out + 1] = { kind = "button", key = key, look = sheet.choice, text = text_, press = press }
				end
				--: is_function(button, { String, String, Function({}, {}) }, {})
				button("schema_get", "Download", function() get(now.needs, nil) end)
				local site = schemas_.known.site(now.needs[1] or "")
				local is_one = true
				for _, one in ipairs(now.needs) do is_one = is_one and schemas_.known.site(one) == site end
				if is_one then button("schema_always", "Always download from " .. site, function()
					local why = schemas_.allow(site)
					if why then around.say(why) end
					get(now.needs, nil)
				end) end
				button("schema_everything", "Always load everything from the web", function()
					local why = schemas_.allow(nil)
					if why then around.say(why) end
					get(now.needs, nil)
				end)
				button("schema_not", "Not now", function()
					is_put_off, wants_more = true, false
					noted:wrote("page")
					around.keep()
				end)
				return out
			end
			--: is_function(schema_things, { looks.Sheet }, { List(things.Thing) })
			local function structure_page()
				local sheet, now = around.seen("data", around.thing).data(scale), searched
				local top, path, wrong, many = text.top(sheet), structure.path(), structure.wrong(), structure.mistakes()
				--: is(top, List(things.Thing))
				if now then
					top[#top + 1] = { kind = "field", key = "search", label = "Find", field = now, search = true, done = function(how)
						if how == "enter" then
							structure.find(now:text())
							now:ask()
							noted:wrote("page")
						elseif how == "escape" then end_search() end
					end }
				end
				if path ~= "" or not around.is_derived then top[#top + 1] = { kind = "text", key = "path", look = sheet.path, text = path == "" and "Whole file" or path } end
				for _, one in ipairs(schema_things(sheet)) do top[#top + 1] = one end
				local about = structure.about()
				if about then top[#top + 1] = { kind = "text", key = "about", look = sheet.path, text = about } end
				if wrong then top[#top + 1] = { kind = "text", key = "wrong", look = sheet.trouble, text = wrong } end
				if many and many > 0 then top[#top + 1] = { kind = "button", key = "next_mistake", look = sheet.choice, text = (many == 1 and "1 error" or many .. " errors") .. ": go to next", press = structure.next_mistake } end
				return { title = around.thing.name, look = sheet, top = top, main = { kind = "table", key = "all", look = sheet.table, row_look = sheet.row, name = around.thing.name, columns = { { name = "Name" }, { name = "Value" }, { name = "Note" } }, source = list.o.source, row = row, list = list } }
			end
			--: is_function(structure_page, {}, { things.Page })

			local tool = { id = "structure", stays = true, says = "Enter: edit value · Insert: add · Delete: delete · Alt+↑ ↓: move", begin = function() structure.let_change(true) end, finish = function() structure.let_change(false) end, give_up = function()
				if structure.give_up() then return true end
				if not searched then return false end
				end_search()
				return true
			end } --: is(tool, way.Tool)
			local seen = nil --: is(seen, Optional(Seen))
			local cells = { id = "cells", stays = true, says = "Enter: edit cell · Insert: add row · Delete: clear", begin = function()
				structure.let_change(true)
				if seen then seen.grid:let_change(true) end
			end, finish = function()
				local now = seen
				if now then
					now.shown:end_typing()
					now.grid:let_change(false)
				end
				structure.let_change(false)
			end, give_up = function()
				local now = seen
				if not now or not now.grid.typed then return false end
				now.grid:give_up()
				return true
			end } --: is(cells, way.Tool)
			-- What is shown as a graph: its entry's key, and the text that it was read from.
			local graph, graph_key, graph_of = nil, "", nil --: is(graph, Optional(graph_view.GraphView)); is(graph_of, Optional(String))
			local tree_tools, table_tools = { tool }, { cells } --: is(tree_tools, List(way.Tool)); is(table_tools, List(way.Tool))
			local function tools_now()
				if is_text then return text.tools end
				if graph or around.is_derived then return nil end
				return seen and table_tools or tree_tools
			end
			--: is_function(tools_now, {}, { Optional(List(way.Tool)) })
			-- The list of records that contains the active entry or is the active entry, or else the only one in the file; nil: none.
			local function list_here()
				local doc, one = structure.doc(), structure.active()
				local key = one and one.key or ""
				while key ~= "" do
					local there = structure.entry_of(key)
					if there and there.kind == "list" and records.is_table(doc, doc.inside(there.value_from, there.key)) then return key end
					key = key:match("^(.*)/") or ""
				end
				local whole = doc.inside(language.WHOLE, "")
				local top = whole.entry(1)
				if whole.count == 1 and top and top.kind == "list" and records.is_table(doc, doc.inside(top.value_from, top.key)) then return top.key end
				if records.is_table(doc, whole) then return "" end
				-- The only one in the file's top-level record.
				local found, inside = nil, whole.count == 1 and top and top.kind == "record" and doc.inside(top.value_from, top.key) or nil --: is(found, Optional(String))
				for i = 1, math.min(NEAR, inside and inside.count or 0) do
					local each = inside and inside.entry(i)
					if each and each.kind == "list" and records.is_table(doc, doc.inside(each.value_from, each.key)) then
						if found then return nil end
						found = each.key
					end
				end
				return found
			end
			--: is_function(list_here, {}, { Optional(String) })
			local history = { text = "typing", can = text.history.can, step = text.history.step, steps = text.history.steps } --: is(history, way.History)
			local view = nil --: is(view, Optional(way.View))
			local show
			-- Not in the browser, which can't draw it.
			local function graph_here()
				if format.id ~= "json" or around.link_to then return nil end
				local doc, one, chain = structure.doc(), structure.active(), {} --: is(chain, List(language.Entry))
				local key = one and one.key or ""
				while key ~= "" do
					chain[#chain + 1] = structure.entry_of(key)
					key = key:match("^(.*)/") or ""
				end
				return graph_view.find(doc, chain)
			end
			--: is_function(graph_here, {}, { Optional(language.Entry) })
			local function open_graph(one)
				--: is(one, language.Entry)
				local doc = structure.doc()
				local new, why = graph_view.read(doc, one)
				if not new then
					around.say("Can't show the graph: " .. (why or "it can't be read"))
					return false
				end
				graph_key, graph_of = one.key, doc.between(one.value_from, one.value_to)
				graph = graph_view.new({ around = around, graph = new, name = around.thing.name, wrote = function() noted:wrote("page") end })
				graph.ask()
				return true
			end
			--: is_function(open_graph, { language.Entry }, { Boolean })
			local is_ours = false
			-- key: that of the list. grid: the grid's saved state.
			local function open_list(key, grid_was)
				--: is(key, String); is(grid_was, Optional(json.Json))
				local grid = nil --: is(grid, Optional(grids.Grid))
				local own = records.new({ tools = tools, list = key, language = spoken, structure = { doc = structure.doc, entry_of = structure.entry_of, put = function(parts, after, kind)
					is_ours = true
					structure.put(parts, after, kind)
					is_ours = false
				end }, changed = function(what) if grid then grid:heard(what) end end, say = around.say })
				if not own.is_there() then return false end
				local edit = around.key("edit")
				local new = grids.new({ tools = tools, table = own.table(), writes = own.writes, saved = grid_was, say = around.say, view_only = "View only. " .. (edit and "Press " .. edit .. " to edit." or "Choose “" .. around.label("edit") .. "” to edit."), open = function(row, column)
					-- Records and lists in a cell are shown in the tree.
					local one = own.entry(row, column)
					if not one or one.kind ~= "record" and one.kind ~= "list" or one.key == row then return end
					structure.go_to(one.key)
					show("tree")
				end })
				grid = new
				new:let_change(structure.can_change())
				new.asks = true
				seen = { key = key, records = own, grid = new, choosers = grid_choosers.new(new, around), shown = grid_shown.new(new, { person = around.person, kept = around.kept, name = around.thing.name, size = LETTERS * scale, colors = function() return around.seen("table", around.thing).cells end }) }
				new:start()
				return true
			end
			--: is_function(open_list, { String, Optional(json.Json) }, { Boolean })
			-- as: "text", "tree", "table" or "graph".
			show = function(as)
				--: is(as, String)
				local now, was = view, seen
				if was and not was.shown:end_typing() then return end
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
					text.field:ask()
				end
				local was_text = is_text
				is_text, is_large, chosen = as == "text", false, as
				if is_text ~= was_text then help_with_text(is_text) end
				if now then now.tools = tools_now() end
				if as == "tree" then
					if was_text then structure.from_text() else list:ask() end
					told_schema()
				end
				noted:wrote("page")
				around.keep()
			end
			-- The text was changed by undo, or by another program.
			local is_coming, is_others = false, false
			text.field.on:follow(function()
				if is_coming then return end
				is_coming, is_others = true, not is_ours
				tools.wake(function()
					is_coming = false
					local now = seen
					if graph then
						structure.from_text()
						local one, doc = structure.entry_of(graph_key), structure.doc()
						if one and doc.between(one.value_from, one.value_to) == graph_of then return end
						if one and open_graph(one) then return noted:wrote("page") end
						return show("tree")
					end
					if not now then return told_schema() end
					if not is_others then return end
					if now.records.is_there() then now.records.read_again() else show("tree") end
				end, tools.now_ms())
			end)
			local list_was = saved.list
			if chosen == "table" and type(list_was) == "string" and open_list(list_was, saved.grid) then structure.go_to(list_was)
			elseif chosen == "graph" then
				structure.from_text()
				local one = type(saved.graph) == "string" and structure.entry_of(saved.graph) or graph_here()
				if not one or not open_graph(one) then chosen = "tree" end
			elseif is_text then text.field:ask() else structure.from_text() end
			structure.show_unset(shows_unset)
			if is_text then help_with_text(true) end
			told_schema()
			local stop_following = schemas_.follow(told_schema)
			history.can = function(is_forth)
				if not text.history.can(is_forth) then return false end
				local on = text.field.on
				local all = is_forth and on.undone or on.done
				local last = all[#all]
				-- Kinds of typing are single words; other kinds are descriptions.
				history.text = last and open_text.step_text(last.kind) or "typing"
				return true
			end
			history.step = function(is_forth)
				structure.give_up()
				local now = seen
				if now then
					now.grid:give_up()
					return text.history.step(is_forth)
				end
				if not is_text then structure.to_text() end
				local is_done = text.history.step(is_forth)
				if not is_text then structure.from_text() end
				return is_done
			end

			local made = { page = function()
				noted:read("page")
				local now = seen
				if now then
					now.grid.changes:read("about")
					local data_sheet = around.seen("data", around.thing).data(scale)
					local top, path = text.top(data_sheet), structure.path()
					top[#top + 1] = { kind = "text", key = "path", look = data_sheet.path, text = path == "" and "Whole file" or path }
					return { title = around.thing.name, look = around.seen("table", around.thing).table(scale), top = top, main = { kind = "document", key = "cells", document = "table", label = around.thing.name } }
				end
				local drawn = graph
				if drawn then
					local sheet = around.seen("data", around.thing).data(scale)
					return drawn.page(sheet, around.seen("table", around.thing).cells, text.top(sheet))
				end
				if not is_text then return structure_page() end
				local sheet = around.seen("text", around.thing).text(scale)
				local above = schema_things(around.seen("data", around.thing).data(scale))
				if is_large then
					above[#above + 1] = { kind = "text", key = "large", look = sheet.trouble, text = "Large file: opened as text." }
					above[#above + 1] = { kind = "button", key = "as_tree", look = sheet.choice, text = around.label("as_structure"), press = function() show("tree") end }
				end
				return text.page(sheet, above)
			end, documents = function(name)
				if name ~= "table" then return document_of(name) end
				local now = seen
				if not now then error("there is no table", 0) end
				return now.shown
			end, point = function(box_of, x, y)
				local now, box = seen, box_of(function(path) return path:find("/grid$") ~= nil end)
				if not now or not box or x < box.x or y < box.y or x >= box.x + box.w or y >= box.y + box.h then return end
				now.shown:end_typing()
				now.shown:point_at(x - box.x, y - box.y)
			end, size = function()
				local now = seen
				if now then
					local w, h = now.shown:natural()
					return math.floor(math.max(WIDE, math.min(MOST_WIDE, w + AROUND))), math.floor(math.max(LEAST_HIGH, math.min(MOST_HIGH, h + AROUND)))
				end
				if graph then return GRAPH_WIDE, MOST_HIGH end
				local lines, source = 1, list.o.source
				for i = 1, math.min(source.count(), 40) do
					local key = source.key_at(i)
					local line = key and structure.line(key)
					lines = lines + (line and (line.entry.why or line.entry.behind or line.entry.note) and 1.75 or 1)
				end
				if structure.mistakes() ~= 0 then lines = lines + 2 end
				local high = lines * around.person.style(16).size * 1.75 + AROUND
				return WIDE, math.floor(math.max(LEAST_HIGH, math.min(MOST_HIGH, high)))
			end, close = function(tell)
				local now = seen
				if now then
					now.shown:end_typing()
					now.grid:end_cut(nil)
				end
				stop_following()
				for _, one in pairs(documents) do one.drawn.close() end
				structure.close()
				text.field:help_with(nil)
				text.close(tell)
			end, closing = text.closing, is_shared = text.is_shared, unsaved = text.unsaved, notes = function()
				noted:read("page")
				if not is_text then return nil, false end
				return text_place(around, text.field)
			end, text = function()
				if not is_text then structure.to_text() end
				return text.field
			end, out = function()
				if not is_text then structure.to_text() end
				local open_now = {} --: is(open_now, List(json.Json))
				-- In the text view, the text isn't parsed just for this.
				for i, key in ipairs(is_text and opened or structure.out()) do open_now[i] = key end
				local fields_, now = { scale = scale, as = chosen, open = { is = "list", items = open_now } }, seen --: is(fields_, Map(String, json.Json))
				if now then fields_.list, fields_.grid = now.key, now.grid:out() end
				local folded_out = {} --: is(folded_out, List(json.Json))
				for key in pairs(unfolded) do folded_out[#folded_out + 1] = key end
				table.sort(folded_out, function(a, b) return tostring(a) < tostring(b) end)
				if #folded_out > 0 then fields_.unfolded = { is = "list", items = folded_out } end
				if graph then fields_.graph = graph_key end
				if is_put_off then fields_.no_schema = true end
				if shows_unset then fields_.unset = true end
				return text.out(fields_)
			end, actions = function()
				local out, of_text = {}, {} --: is(out, List(invoking.Action)); is(of_text, Set(String))
				if not is_text then for _, one in ipairs(typing.actions(text.field)) do of_text[one.id] = true end end
				for _, one in ipairs(text.actions()) do if not of_text[one.id] then out[#out + 1] = one end end
				local function add(id, run)
					--: is(id, String); is(run, Function({}, {}))
					out[#out + 1] = { id = id, needs = {}, run = function(_, context)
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
							now.shown:end_typing()
							return run(given, context)
						end
					end
				end
				local function add_schema_actions()
					local about, path = found, here()
					if not about or around.applied then return end
					if #about.needs > 0 and (about.description or is_put_off) and not wants_more then add("more_schemas", function()
						wants_more = true
						noted:wrote("page")
					end) end
					if #about.uses > 0 then add("update_schema", function() get(about.uses, "Schema updated") end) end
					if not path then return end
					out[#out + 1] = { id = "choose_schema", needs = { { name = "text", wants = "text" } }, run = function(given, context)
						local address = given.text
						if type(address) == "string" and address:find("%S") then
							local why, now_ = schemas_.choose(path, (address:gsub("^%s+", ""):gsub("%s+$", ""))), found
							is_put_off = false
							if why then around.say(why) elseif now_ and now_.origin == "file" then around.say("The schema named in the file takes precedence.") end
						end
						context.finish()
					end }
					if schemas_.is_chosen(path) then add("remove_schema", function()
						local why = schemas_.choose(path, nil)
						if why then around.say(why) end
					end) end
				end
				if is_text then add_schema_actions() end
				if is_text or now then
					add("as_structure", function() show("tree") end)
					if now then add("as_text", function() show("text") end) end
					if now then grid_actions.add(out, now.grid, now.shown, around) end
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
						around.keep()
					end)
				end
				add_schema_actions()
				if one and one.kind ~= "comment" then add("copy_value", function()
					around.copy(selections.text(structure.value_of(one)))
					around.say("Copied: " .. structure.title(one))
				end) end
				if one then add("copy_entry_path", function()
					around.copy(selections.text(structure.path()))
					around.say("Copied: " .. structure.path())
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
				if not one or one.kind == "comment" then return out end
				if one.kind ~= "record" and one.kind ~= "list" then
					add("change_value", function() structure.change("value") end)
					if one.kind ~= "text" then add("make_text", function() structure.make("text") end) end
					if one.kind == "text" and structure.can_be(one, "number") then add("make_number", function() structure.make("number") end) end
				end
				if one.name then add("change_name", function() structure.change("name") end) end
				add("entry_up", function() structure.move(-1) end)
				add("entry_down", function() structure.move(1) end)
				return out
			end, choosers = function()
				noted:read("page")
				return seen and seen.choosers() or {}
			end, label = function(id)
				local now = seen
				if now then return grid_actions.label(id, now.grid) end
				return id == "remove_entry" and structure.removing() or nil
			end, tools = tools_now(), history = history, large = function() return graph and graph.large() end, cancel = function() return graph ~= nil and graph.end_search() end, zoom = function(by)
				if graph then
					if by then graph.plane:by(by) else graph.plane:be_original() end
					return
				end
				scale = by and math.max(0.5, math.min(4, scale * by)) or 1
				if seen then seen.shown:resize(LETTERS * scale) end
				noted:wrote("page")
				around.keep()
			end, is_paper = true, looked = text.looked, reload = text.reload, shows_as = function() return is_text and "as_text" or graph and "as_graph" or not seen and "as_structure" or nil end, default_of = function(id)
				local value, setting_of = id == "as_structure" and "tree" or id == "as_text" and "text" or nil, around.view_setting
				local setting = setting_of and setting_of(format.id)
				if not value or not setting then return nil end
				local usual = setting.value or format.is_large(text.field:version()) and "text" or "tree"
				local out = { label = format.label, is_now = usual == value, set = function() setting.set(value) end } --: is(out, way.Default)
				return out
			end } --: is(made, way.View)
			view = made
			told(made)
		end)
	end
	local own = { id = "data", shows = "files.file.File", open = open } --: is(own, way.Way)
	return own
end
