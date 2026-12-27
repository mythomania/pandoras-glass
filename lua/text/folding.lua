-- Which lines of a text are folded. A line can be folded if those below it are indented more: they are hidden then, up to the last of these. That holds for nearly all code, without knowing its
-- language, and only reads the lines in question. What it can't see is a block with a line in it that is indented less, such as a string over several lines or a `#if`: that ends the fold.
--
--   folding.new(on, told) -> own. on: a text.edit. told(): something is shown otherwise now, without an edit
--   own:folds() -> the outermost Folds, in order. They have others in them, which are still folded when these are opened
--   own:fold(at) -> whether it folded the lines below the one with the byte `at`, or else the innermost block around it. A caret in there goes to the end of the line that stays
--   own:unfold(at) -> whether it opened the fold below the line with the byte `at`. own:toggle(at): one or the other, only for the lines below that line
--   own:fold_all(), own:unfold_all()
--   own:follow_carets(): opens what a caret or a selection has reached. To be called before folds are shown
--   own:reach(at, most) -> where what is folded with the line that begins at `at` begins and ends, up to the byte `most`, or nil. own:hidden(at) -> the Fold below that line, or nil
--   own:can_fold(at) -> whether there is something to fold below the line that begins at the byte `at`
--   own:out() -> for the next start: where the lines begin below which it is folded. own:back(these): folds them again, in the same text
--   own.stamp: another number after each change. own:close()
--
-- What an edit does never depends on what is folded, and it opens what it changes.
-- Fold: from, to: the hidden bytes, whole lines with their breaks; lines: how many. An end of the text without a break stays visible.
local edits = require("text.edit")
local pieces = require("text.pieces")

local M = {}

local max, min = math.max, math.min

-- How much is read at once, in bytes: a little first, as most questions are about a few lines.
local LEAST, CHUNK = 1024, 65536
-- After so many empty lines nothing is offered to be folded.
local MOST_EMPTY = 100
-- What a tab counts in the indentation, which only matters where both are mixed.
local TAB = 4

--: Fold = { from = Number, to = Number, lines = Number }
--: Reach = { from = Number, to = Number }

local function start_of(content, at)
	--: is(content, pieces.Pieces); is(at, Number)
	return pieces.line_start(content, (pieces.before(content, at, pieces.lines)[1] or 0) + 1)
end
--: is_function(start_of, { pieces.Pieces, Number }, { Number })

