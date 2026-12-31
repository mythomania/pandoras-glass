-- A text that is being edited (text.edit), compared with another version of it. It follows the edits.
--
--   comparison.new(on, base, how, told) -> own. base: the other version (text.piece_tree). how: text.difference's. told(): something is shown otherwise now, without an edit
--   comparison.slowly(on, base, how, told, later, ready) -> stop(). The same, but it's calculated in slices, between which the text can change: ready(own) once it's done. later(f): runs f soon
--     Such a one never compares much at once: after an edit in a large region, own.is_rough is true, and all of the region counts as changed. Then somebody has to begin another one
--   own.coloring: what is known of the colors of the base (writing.live_highlighting), or nil; set by whoever has them, and closed with it
--   own.base; own.regions: what differs, as Regions of text.difference: `before` is the base, `after` the text. own.stamp: another number after each change of anything in here
--   own:first(at) -> the index of the first region that ends behind `at`, or that is an empty place there; one more than there are if none does
--   own:next(at, dir) -> the region behind (1) or before (-1) `at`, or nil
--   own:words(region) -> removed, added: ranges of bytes within its two sides, or nil if they have too little in common
--   own:base_text(region) -> what the base has there, without the line break at the end
--   own:revert(region): puts there what the base has, as one edit
--   own:set_how(how): compares anew
--   own:base_replaced(from, to, text): the bytes from `from` to before `to` of the base have just become this text (as text.edit's follow tells it)
--   own:in_base(at): the place in the base that corresponds to the one at the byte `at`
--   own.swap(): goes on with the base being edited instead, or nil if that can't be; set by whoever has both (ui.compared)
--   own:folds() -> the unchanged Runs that needn't be shown: { from, to, lines }, whole lines. Some lines stay beside each change, and so does the line of each caret
--   own:unfold(from): shows the run that begins there, for good
--   own:close(). own.closed(): called then, if somebody has set it
local colorings = require("writing.live_highlighting")
local difference = require("text.difference")
local edits = require("text.edit")
local pieces = require("text.piece_tree")

local M = {}

local max, min = math.max, math.min

-- How many unchanged lines stay beside a change, and how many have to be left to fold.
local CONTEXT, LEAST = 3, 4
-- How many lines are read or compared between two other things that the program does.
local SLICE = 2000
-- How many bytes are compared again after an edit, for one that was begun with `slowly`.
local MOST_AT_ONCE = 65536

--: Run = { from = Number, to = Number, lines = Number }
--: Words = { removed = Optional(List(difference.Range)), added = Optional(List(difference.Range)) }

local Comparison = {}
Comparison.__index = Comparison

function M.new(on, base, how, told)
	--: is(on, edits.Text); is(base, pieces.PieceTree); is(how, difference.DifferenceOptions); is(told, Function({}, {}))
	--: returns(Comparison)
	local work = difference.new(base, on.content, how)
	while not work:run_next_step(1e9) do end
	return M.create_from_regions(on, base, how, told, on.content, work.regions)
end

-- after: what the text was when these regions were right.
function M.create_from_regions(on, base, how, told, after, regions)
	--: is(on, edits.Text); is(base, pieces.PieceTree); is(how, difference.DifferenceOptions); is(told, Function({}, {})); is(after, pieces.PieceTree); is(regions, List(difference.Region))
	--: returns(Comparison)
	local coloring, most = nil, nil --: is(coloring, Optional(colorings.LiveHighlighting)); is(most, Optional(Number))
	local closed = nil --: is(closed, Optional(Function({}, {})))
	local swap = nil --: is(swap, Optional(Function({}, {})))
	local known, unfolded, unfollow = weak_map(), {}, nil
	--: is(known, Map(difference.Region, Words)); is(unfolded, List(Number)); is(unfollow, Optional(Function({}, {})))
	local self = setmetatable({ on_closed = closed, most = most, is_rough = false, on = on, coloring = coloring, swap = swap, base = base, compared_content = after, difference_options = how, told = told, regions = regions, known = known, unfolded = unfolded, stamp = 0, unfollow = unfollow }, Comparison)
	self.unfollow = on:follow(function(from, to, text) self:replaced(from, to, text) end)
	return self
end

--: Edit = { from = Number, to = Number, text = String }
function M.slowly(on, base, how, told, later, ready)
	--: is(on, edits.Text); is(base, pieces.PieceTree); is(how, difference.DifferenceOptions); is(told, Function({}, {})); is(later, Function({ Function({}, {}) }, {})); is(ready, Function({ Comparison }, {}))
	--: returns(Function({}, {}))
	local after, work, missed, is_over = on.content, difference.new(base, on.content, how), {}, false --: is(missed, List(Edit))
	local unfollow = on:follow(function(from, to, text) missed[#missed + 1] = { from = from, to = to, text = text } end)
	local function go_on()
		--: returns()
		if is_over then return end
		if not work:run_next_step(SLICE) then return later(go_on) end
		is_over = true
		unfollow()
		local own = M.create_from_regions(on, base, how, told, after, work.regions)
		own.most = MOST_AT_ONCE
		for _, one in ipairs(missed) do own:replaced(one.from, one.to, one.text) end
		ready(own)
	end
	later(go_on)
	return function()
		if not is_over then unfollow() end
		is_over = true
	end
end

function Comparison:replaced(from, to, text)
	--: is(from, Number); is(to, Number); is(text, String)
	--: returns()
	local after = pieces.replaced(self.compared_content, from, to, text)
	local is_whole = false
	self.regions, is_whole = difference.replaced(self.regions, self.base, after, from, to, #text, self.difference_options, self.most)
	self.is_rough = self.is_rough or is_whole
	self.compared_content, self.stamp = after, self.stamp + 1
	local by = #text - (to - from)
	for i, at in ipairs(self.unfolded) do if at >= to then self.unfolded[i] = at + by elseif at > from then self.unfolded[i] = from end end
end

function Comparison:get_first_region_index(at)
	--: is(at, Number)
	--: returns(Number)
	local regions = self.regions
	local low, high = 1, #regions + 1
	while low < high do
		local half = math.floor((low + high) / 2)
		local one = regions[half]
		if one and (one.after_end_byte > at or one.from_after >= at) then high = half else low = half + 1 end
	end
	return low
end

function Comparison:next(at, dir)
	--: is(at, Number); is(dir, Number)
	--: returns(Optional(difference.Region))
	local regions = self.regions
	local index = self:get_first_region_index(at)
	if dir < 0 then return regions[index - 1] end
	local one = regions[index]
	if one and one.from_after <= at then return regions[index + 1] end
	return one
end

function Comparison:base_text(region)
	--: is(region, difference.Region)
	--: returns(String)
	return (pieces.get_text_range(self.base, region.from_before, region.before_end_byte):gsub("\r?\n$", ""))
end

function Comparison:words(region)
	--: is(region, difference.Region)
	--: returns(Optional(List(difference.Range)), Optional(List(difference.Range)))
	local found = self.known[region]
	if not found then
		local removed, added = nil, nil
		--: is(removed, Optional(List(difference.Range))); is(added, Optional(List(difference.Range)))
		if region.before_end_byte - region.from_before + region.after_end_byte - region.from_after <= difference.MOST_WORDS then
			removed, added = difference.compare_words(pieces.get_text_range(self.base, region.from_before, region.before_end_byte), pieces.get_text_range(self.compared_content, region.from_after, region.after_end_byte))
		end
		found = { removed = removed, added = added } --: is(found, Words)
		self.known[region] = found
	end
	return found.removed, found.added
end

function Comparison:revert(region)
	--: is(region, difference.Region)
	--: returns()
	if not self.on.can_change then return end
	local text = pieces.get_text_range(self.base, region.from_before, region.before_end_byte)
	self.on:replace(region.from_after, region.after_end_byte, text, "revert", region.from_after, region.from_after)
end

function Comparison:base_replaced(from, to, text)
	--: is(from, Number); is(to, Number); is(text, String)
	--: returns()
	self.base = pieces.replaced(self.base, from, to, text)
	local coloring = self.coloring
	if coloring then coloring:on_text_replaced(from, to, text) end
	self:set_how(self.difference_options)
end

function Comparison:in_base(at)
	--: is(at, Number)
	--: returns(Number)
	local index = self:get_first_region_index(at)
	local one = self.regions[index]
	if one and one.from_after <= at and at < one.after_end_byte then return min(one.before_end_byte, one.from_before + at - one.from_after) end
	if one and one.after_end_byte <= at then index = index + 1 end
	local last = self.regions[index - 1]
	return min(self.base.bytes, at + (last and last.before_end_byte - last.after_end_byte or 0))
end

function Comparison:set_how(how)
	--: is(how, difference.DifferenceOptions)
	--: returns()
	local work = difference.new(self.base, self.compared_content, how)
	while not work:run_next_step(1e9) do end
	self.difference_options, self.regions, self.stamp = how, work.regions, self.stamp + 1
	self.told()
end

function Comparison:folds()
	--: returns(List(Run))
	local out, content, at = {}, self.compared_content, 0
	--: is(out, List(Run))
	local regions = self.regions
	-- With nothing changed, there is nothing to find between the folds either.
	if #regions == 0 then return out end
	local function line_of(place)
		--: is(place, Number)
		--: returns(Number)
		return (pieces.measure_before(content, place, pieces.lines)[1] or 0) + 1
	end
	for i = 1, #regions + 1 do
		local one = regions[i]
		local first = line_of(at) + (i > 1 and CONTEXT or 0)
		local last = one and line_of(one.from_after) - CONTEXT or line_of(content.bytes)
		if last - first >= LEAST then
			local from, to = pieces.line_start(content, first), pieces.line_start(content, last)
			local is_shown = false
			for _, place in ipairs(self.unfolded) do is_shown = is_shown or place >= from and place < to end
			for _, selection in ipairs(self.on.selected) do
				local a, b = min(selection.anchor, selection.caret), max(selection.anchor, selection.caret)
				is_shown = is_shown or a < to and b >= from
			end
			if not is_shown then out[#out + 1] = { from = from, to = to, lines = last - first } end
		end
		if one then at = one.after_end_byte end
	end
	return out
end

function Comparison:unfold(from)
	--: is(from, Number)
	--: returns()
	self.unfolded[#self.unfolded + 1], self.stamp = from, self.stamp + 1
	self.told()
end

function Comparison:close()
	local unfollow = self.unfollow
	if unfollow then unfollow() end
	local coloring, closed = self.coloring, self.on_closed
	if coloring then coloring:close() end
	if closed then closed() end
	self.unfollow, self.coloring, self.on_closed = nil, nil, nil
end

M.Comparison = Comparison

return M
