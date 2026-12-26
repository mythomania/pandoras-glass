-- Help while somebody writes a file with data as text: what is wrong in it, which names and values can be there, and what they are for.
--
--   helping.new({ tools, description }) -> a helper.Helper for the files that data.languages knows. description(name, doc): what is known of what can be in that file (data.description), which is read as doc (data.language), or nil; asked anew each time, as a schema can come later
--
-- It works in slices of SLICE_MS. All names and choices that begin with what is typed are told, however many there are.
local descriptions = require("data.description")
local helpers = require("writing.helper")
local language = require("data.language")
local languages = require("data.languages")
local parts = require("data.parts")
local pieces = require("text.pieces")
local results = require("results")
local rules = require("data.rules")
local types = require("net.types")

local M = {}

--: Options = { tools = results.Tools, description = Function({ String, language.Doc }, { Optional(descriptions.Description) }) }
--: local Doc = language.Doc
--: local Entry = language.Entry
--: local Type = types.Type
--: local Pause = Function({}, {})
-- What is known of a place: the entry there, what it's in and what that may have, and what it may be itself.
--: Known = { entry = Entry, inside = language.Inside, within = Optional(Type), type = Optional(Type), about = Optional(String) }

local SLICE_MS = 4
-- More choices than this aren't offered as fixes.
local MOST_FIXES = 12
local OLD = "this text was changed or closed since"

-- What stands between a name and its value; "=" in all others.
local BETWEEN = { json = ": ", jsonl = ": ", jsonc = ": ", yaml = ": ", toml = " = " } --: is(BETWEEN, Map(String, String))
local function name_source(id, name)
	--: is(id, String); is(name, String)
	if id == "yaml" and name:find("^[%a_$][%w_$./-]*$") or id == "toml" and name:find("^[%w_-]+$") or not BETWEEN[id] then return name end
	return parts.quoted(name)
end
--: is_function(name_source, { String, String }, { String })

