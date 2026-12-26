-- A file with data is what is in it: a tree of entries, or its text, which are two views of one open text (everything.open_text), so that both have one undo and one Save.
--
--   data(coloring, view_of) -> a Way. coloring: as open_text.open has it. view_of(format): whether the person wants files of that format as a "tree" or as "text"; nil: as a tree, unless it's too large to be changed quickly there. What was chosen for
--     a file is remembered with its window
local changes = require("things.changes")
local controls = require("ui.control")
local descriptions = require("data.description")
local fields = require("ui.field")
local invoking = require("actions.invoking")
local json = require("web.json")
local language = require("data.language")
local languages = require("data.languages")
local looks = require("ui.looks")
local open_text = require("everything.open_text")
local selections = require("window.selections")
local settings = require("data.setting")
local structures = require("data.structure")
local things = require("ui.things")
local values = require("web.values")
local way = require("everything.way")

--: local Entry = language.Entry

-- Logical pixels.
local WIDE, LEAST_HIGH, MOST_HIGH, AROUND = 640, 120, 640, 72
-- Heights of the text: how much further in a level is, what is before the name of the first one, and how wide the mark before that is.
local LEVEL, BEFORE, MARK = 1.125, 0.5, 1
local NONE = {} --: is(NONE, looks.Rule)

local SAID = { name = "said" } --: is(SAID, looks.Rule)
local swatches = {} --: is(swatches, Map(looks.Rule, Map(Number, looks.Rule)))
local function swatch_of(color, rule)
	--: is(color, Number); is(rule, looks.Rule)
	local all = swatches[rule] or {} --: is(all, Map(Number, looks.Rule))
	swatches[rule] = all
	local known = all[color]
	if known then return known end
	local new = { name = "mark", least_h = rule.least_h, most_h = rule.most_h, line = rule.line, round = rule.round, fill = looks.color(("swatch-%06x"):format(color % 2 ^ 24), color) } --: is(new, looks.Rule)
	all[color] = new
	return new
end
--: is_function(swatch_of, { Number, looks.Rule }, { looks.Rule })

local MARKED = { name = "mark" } --: is(MARKED, looks.Rule)
-- A rule in the place of another one. Each is made once, as another table is another rule.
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

-- Rules that are the same at each level but for how far in they are.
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

