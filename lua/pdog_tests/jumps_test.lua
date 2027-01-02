-- Going to a definition and to uses, and back (ui.field_help, pdog.text_navigation), with a LanguageAssistant that is made up here.
local fields = require("ui.text_field")
local jumps = require("pdog.text_navigation")
local results = require("results")
local text_help = require("pdog.text_help")
local support = ...
local eq = support.eq
local T = {}

local TEXTS = { ["/p/a"] = "use name\nname again\n", ["/p/b"] = "the name\n" }
-- places: what the LanguageAssistant finds. trouble: it can't open texts, because of this
local function world(places, trouble)
	local own, waiting, now = { said = {}, open = {}, opened = 0, asked = 0 }, {}, 0
	local tools = { now_ms = function() return now end, schedule = function(act, at) waiting[act] = at end }
	function own.run(ms)
		local ends = now + ms
		while true do
			local first
			for act, at in pairs(waiting) do if at <= ends and (not first or at < waiting[first]) then first = act end end
			if not first then break end
			now = math.max(now, waiting[first])
			waiting[first] = nil
			first()
		end
		now = ends
	end
	local function opened(content)
		local function find(at, told)
			own.asked = own.asked + 1
			return results.deliver_later(tools, told, results.success(places))
		end
		return { relative_path = "a", content = content, list_problems = function(told) return results.deliver_later(tools, told, results.success({})) end, replace_content = function(new, told) return results.deliver_later(tools, told, results.success(opened(new))) end,
			close = function(told) return results.deliver_later(tools, told, results.success_without_value) end, find_definitions = find, find_references = find }
	end
	local helper = { open = function(text, told)
		own.opened = own.opened + 1
		return results.deliver_later(tools, told, trouble and results.failed(trouble) or results.success(opened(text.content)))
	end, close = function(told) return results.deliver_later(tools, told, results.success_without_value) end }
	local files_of
	function own.show(path)
		local there = own.open[path]
		if there then return there end
		local field = fields.new({ text = TEXTS[path], is_multiline = true, is_editable = false, now_ms = tools.now_ms }, nil)
		own.open[path] = field
		text_help({ resource = { name = path:match("[^/]*$") }, files = files_of(path), show_message = function(text) own.said[#own.said + 1] = text end, choose_among = function(title, items) own.list = { title = title, items = items } end,
			get_theme = function() return { help = { problems = true, completion = true, explanations = true } } end }, tools, field, "text"):add_assistant(helper, path:sub(4), "/p", true)
		return field
	end
	function files_of(path)
		return { path = path, open = function(other, place, told)
			local field = own.show(other)
			field:select_quoted_text(place)
			told(field)
		end }
	end
	function own.go(path, is_forth)
		local act = jumps.revisit(own.open[path], files_of(path), is_forth)
		if act then act() end
		return act ~= nil
	end
	return own
end
local function place(name, from, line, text) return { relative_path = name, start_byte = from, end_byte = from + 4, source_excerpt = { line_number = line, line_text = text, name_text = "name" } } end
local function selected(field) return field.edited_text:selected_text() .. " " .. (field:get_selection()) end

T.one_place_in_another_file_and_back = function()
	local own = world({ place("b", 4, 1, "the name") })
	local a = own.show("/p/a")
	own.run(5000)
	eq(own.opened, 0, "an assistant that waits isn't handed a text that is only read")
	a.edited_text:select(5, 5)
	eq(own.go("/p/a", false), false, "nowhere to go back to")
	a.help:go_to_definition()
	own.run(100)
	eq(selected(own.open["/p/b"]), "name 4", "the definition")
	a.edited_text:select(0, 0)
	eq(own.go("/p/b", false), true, "back")
	eq(selected(a), "name 4", "where it was asked")
	eq(own.go("/p/b", false), false, "only once")
	eq(own.go("/p/a", true), true, "forth")
	eq(selected(own.open["/p/b"]), "name 4", "there again")
end

T.several_places_are_a_list = function()
	local own = world({ place("a", 4, 1, "use name"), place("a", 9, 2, "\tname again"), place("b", 4, 1, "the name") })
	local a = own.show("/p/a")
	a.edited_text:select(5, 5)
	a.help:list_uses()
	own.run(100)
	local shown = {}
	for i, one in ipairs(own.list.items) do shown[i] = one.label .. " | " .. one.secondary_text end
	eq(own.list.title .. "\n" .. table.concat(shown, "\n"), "Uses\nuse name | a · Line 1\nname again | a · Line 2\nthe name | b · Line 1", "the list")
	own.list.items[2].run()
	eq(selected(a), "name 9", "in the same text")
	eq(own.go("/p/a", false), true, "back")
	eq(selected(a), "name 4", "where it was asked")
end

T.why_nothing_is_found = function()
	local own = world({})
	own.show("/p/a").help:go_to_definition()
	own.run(100)
	eq(own.said[1], "No definition found", "none")
	own = world({}, "It isn't installed")
	own.show("/p/a").help:list_uses()
	own.run(100)
	eq(own.said[1], "It isn't installed", "why")
end

return T
