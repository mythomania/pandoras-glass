-- The lists that a store finds, as sources for views (ui.control). Each holds the numbers of its things in their order, 4 bytes for
-- each, so any place in it is there at once and how many there are is known. After a change only what was changed is looked at again.
--
--   found.source(kept, fits, make_plan, memory) -> controls.Source, whose keys are ids. Of an id out of the plan's reach it says as much
--     as of one that nothing has: its name or its place would tell what the list is sorted by
--   found.now(kept, fits, plan) -> the numbers, in order; found.at(kept, fits, plan, change): as it was after that change
--     fits(thing, at) -> whether it belongs in it
--     plan: asked for anew by a source each time it looks, as names get used later. kind, order: the numbers of the kind (nil: any) and of
--       the field that it's sorted by. candidates() -> the only things that can fit, or nil if it's all of the kind. within: whether what
--       else changed can matter for a thing that didn't. is_reached(thing): whether anything may be said about it, fitting or not
local changes = require("things.changes")
local controls = require("ui.control")
local kept_things = require("things.kept")
local memories = require("bind.memory")
local rows = require("things.rows")

local M = {}

--: Fits = Function({ Number, Optional(Number) }, { Boolean })
--: Plan = { kind = Optional(Number), order = Number, candidates = Function({}, { Optional(List(Number)) }), within = Boolean, is_simple = Boolean, is_reached = Function({ Number }, { Boolean }) }
--: Sorted = { thing = Number, by = rows.Value }

-- With more changes than this, everything is looked at anew.
local FEW = 32

local function in_order(kept, things, order, at)
	--: is(kept, kept_things.Kept)
	--: is(things, List(Number))
	--: is(order, Number)
	--: is(at, Optional(Number))
	local sorted, list = {}, {}
	--: is(sorted, List(Sorted))
	--: is(list, List(Number))
	for i, thing in ipairs(things) do sorted[i] = { thing = thing, by = kept:sorted_by(thing, order, at) } end
	table.sort(sorted, function(a, b)
		--: is(a, Sorted)
		--: is(b, Sorted)
		return kept_things.comes_before(a.by, a.thing, b.by, b.thing)
	end)
	for i, one in ipairs(sorted) do list[i] = one.thing end
	return list
end