return function(coloring, view_of)
	--: is(coloring, open_text.Coloring); is(view_of, Function({ String }, { Optional(String) }))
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
			return nil, "Another program also changed " .. name .. (piece and #piece < 80 and " (" .. piece:gsub("%s+$", "") .. ")" or "") .. ". Your changes aren't saved."
		end
		--: is(join, open_text.Join)
		open_text.open(around, coloring, join, function(text)
			if not text then return told(nil) end
			local noted, saved, scale = changes.new(), text.saved, 1
			local chosen = nil --: is(chosen, Optional(String))
			for _, one in ipairs({ "text", "tree" }) do if saved.as == one then chosen = one end end
			local wanted = chosen or view_of(format.id)
			local is_large = wanted == nil and #text.begun > format.most_bytes
			local is_text = wanted == "text" or is_large
			if type(saved.scale) == "number" then scale = saved.scale end
			local opened = nil --: is(opened, Optional(List(String)))
			local kept_open = saved.open
			if kept_open then
				local all = {} --: is(all, List(String))
				for _, one in ipairs(values.items(kept_open)) do if type(one) == "string" then all[#all + 1] = one end end
				opened = all
			end
			local function hint() around.say("View only. " .. (around.key("edit") or around.label("edit")) .. ": edit") end
			local structure = structures.new({ field = text.field, language = spoken, description = around.applied and around.applied.description, choice = around.kept:choice("all"), asking = around.kept:asking(), name = around.thing.name, now_ms = around.now_ms, say = around.say, key = around.key, opened = opened, only_looked = hint })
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
			-- other: what holds now, if it's none of them.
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
			-- A color beside how it's written.
			local function color_cell(said, look)
				--: is(said, String); is(look, looks.Rule)
				local digits = said:match("^#(%x%x%x%x%x%x)$")
				local value = digits and tonumber(digits, 16)
				if not value then return { look = look, text = said } end
				return { look = look, thing = { kind = "group", key = "color", look = rule("in"), children = { { kind = "group", key = "mark", look = swatch_of(0xff000000 + value, rule("swatch")), children = {} }, { kind = "text", key = "said", look = SAID, text = said } } } }
			end
			--: is_function(color_cell, { String, looks.Rule }, { things.Cell })

			local function row(key)
				--: is(key, String)
				local line, now, out = structure.line(key), structure.typing(), {}
				--: is(out, List(things.Cell))
				if not line then return { { look = rule("value"), text = "" } } end
				local one, level, unset, options = line.entry, line.level, line.unset, structure.can_change() and descriptions.choices(line.type) or nil
				if one.kind == "comment" then return { { look = at_level("comment", level + 1, rule("comment").color), text = structure.shown(one) } } end
				local typed = now and now.key == key and now or nil
				-- The name, or where it is in a list.
				local name_look, holds = at_level("name", level, nil), one.kind == "record" or one.kind == "list"
				if typed and typed.what == "name" then out[1] = field_cell(typed, name_look)
				else
					local children = {} --: is(children, List(things.Thing))
					if (holds or unset and line.is_open ~= nil) and one.count > 0 then children[1] = { kind = "group", key = "mark", look = MARKED, children = { { kind = "text", key = "sign", look = rule(line.is_open and "open" or "closed"), text = "" } } } end
					local said = one.name
					children[#children + 1] = { kind = "text", key = "said", look = said and not unset and rule("said") or seen_as("said", rule("number")), text = said or one.index > 0 and tostring(one.index - 1) or "" }
					out[1] = { look = name_look, thing = { kind = "group", key = "in", look = rule("in"), children = children } }
				end
				-- The value.
				local look = rule("value")
				if typed and typed.what == "value" then out[2] = field_cell(typed, look)
				elseif one.key == "new" then out[2] = { look = look, text = "" }
				elseif options and options[1] ~= "true" then
					local now = unset and unset.holds or not unset and structure.typed_of(one) or nil
					local is_known = false
					for _, each in ipairs(options) do is_known = is_known or each == now end
					out[2] = { look = look, thing = { kind = "group", key = "of", children = { { kind = "one_of", key = "one", label = one.name or "", source = options_of(options, not is_known and now or nil), value = now, set = function(text) if text ~= now then structure.pick(key, text) end end } } } }
				elseif unset then
					local pale = seen_as("value", rule("much"))
					local text_ = unset.holds or line.is_open == nil and "not set" or ""
					local color = descriptions.is_color(line.type) and unset.holds
					out[2] = color and color_cell(color, pale) or { look = pale, text = text_ }
				elseif holds then
					local much = one.count == 0 and (one.kind == "record" and "{ }" or "[ ]") or one.count == 1 and "1 entry" or one.count .. " entries"
					if not line.is_open and one.count > 0 then much = structure.shown(one) .. "  " .. much end
					out[2] = { look = seen_as("value", rule("much")), text = much }
				elseif one.kind == "yes or no" and structure.can_change() then
					local said = structure.shown(one)
					out[2] = { look = look, thing = { kind = "check", key = "yes", text = said, checked = said:lower() == "true" and "true" or "false", set = function() structure.press(key) end } }
				elseif one.kind == "nothing" or one.kind == "yes or no" or one.kind == "number" then out[2] = { look = look, text = structure.shown(one) }
				elseif descriptions.is_color(line.type) then out[2] = color_cell(structure.shown(one), look)
				else out[2] = { look = look, text = structure.shown(one) } end
				local why, note = line.why or one.why, one.behind
				if one.note then note = one.note .. (note and "  " .. note or "") end
				if why or note then out[3] = { look = why and seen_as("note", rule("wrong")) or rule("note"), text = why or note or "" } end
				return out
			end
			--: is_function(row, { String }, { List(things.Cell) })
			-- A press on the mark opens and closes.
			list.o.pressed = function(key, p)
				local line = structure.line(key)
				if not line or line.entry.count == 0 or p.shift or p.ctrl then return false end
				local em = around.person.style(16).size * scale
				if p.x > (BEFORE + (line.level - 1) * LEVEL + MARK) * em then return false end
				structure.toggle(key)
				return true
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
				top[#top + 1] = { kind = "text", key = "path", look = sheet.path, text = path == "" and "Whole file" or path }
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
			local tools = { tool } --: is(tools, List(way.Tool))
			local history = { text = "typing", can = text.history.can, step = text.history.step } --: is(history, way.History)
			local view = nil --: is(view, Optional(way.View))
			local function show(as_text)
				--: is(as_text, Boolean)
				local now = view
				if as_text then
					around.edited(false)
					opened = structure.out()
					structure.to_text()
					searched = nil
					text.field:ask()
				end
				is_text, is_large, chosen = as_text, false, as_text and "text" or "tree"
				if now then now.tools = not as_text and tools or nil end
				if not as_text then structure.from_text() end
				noted:wrote("page")
				around.keep()
			end
			if is_text then text.field:ask() else structure.from_text() end
			history.can = function(is_forth)
				if not text.history.can(is_forth) then return false end
				local on = text.field.on
				local all = is_forth and on.undone or on.done
				local last = all[#all]
				-- What is typed is of kinds of one word; all else says what was done.
				history.text = last and last.kind:find(" ", 1, true) and last.kind or last and last.kind == "pasting" and "paste" or "typing"
				return true
			end
			history.step = function(is_forth)
				structure.give_up()
				if not is_text then structure.to_text() end
				text.history.step(is_forth)
				if not is_text then structure.from_text() end
			end

			local made = { page = function()
				noted:read("page")
				if not is_text then return structure_page() end
				local sheet = around.seen("text", around.thing).text(scale)
				return text.page(sheet, is_large and { { kind = "text", key = "large", look = sheet.trouble, text = "Opened as text, as changes in the tree are slow in a file this large." }, { kind = "button", key = "as_tree", look = sheet.choice, text = around.label("as_structure"), press = function() show(false) end } } or {})
			end, size = function()
				local lines, source = 1, list.o.source
				for i = 1, math.min(source.count(), 40) do
					local key = source.key_at(i)
					local line = key and structure.line(key)
					lines = lines + (line and (line.entry.why or line.entry.behind or line.entry.note) and 1.75 or 1)
				end
				if structure.mistakes() ~= 0 then lines = lines + 2 end
				local high = lines * around.person.style(16).size * 1.75 + AROUND
				return WIDE, math.floor(math.max(LEAST_HIGH, math.min(MOST_HIGH, high)))
			end, close = text.close, closing = text.closing, unsaved = text.unsaved, out = function()
				if not is_text then structure.to_text() end
				local open_now = {} --: is(open_now, List(json.Json))
				-- As text it isn't read, only to say this.
				for i, key in ipairs(is_text and opened or structure.out()) do open_now[i] = key end
				return text.out({ scale = scale, as = chosen, open = { is = "list", items = open_now } })
			end, actions = function()
				local out = text.actions()
				local function add(id, run)
					--: is(id, String); is(run, Function({}, {}))
					out[#out + 1] = { id = id, needs = {}, run = function(_, context)
						run()
						context.finish()
					end }
				end
				if is_text then
					add("as_structure", function() show(false) end)
					return out
				end
				local one, can = structure.active(), structure.can_change()
				add("as_text", function() show(true) end)
				add("find_entry", search)
				if structure.mistakes() ~= 0 then add("next_mistake", structure.next_mistake) end
				if one then add("copy_entry_path", function()
					around.copy(selections.text(structure.path()))
					around.say("Copied: " .. structure.path())
				end) end
				if not can then return out end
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
			end, label = function(id) return id == "remove_entry" and structure.removing() or nil end, tools = not is_text and tools or nil, history = history, zoom = function(by)
				scale = by and math.max(0.5, math.min(4, scale * by)) or 1
				noted:wrote("page")
				around.keep()
			end, is_paper = true, looked = text.looked, reload = text.reload } --: is(made, way.View)
			view = made
			told(made)
		end)
	end
	local own = { id = "data", shows = "files.file.File", open = open } --: is(own, way.Way)
	return own
end