-- Tells each(start, indent) of each line from the one that begins at `at`, until it returns true. indent: in columns; nil for an empty line. -> whether it did.
local function lines_from(content, at, each)
	--: is(content, pieces.Pieces); is(at, Number); is(each, Function({ Number, Optional(Number) }, { Boolean }))
	local size = LEAST
	while at < content.bytes do
		local text = pieces.between(content, at, at + size)
		local is_end, from = at + #text >= content.bytes, 1
		while from <= #text do
			local _, space = text:find("^[ \t]*", from)
			space = space or from - 1
			local ends = text:find("[\r\n]", space + 1)
			-- What is cut off is read again, from its start; and CR at the end may be CR LF.
			if not is_end and (not ends or ends == #text) and from > 1 then break end
			-- Nothing but the indentation so far.
			if not is_end and space == #text and size < CHUNK then break end
			local indent = nil --: is(indent, Optional(Number))
			if ends ~= space + 1 and space < #text then
				local tabs = 0
				for _ in text:sub(from, space):gmatch("\t") do tabs = tabs + 1 end
				indent = space - from + 1 + tabs * (TAB - 1)
			end
			if each(at + from - 1, indent) then return true end
			if not ends or not is_end and ends == #text then
				local before = at + from - 1
				local next_ = pieces.line_start(content, (pieces.before(content, before, pieces.lines)[1] or 0) + 2)
				if next_ <= before then return false end
				at, from, text = next_, 1, ""
				break
			end
			from = ends + (text:sub(ends, ends + 1) == "\r\n" and 2 or 1)
		end
		at, size = at + from - 1, min(size * 8, CHUNK)
		if text ~= "" and is_end then return false end
	end
	return false
end
--: is_function(lines_from, { pieces.Pieces, Number, Function({ Number, Optional(Number) }, { Boolean }) }, { Boolean })

-- A line that others may be below: where the next one begins, and how many there are by then.
--: Open = { indent = Number, from = Number, line = Number }

-- What can be folded from the line that begins at `at` on: only below that line, or everywhere up to the end.
local function blocks(content, at, is_one)
	--: is(content, pieces.Pieces); is(at, Number); is(is_one, Boolean)
	local out, open, line = {}, {}, 0 --: is(out, List(Fold)); is(open, List(Open))
	-- Whether the line before was one with something in it, whose end isn't known until the next begins; and where the last such one ended.
	local is_waiting, finish, finish_line = false, at, 0
	local function close(indent)
		--: is(indent, Number)
		local last = open[#open]
		while last and last.indent >= indent do
			open[#open] = nil
			if finish > last.from and last.from >= 0 then out[#out + 1] = { from = last.from, to = finish, lines = finish_line - last.line } end
			last = open[#open]
		end
	end
	local function begins(start)
		--: is(start, Number)
		if not is_waiting then return end
		is_waiting, finish, finish_line = false, start, line
		local last = open[#open]
		if last and last.from < 0 then last.from, last.line = start, line end
	end
	local is_done = lines_from(content, at, function(start, indent)
		begins(start)
		if indent then
			close(indent)
			if is_one and line > 0 and #open == 0 then return true end
			if not is_one or line == 0 then open[#open + 1] = { indent = indent, from = -1, line = 0 } end
			is_waiting = true
		elseif is_one and line == 0 then return true end
		line = line + 1
		return false
	end)
	if not is_done then
		-- Without a break at its end, the last line can't be hidden (text.long).
		local last = pieces.between(content, content.bytes - 1, content.bytes)
		if last == "\n" or last == "\r" then begins(content.bytes) end
		close(0)
	end
	table.sort(out, function(a, b) return a.from < b.from end)
	return out
end
--: is_function(blocks, { pieces.Pieces, Number, Boolean }, { List(Fold) })

local Folding = {}
Folding.__index = Folding

function M.new(on, told)
	--: is(on, edits.Text); is(told, Function({}, {}))
	local folded, unfollow = {}, nil --: is(folded, List(Fold)); is(unfollow, Optional(Function({}, {})))
	local self = setmetatable({ on = on, told = told, folded = folded, stamp = 0, selected = on.selected, unfollow = unfollow }, Folding)
	self.unfollow = on:follow(function(from, to, text) self:replaced(from, to, text) end)
	return self
end

function Folding:replaced(from, to, text)
	--: is(from, Number); is(to, Number); is(text, String)
	if #self.folded == 0 then return end
	local out, by, has_break = {}, #text - (to - from), text:find("[\r\n]") ~= nil --: is(out, List(Fold))
	for _, one in ipairs(self.folded) do
		-- A break at the end of the line above would leave the fold below another line; before that end may be CR LF.
		local is_touched = from < one.to and (to >= one.from or has_break and to >= one.from - 2)
		if not is_touched then
			-- Text that is typed at the end of the line above moves it, too.
			if to <= one.from then out[#out + 1] = { from = one.from + by, to = one.to + by, lines = one.lines } else out[#out + 1] = one end
		end
	end
	self.folded, self.stamp = out, self.stamp + 1
end

function Folding:folds()
	local out, last = {}, 0 --: is(out, List(Fold))
	for _, one in ipairs(self.folded) do
		if one.from >= last then out[#out + 1], last = one, one.to end
	end
	return out
end
--: is_function(Folding.folds, { Folding }, { List(Fold) })

function Folding:follow_carets()
	local on = self.on
	if self.selected == on.selected then return end
	self.selected = on.selected
	if #self.folded == 0 then return end
	local ranges, out, index = {}, {}, 1 --: is(ranges, List(Reach)); is(out, List(Fold))
	for i, one in ipairs(on:in_order()) do ranges[i] = { from = min(one.anchor, one.caret), to = max(one.anchor, one.caret) } end
	for _, one in ipairs(self.folded) do
		local range = ranges[index]
		while range and range.to < one.from do
			index = index + 1
			range = ranges[index]
		end
		if not range or range.from >= one.to then out[#out + 1] = one end
	end
	if #out ~= #self.folded then self.folded, self.stamp = out, self.stamp + 1 end
end

-- Takes these in addition, and has no caret stay in one.
local function add(self, new)
	--: is(self, Folding); is(new, List(Fold))
	local on, known, all = self.on, {}, {} --: is(known, Set(Number)); is(all, List(Fold))
	for _, one in ipairs(self.folded) do known[one.from], all[#all + 1] = true, one end
	for _, one in ipairs(new) do if not known[one.from] then all[#all + 1] = one end end
	if #all == #self.folded then return false end
	table.sort(all, function(a, b) return a.from < b.from end)
	self.folded, self.stamp = all, self.stamp + 1
	local folds, selected, is_moved = self:folds(), {}, false --: is(selected, List(edits.Selection))
	for i, one in ipairs(on.selected) do
		selected[i] = one
		local from, to = min(one.anchor, one.caret), max(one.anchor, one.caret)
		for _, fold in ipairs(folds) do
			if from < fold.to and to >= fold.from then
				local above = pieces.between(on.content, fold.from - 2, fold.from)
				local at = fold.from - (above == "\r\n" and 2 or 1)
				selected[i], is_moved = { anchor = at, caret = at }, true
				break
			end
		end
	end
	if is_moved then on:select_several(selected) end
	self.selected = on.selected
	self.told()
	return true
end
--: is_function(add, { Folding, List(Fold) }, { Boolean })

function Folding:can_fold(at)
	--: is(at, Number)
	local own, found, count = nil, false, 0 --: is(own, Optional(Number))
	lines_from(self.on.content, at, function(_, indent)
		if count == 0 then own = indent elseif indent then
			found = own ~= nil and indent > own
			return true
		end
		count = count + 1
		return own == nil or count > MOST_EMPTY
	end)
	return found
end
--: is_function(Folding.can_fold, { Folding, Number }, { Boolean })

-- The fold right below the line that begins at `start`.
local function below(self, start)
	--: is(self, Folding); is(start, Number)
	local content = self.on.content
	local from = pieces.line_start(content, (pieces.before(content, start, pieces.lines)[1] or 0) + 2)
	for _, one in ipairs(self.folded) do if one.from == from then return one end end
	return nil
end
--: is_function(below, { Folding, Number }, { Optional(Fold) })

function Folding:hidden(at)
	--: is(at, Number)
	return below(self, at)
end
--: is_function(Folding.hidden, { Folding, Number }, { Optional(Fold) })

function Folding:reach(at, most)
	--: is(at, Number); is(most, Number)
	local own, from, to, is_first = nil, nil, at, true --: is(own, Optional(Number)); is(from, Optional(Number))
	local is_done = lines_from(self.on.content, at, function(start, indent)
		if is_first then
			own, is_first = indent, false
			return own == nil
		end
		from = from or start
		if indent and own and indent <= own or start > most then return true end
		-- Empty lines at the end aren't folded: they only count if an indented one follows.
		if indent then to = start end
		return false
	end)
	local begins = from
	if not own or not begins or to < begins then return nil end
	-- `to` is where the last line begins.
	local content = self.on.content
	local after = pieces.line_start(content, (pieces.before(content, to, pieces.lines)[1] or 0) + 2)
	return { from = begins, to = after > to and after or is_done and to or content.bytes, lines = 0 }
end
--: is_function(Folding.reach, { Folding, Number, Number }, { Optional(Fold) })

function Folding:fold(at)
	--: is(at, Number)
	local content = self.on.content
	local start = start_of(content, at)
	local least = math.huge
	if not below(self, start) then
		local own = blocks(content, start, true)
		if #own > 0 then return add(self, own) end
	end
	lines_from(content, start, function(_, indent)
		least = indent or math.huge
		return true
	end)
	-- Upwards, always to one that is indented less.
	while start > 0 and least > 0 do
		start = start_of(content, start - 1)
		local own = nil --: is(own, Optional(Number))
		lines_from(content, start, function(_, indent)
			own = indent
			return true
		end)
		if own and own < least then
			least = own
			local found = blocks(content, start, true)
			local one = found[1]
			if one and at < one.to and not below(self, start) then return add(self, found) end
		end
	end
	return false
end
--: is_function(Folding.fold, { Folding, Number }, { Boolean })

function Folding:unfold(at)
	--: is(at, Number)
	local one = below(self, start_of(self.on.content, at))
	if not one then return false end
	local left = {} --: is(left, List(Fold))
	for _, other in ipairs(self.folded) do if other ~= one then left[#left + 1] = other end end
	self.folded, self.stamp = left, self.stamp + 1
	self.told()
	return true
end
--: is_function(Folding.unfold, { Folding, Number }, { Boolean })

function Folding:toggle(at)
	--: is(at, Number)
	if self:unfold(at) then return true end
	return add(self, blocks(self.on.content, start_of(self.on.content, at), true))
end
--: is_function(Folding.toggle, { Folding, Number }, { Boolean })

function Folding:fold_all() return add(self, blocks(self.on.content, 0, false)) end
--: is_function(Folding.fold_all, { Folding }, { Boolean })

function Folding:unfold_all()
	if #self.folded == 0 then return false end
	self.folded, self.stamp = {}, self.stamp + 1
	self.told()
	return true
end
--: is_function(Folding.unfold_all, { Folding }, { Boolean })

function Folding:out()
	local out, content = {}, self.on.content --: is(out, List(Number))
	for i, one in ipairs(self.folded) do out[i] = start_of(content, one.from - 1) end
	return out
end
--: is_function(Folding.out, { Folding }, { List(Number) })

function Folding:back(these)
	--: is(these, List(Number))
	local all, content = {}, self.on.content --: is(all, List(Fold))
	for _, at in ipairs(these) do
		if at >= 0 and at < content.bytes and at % 1 == 0 and start_of(content, at) == at then
			for _, one in ipairs(blocks(content, at, true)) do all[#all + 1] = one end
		end
	end
	add(self, all)
end

function Folding:close()
	local unfollow = self.unfollow
	if unfollow then unfollow() end
	self.unfollow = nil
end

M.Folding = Folding

return M