-- Gives each thing that fits, in order.
local function each(kept, fits, plan, f)
	--: is(kept, kept_things.Kept)
	--: is(fits, Fits)
	--: is(plan, Plan)
	--: is(f, Function({ Number }, {}))
	local candidates, kind = plan.candidates(), plan.kind
	if not candidates and kind then
		-- is_simple: being of the kind is all that's asked for.
		if plan.is_simple then
			kept:in_order(kind, plan.order, f)
			return
		end
		local all = {}
		--: is(all, List(Number))
		kept:in_order(kind, plan.order, function(thing) all[#all + 1] = thing end)
		for _, thing in ipairs(all) do if fits(thing, nil) then f(thing) end end
		return
	end
	local fitting = {}
	--: is(fitting, List(Number))
	for _, thing in ipairs(candidates or kept:everything()) do if fits(thing, nil) then fitting[#fitting + 1] = thing end end
	for _, thing in ipairs(in_order(kept, fitting, plan.order, nil)) do f(thing) end
end

function M.now(kept, fits, plan)
	--: is(kept, kept_things.Kept)
	--: is(fits, Fits)
	--: is(plan, Plan)
	local list = {}
	--: is(list, List(Number))
	each(kept, fits, plan, function(thing) list[#list + 1] = thing end)
	return list
end

-- What wasn't changed since is as it is now, so only the rest is looked at.
function M.at(kept, fits, plan, change)
	--: is(kept, kept_things.Kept)
	--: is(fits, Fits)
	--: is(plan, Plan)
	--: is(change, Number)
	local changed, fitting = {}, {}
	--: is(changed, Map(Number, Boolean))
	--: is(fitting, List(Number))
	for _, thing in ipairs(kept:changed_since(change)) do
		changed[thing] = true
		if fits(thing, change) then fitting[#fitting + 1] = thing end
	end
	for _, thing in ipairs(M.now(kept, fits, plan)) do if not changed[thing] then fitting[#fitting + 1] = thing end end
	return in_order(kept, fitting, plan.order, change)
end

local Found = {}
Found.__index = Found

function M.source(kept, fits, make_plan, memory)
	--: is(kept, kept_things.Kept)
	--: is(fits, Fits)
	--: is(make_plan, Function({}, { Plan }))
	--: is(memory, memories.Memory)
	local self = setmetatable({ kept = kept, fits = fits, make_plan = make_plan, plan = make_plan(), memory = memory, things = memory.UInt32s(64), count = 0, version = -1 }, Found)
	local source = { count = function() return self:now().count end,
		key_at = function(i)
			local list = self:now()
			if i < 1 or i > list.count then return nil end
			return kept:id(list.things:get(i - 1))
		end,
		index_of = function(id) return self:index_of(id) end,
		name = function(id)
			local thing = kept:find(id)
			if thing and not self.plan.is_reached(thing) then return "" end
			local by = thing and kept:sorted_by(thing, self.plan.order, nil)
			return type(by) == "string" and by or type(by) == "number" and tostring(by) or ""
		end }
	--: is(source, controls.Source)
	return source
end
--: is_function(M.source, { kept_things.Kept, Fits, Function({}, { Plan }), memories.Memory }, { controls.Source })

local function room_for(self, count)
	--: is(self, Found)
	--: is(count, Number)
	if count <= self.things:size() then return end
	local larger = self.memory.UInt32s(count * 2)
	larger:copy(0, self.things, 0, self.count)
	self.things = larger
end

-- Where a thing is among those there, or nil.
local function place_of(self, thing)
	--: is(self, Found)
	--: is(thing, Number)
	local things = self.things
	for i = 0, self.count - 1 do if things:get(i) == thing then return i end end
	return nil
end
--: is_function(place_of, { Found, Number }, { Optional(Number) })

-- How many come before it.
local function place_for(self, thing)
	--: is(self, Found)
	--: is(thing, Number)
	local kept, order = self.kept, self.plan.order
	local by = kept:sorted_by(thing, order, nil)
	local low, high = 0, self.count
	while low < high do
		local middle = math.floor((low + high) / 2)
		local other = self.things:get(middle)
		if kept_things.comes_before(kept:sorted_by(other, order, nil), other, by, thing) then low = middle + 1 else high = middle end
	end
	return low
end

local function look_at_all(self)
	--: is(self, Found)
	self.count = 0
	each(self.kept, self.fits, self.plan, function(thing)
		room_for(self, self.count + 1)
		self.things:set(self.count, thing)
		self.count = self.count + 1
	end)
end

function Found:now()
	local kept = self.kept
	kept.changes:read("*")
	local version = kept.changes.version
	if version == self.version and not kept.current then return self end
	local plan = self.make_plan()
	local is_other = plan.order ~= self.plan.order
	self.plan = plan
	local keys, changed = self.version >= 0 and kept.changes:since(self.version) or nil, {}
	--: is(changed, List(Number))
	local known, is_few = {}, keys ~= nil
	--: is(known, Map(String, Boolean))
	for _, key in ipairs(keys or {}) do
		-- What isn't an id says that something was put on a thing, or is about undo.
		if key:find("/", 1, true) then
			if self.plan.within and key:sub(1, 6) == "parts/" then is_few = false end
		elseif not known[key] then
			known[key] = true
			changed[#changed + 1] = kept:find(key)
		end
	end
	-- In the middle of a change, what is there now may not stay.
	self.version = kept.current and -1 or version
	if kept.current or is_other or not is_few or #changed > FEW then
		look_at_all(self)
		return self
	end
	-- All of them out first: only those that stayed are in the order of what they say now.
	for _, thing in ipairs(changed) do
		local place = place_of(self, thing)
		if place then
			self.things:copy(place, self.things, place + 1, self.count - place - 1)
			self.count = self.count - 1
		end
	end
	for _, thing in ipairs(changed) do
		if self.fits(thing, nil) then
			local place = place_for(self, thing)
			room_for(self, self.count + 1)
			self.things:copy(place + 1, self.things, place, self.count - place)
			self.things:set(place, thing)
			self.count = self.count + 1
		end
	end
	return self
end

function Found:index_of(id)
	--: is(id, String)
	self:now()
	local thing = self.kept:find(id)
	if not thing or not self.plan.is_reached(thing) then return 1, false end
	local place = place_of(self, thing)
	if place then return place + 1, true end
	return place_for(self, thing) + 1, false
end
--: is_function(Found.index_of, { Found, String }, { Number, Boolean })

M.Found = Found

return M
