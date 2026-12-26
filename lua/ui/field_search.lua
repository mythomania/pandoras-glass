-- Finding and replacing in an editable text (ui.field): what the search bar (ui.search) searches there.
--
--   field_search.new(field, timers) -> a ui.search Searched with `editing`
-- The matches are those of the current text: after an edit it's searched again when somebody asks. A long text or a slow expression is searched in parts, and has no matches until that's done.
local edits = require("text.edit")
local editor = require("text.editor")
local fields = require("ui.field")
local matching = require("text.matching")
local pattern = require("text.pattern")
local pieces = require("text.pieces")
local search = require("ui.search")
local timers_of = require("ui.timer")

local M = {}

local max, min = math.max, math.min

-- MOST: matches; no one goes through more. LONG: from this many bytes on, it waits until typing has paused for PAUSE ms before it searches again.
local MOST, LONG, PAUSE = 100000, 500000, 150
-- More edits than this become one that replaces everything between the first and the last (as in text.line_edits).
local MOST_PARTS = 200


function M.new(field, timers)
	--: is(field, fields.Field); is(timers, timers_of.Timers)
	local options = { case = false, word = false, pattern = false } --: is(options, Map(String, Boolean))
	local on, sought, start = field.on, "", 0
	local content, all, has_more, is_done = nil, {}, false, true --: is(content, Optional(pieces.Pieces)); is(all, List(pattern.Match))
	local with, wrong, timer, goes = nil, nil, nil, false --: is(with, Optional(matching.Matching)); is(wrong, Optional(String)); is(timer, Optional(timers_of.Timer))

	-- The marks and the bar are drawn again, without scrolling to the caret.
	local function told() field:recolored() end

	-- The index of the first match that begins at or after `at`.
	local function index_from(at)
		--: is(at, Number)
		local low, high = 1, #all + 1
		while low < high do
			local middle = math.floor((low + high) / 2)
			local one = all[middle]
			if one and one.from < at then low = middle + 1 else high = middle end
		end
		return low
	end
	--: is_function(index_from, { Number }, { Number })

	local function current()
		local from, to = on:selection()
		local at = index_from(from)
		local one = all[at]
		return one and one.from == from and one.to == to and #on.selected == 1 and at or nil
	end
	--: is_function(current, {}, { Optional(Number) })

	local function choose(at)
		--: is(at, Number)
		local one = all[at]
		if not one then return end
		on:select(one.from, one.to)
		local worn = field.worn
		if worn then worn.editor.wants_sight = true end
		field:touched()
	end

	local function stop()
		local before = timer
		timer = nil
		if before then timers:stop(before) end
	end

	-- The first match from where the search began, once it's known.
	local function arrive()
		if not goes or not is_done then return end
		goes = false
		if #all > 0 then choose(index_from(start) <= #all and index_from(start) or 1) end
	end

	local function begin()
		stop()
		all, has_more, is_done, content = {}, false, true, on.content
		local own = with
		if not own then return end
		local step = nil --: is(step, Optional(matching.Step))
		is_done = false
		local function go_on()
			timer = nil
			local mine = step or own.begin(on:text(), MOST)
			step = mine
			local found, more = mine()
			if not found then
				timer = timers:after(0, go_on)
				return
			end
			all, has_more, is_done = found, more, true
		end
		local function later()
			go_on()
			if is_done then
				arrive()
				told()
			elseif timer then
				local before = timer
				timers:stop(before)
				timer = timers:after(0, later)
			end
		end
		if on:length() > LONG then timer = timers:after(PAUSE, later) return end
		go_on()
		if not is_done then
			stop()
			timer = timers:after(0, later)
		end
	end

	local function up_to_date() if content ~= on.content then begin() end end

	local function search_for(text)
		--: is(text, String)
		sought = text
		with, wrong = nil, nil
		if text ~= "" then
			local made, why = matching.new({ text = text, is_case = options.case == true, is_word = options.word == true, is_pattern = options.pattern == true })
			with, wrong = made, not made and why or nil
		end
		begin()
	end



	local function between(from, to)
		--: is(from, Number); is(to, Number)
		up_to_date()
		local out = {} --: is(out, List(pattern.Match))
		local at = index_from(from)
		local before = all[at - 1]
		if before and before.to > from then out[1] = before end
		while true do
			local one = all[at]
			if not one or one.from >= to then return out end
			out[#out + 1], at = one, at + 1
		end
	end
	--: is_function(between, { Number, Number }, { List(pattern.Match) })
	local mark = { between = between } --: is(mark, editor.Finding)


	local function find(text)
		--: is(text, String)
		local worn = field.worn
		if worn then worn.editor.found = text ~= "" and mark or nil end
		if text ~= sought then goes = text ~= "" end
		search_for(text)
		arrive()
		told()
	end

	local function check(name, so)
		--: is(name, String); is(so, Boolean)
		options[name] = so
		goes = sought ~= ""
		search_for(sought)
		arrive()
		told()
	end

	local function go(by)
		--: is(by, Number)
		up_to_date()
		if #all == 0 then return end
		local from, to = on:selection()
		local at = current()
		local next_ = 0
		if at then next_ = at + by
		elseif by > 0 then next_ = index_from(to) + by - 1
		else next_ = index_from(from) + by end
		next_ = (next_ - 1) % #all + 1
		local one = all[next_]
		if one then start = one.from end
		choose(next_)
	end

	local function state()
		field:shown()
		field:colored()
		up_to_date()
		return { count = #all, at = current(), is_done = is_done and not has_more, said = "", wrong = wrong }
	end
	--: is_function(state, {}, { search.State })


	local function replace(by)
		--: is(by, String)
		up_to_date()
		local at = current()
		local one, matcher = all[at or 0], with
		if not on.can_change or not matcher then return end
		if not one then return go(1) end
		local new = matcher.replaced(on:text(), one, by)
		on:change({ { pos = one.from, removed = on:between(one.from, one.to), inserted = new } }, "replace", { { anchor = one.from + #new, caret = one.from + #new } })
		field:touched()
		go(1)
	end

	local function replace_all(by)
		--: is(by, String)
		up_to_date()
		local matcher, first, last = with, all[1], all[#all]
		if not on.can_change or not matcher or not is_done or not first or not last then return 0 end
		local text, parts, caret, moved = on:text(), {}, on.caret, 0 --: is(parts, List(edits.Part))
		for i, one in ipairs(all) do
			local new = matcher.replaced(text, one, by)
			parts[i] = { pos = one.from, removed = text:sub(one.from + 1, one.to), inserted = new }
			if one.to <= caret then moved = moved + #new - (one.to - one.from)
			elseif one.from < caret then moved = one.from + #new - caret + moved end
		end
		local count = #parts
		if count > MOST_PARTS then
			local out, at = {}, first.from --: is(out, List(String))
			for _, part in ipairs(parts) do
				out[#out + 1] = text:sub(at + 1, part.pos)
				out[#out + 1] = part.inserted
				at = part.pos + #part.removed
			end
			parts = { { pos = first.from, removed = text:sub(first.from + 1, last.to), inserted = table.concat(out) } }
		end
		on:change(parts, "replace", { { anchor = max(0, caret + moved), caret = max(0, caret + moved) } })
		field:touched()
		return count
	end
	--: is_function(replace_all, { String }, { Number })

	local function count_lines() return (pieces.measured(on.content, pieces.lines)[1] or 0) + 1 end
	--: is_function(count_lines, {}, { Number })

	-- Line and column from 1, as "12" or "12:5"; the column in characters.
	local function go_to_line(text)
		--: is(text, String)
		local line, column = text:match("^%s*(%d+)%s*[:,]?%s*(%d*)")
		local number = tonumber(line)
		if not number then return false end
		local now = on.content
		number = max(1, min(number, count_lines()))
		local at, stop = pieces.line_start(now, number), pieces.line_start(now, number + 1)
		local inside = pieces.between(now, at, min(stop, at + 1000000)):gsub("[\r\n]+$", "")
		local left = (tonumber(column) or 1) - 1
		for letter in inside:gmatch("[^\128-\191][\128-\191]*") do
			if left <= 0 then break end
			at, left = at + #letter, left - 1
		end
		on:select(at, at)
		local worn = field.worn
		if worn then worn.editor.wants_sight = true end
		field:touched()
		return true
	end
	--: is_function(go_to_line, { String }, { Boolean })

	-- To go back to where somebody was: a function that does it.
	local function leaves()
		local anchor, caret = on.anchor, on.caret
		return function()
			if on.content.bytes >= max(anchor, caret) and field:select(anchor, caret) then
				local worn = field.worn
				if worn then worn.editor.wants_sight = true end
				field:touched()
			end
		end
	end
	--: is_function(leaves, {}, { Function({}, {}) })

	-- What is selected, if it can be meant as what to look for.
	local function selected()
		local from, to = on:selection()
		if to == from or to - from > 200 then return nil end
		local text = on:between(from, to)
		return not text:find("[\r\n]") and text or nil
	end
	--: is_function(selected, {}, { Optional(String) })

	local editing = { options = options, check = check, begins = function() start = (on:selection()) end, leaves = leaves, selected = selected, can_replace = function() return field:can_change() end, replace = replace,
		replace_all = replace_all, go_to_line = go_to_line, count_lines = count_lines }  --: is(editing, search.Editing)
	local own = { find = find, go = go, state = state, editing = editing } --: is(own, search.Searched)
	return own
end
--: is_function(M.new, { fields.Field, timers_of.Timers }, { search.Searched })

return M