-- Where two texts begin and end to differ: from, to in the first, and the text that the second has there.
local function difference(a, b)
	--: is(a, String); is(b, String)
	local most = math.min(#a, #b)
	local function same(at, count)
		--: is(at, Function({ Number }, { Boolean })); is(count, Number)
		local low, high = 0, count
		while low < high do
			local middle = math.floor((low + high + 1) / 2)
			if at(middle) then low = middle else high = middle - 1 end
		end
		return low
	end
	--: is_function(same, { Function({ Number }, { Boolean }), Number }, { Number })
	local from = same(function(n) return a:sub(1, n) == b:sub(1, n) end, most)
	local behind = same(function(n) return a:sub(#a - n + 1) == b:sub(#b - n + 1) end, most - from)
	return { from_byte = from, to_byte = #a - behind, text = b:sub(from + 1, #b - behind) }
end
--: is_function(difference, { String, String }, { helpers.TextEdit })

function M.new(o)
	--: is(o, Options)
	local tools, is_closed = o.tools, false
	-- Does it in slices, and tells what comes out.
	local function sliced(work, told)
		--: is(work, Function({ Pause }, { results.Result(T) })); is(told, results.Told(T))
		local is_stopped, ends_ms, result = false, 0, nil --: is(result, Optional(results.Result(T)))
		local go_on = in_pieces(function(pause)
			result = work(function() if tools.now_ms() >= ends_ms then pause() end end)
		end)
		local function go()
			if is_stopped then return told({ is = "stopped" }) end
			ends_ms = tools.now_ms() + SLICE_MS
			if not go_on() then return tools.wake(go, tools.now_ms()) end
			told(result or { is = "failed", why = "nothing came out" })
		end
		--: is_function(go, {}, {})
		tools.wake(go, tools.now_ms())
		return { stop = function() is_stopped = true end, follow_progress = nil }
	end
	--: is_function(sliced, { Function({ Pause }, { results.Result(T) }), results.Told(T) }, { results.Running })

	local function text_of(name, format, content, doc)
		--: is(name, String); is(format, languages.Format); is(content, String); is(doc, Doc)
		local spoken, is_old = format.language, false
		local function rules_now() return rules.new(spoken, o.description(name, doc)) end
		--: is_function(rules_now, {}, { rules.Rules })
		-- The way to the entry that `is_it` holds for, among those around a byte.
		local function known_at(now, at, own_rules, is_it)
			--: is(now, Doc); is(at, Number); is(own_rules, rules.Rules); is(is_it, Function({ Entry }, { Boolean }))
			local inside, type_ = now.inside(language.WHOLE, ""), own_rules.top()
			for _, one in ipairs(now.around(at)) do
				local within = own_rules.within(now, inside, type_)
				local own_type, about = own_rules.child(inside, within, one.name)
				if is_it(one) then return { entry = one, inside = inside, within = within, type = own_type, about = about } end
				if not language.holds_others(one) then return nil end
				inside, type_ = now.inside(one.value_from, one.key), own_type
			end
			return nil
		end
		--: is_function(known_at, { Doc, Number, rules.Rules, Function({ Entry }, { Boolean }) }, { Optional(Known) })
		-- At most to the end of the line, and at least one byte where there is one.
		local function place(from, to)
			--: is(from, Number); is(to, Number)
			local ends = doc.between(from, math.min(to, from + 400)):find("[\r\n]")
			if ends and ends > 1 then to = from + ends - 1 end
			if to > from then return from, to end
			return from, math.min(from + 1, #content)
		end
		--: is_function(place, { Number, Number }, { Number, Number })
		local function problem_of(one)
			--: is(one, rules.Found)
			local entry, type_ = one.entry, one.type
			local from, to = one.at, one.at
			if not entry then
				for _, each in ipairs(doc.around(one.at)) do if each.value_from == one.at then entry = each end end
			end
			if entry then
				local is_name = entry.name ~= nil and entry.name_to > entry.name_from and entry.kind ~= "mistake" and (language.holds_others(entry) or not type_)
				if is_name then from, to = entry.name_from, entry.name_to
				elseif not language.holds_others(entry) then from, to = entry.value_from, entry.value_to end
			end
			from, to = place(from, to)
			local choices, fixes = type_ and descriptions.choices(type_) or nil, {} --: is(fixes, List(helpers.Fix))
			if choices and type_ and entry and #choices <= MOST_FIXES then
				for _, choice in ipairs(choices) do
					local source = spoken.source_of(choice, descriptions.kind(type_))
					if source then fixes[#fixes + 1] = { title = "Change to " .. choice, changes = { { name = name, from_byte = entry.value_from, to_byte = entry.value_to, text = source } } } end
				end
			end
			return { from_byte = from, to_byte = to, kind = one.entry and "doubt" or "mistake", message = one.why, list_fixes = function(told) return results.later(tools, told, results.done(fixes)) end }
		end
		--: is_function(problem_of, { rules.Found }, { helpers.Problem })

		-- Which bytes a name or value takes the place of that is chosen at this byte: the one there, or as much of a word as there is.
		local function replaced(at)
			--: is(at, Number)
			for _, one in ipairs(doc.around(at)) do
				if one.name and one.name_from <= at and at <= one.name_to and one.name_to > one.name_from and one.kind ~= "mistake" then return one.name_from, one.name_to end
				if not language.holds_others(one) and one.kind ~= "mistake" and one.kind ~= "comment" and one.value_from <= at and at <= one.value_to then return one.value_from, one.value_to end
			end
			local begins, ends = math.max(0, at - 400), math.min(#content, at + 400)
			local before, after = doc.between(begins, at), doc.between(at, ends)
			local word = before:match("[\"']?[%w_$@./-]*$") or ""
			-- In a list, or before a value, what is there isn't a word yet.
			if word == "-" then word = "" end
			local rest = after:match("^[%w_$@./-]*") or ""
			local quote = word:match("^[\"']")
			if quote and after:sub(#rest + 1, #rest + 1) == quote then rest = rest .. quote end
			return at - #word, at + #rest
		end
		--: is_function(replaced, { Number }, { Number, Number })
		local function completions(at, pause)
			--: is(at, Number); is(pause, Pause)
			local own_rules, out = rules_now(), {} --: is(out, List(helpers.Completion))
			if not own_rules.top() then return out end
			local from, to = replaced(at)
			local typed = content:sub(from + 1, at):gsub("^[\"']", ""):lower()
			-- Something that isn't in the text is put there, and read: so it's known what can be there also while something is missing.
			local mark = "x0"
			while content:find(mark, 1, true) do mark = mark .. "0" end
			local between = BETWEEN[format.id] or "="
			local value_of = spoken.source_of(mark, "text") or mark
			local function add(label, source, about)
				--: is(label, String); is(source, String); is(about, Optional(String))
				if label:sub(1, #typed):lower() ~= typed then return end
				out[#out + 1] = { label = label, explanation = about, changes = { { name = name, from_byte = from, to_byte = to, text = source } } }
			end
			--: is_function(add, { String, String, Optional(String) }, {})
			local function look(source, wants_name, behind)
				--: is(source, String); is(wants_name, Boolean); is(behind, String)
				local new = pieces.replaced(doc.content, from, to, source)
				local now = spoken.read(new, { doc = doc, from = from, to = to, by = #source - (to - from) }, pause)
				local known = known_at(now, from, own_rules, function(one)
					-- Files with a name in each line can have one without a value, too; whoever chooses it wants to go on with that.
					local is_whole = BETWEEN[format.id] ~= nil or behind ~= "" or doc.between(to, math.min(#content, to + 80)):find("^[\"' \t]*[%]:=]") ~= nil
					if one.kind == "mistake" or one.name == mark and not is_whole then return false end
					return one.name == mark or not wants_name and one.kind == "text" and (spoken.typed_of(now, one)) == mark
				end)
				if not known then return false end
				if known.entry.name ~= mark then
					local type_ = known.type
					for _, choice in ipairs(descriptions.choices(type_) or {}) do
						local own = type_ and spoken.source_of(choice, descriptions.kind(type_))
						if own then add(choice, own, nil) end
					end
					return true
				end
				local inside = known.inside
				for _, field in ipairs(descriptions.fields(known.within)) do
					pause()
					local key = inside.key .. "/" .. field.name:gsub("~", "~0"):gsub("/", "~1")
					if not inside.item_of(key) then add(field.name, name_source(format.id, field.name) .. behind, field.about) end
				end
				return true
			end
			--: is_function(look, { String, Boolean, String }, { Boolean })
			local name_there = name_source(format.id, mark)
			-- With a name in front of a value, that is all there is to it. What isn't one can be a value, or a name whose value doesn't follow yet.
			if not look(name_there, true, "") then
				look(value_of, false, "")
				look(name_there .. between .. value_of, true, between)
			end
			return out
		end
		--: is_function(completions, { Number, Pause }, { List(helpers.Completion) })
		local function explanation(at)
			--: is(at, Number)
			local own_rules = rules_now()
			local known = known_at(doc, at, own_rules, function(one)
				return one.name ~= nil and one.name_from <= at and at < one.name_to or not language.holds_others(one) and one.kind ~= "comment" and one.value_from <= at and at < one.value_to
			end)
			local out = {} --: is(out, List(String))
			if known then
				out[#out + 1] = known.about
				out[#out + 1] = known.entry.note
			end
			return table.concat(out, "\n\n")
		end
		--: is_function(explanation, { Number }, { String })

		local function refused(told)
			--: is(told, results.Told(T))
			return results.later(tools, told, { is = "failed", why = OLD })
		end
		--: is_function(refused, { results.Told(T) }, { results.Running })
		local function edited(edits, new_content, told)
			--: is(edits, List(helpers.TextEdit)); is(new_content, Optional(String)); is(told, results.Told(helpers.OpenText))
			is_old = true
			local first, last = edits[1], edits[#edits]
			return sliced(function(pause)
				if not first or not last then return results.done(text_of(name, format, content, doc)) end
				local new, by = doc.content, 0
				for i = #edits, 1, -1 do
					local one = edits[i]
					if one then new, by = pieces.replaced(new, one.from_byte, one.to_byte, one.text), by + #one.text - (one.to_byte - one.from_byte) end
				end
				local read = spoken.read(new, { doc = doc, from = first.from_byte, to = last.to_byte, by = by }, pause)
				return results.done(text_of(name, format, new_content or pieces.whole(new), read))
			end, told)
		end
		--: is_function(edited, { List(helpers.TextEdit), Optional(String), results.Told(helpers.OpenText) }, { results.Running })
		return { name = name, content = content, list_problems = function(told)
			if is_old then return refused(told) end
			return sliced(function(pause)
				local out = {} --: is(out, List(helpers.Problem))
				for i, one in ipairs(rules_now().mistakes(doc, pause)) do
					out[i] = problem_of(one)
					pause()
				end
				table.sort(out, function(a, b) return a.from_byte < b.from_byte end)
				return results.done(out)
			end, told)
		end, change = function(new, told)
			if is_old then return refused(told) end
			return edited(new == content and {} or { difference(content, new) }, new, told)
		end, edit = function(edits, told)
			if is_old then return refused(told) end
			return edited(edits, nil, told)
		end, close = function(told)
			is_old = true
			return results.later(tools, told, results.nothing)
		end, complete = function(at, told)
			if is_old then return refused(told) end
			return sliced(function(pause) return results.done(completions(at, pause)) end, told)
		end, explain = function(at, told)
			if is_old then return refused(told) end
			return sliced(function(_) return results.done(explanation(at)) end, told)
		end, find_definitions = nil, find_uses = nil, rename = nil }
	end
	--: is_function(text_of, { String, languages.Format, String, Doc }, { helpers.OpenText })
	return { open = function(new, told)
		local format = languages.of(new.name:match("[^/]*$") or new.name)
		if is_closed or not format then return results.later(tools, told, { is = "failed", why = is_closed and "it's closed" or "nothing here reads files with this name" }) end
		return sliced(function(pause) return results.done(text_of(new.name, format, new.content, format.language.read(pieces.of(new.content), nil, pause))) end, told)
	end, close = function(told)
		is_closed = true
		return results.later(tools, told, results.nothing)
	end }
end
--: is_function(M.new, { Options }, { helpers.Helper })

return M
