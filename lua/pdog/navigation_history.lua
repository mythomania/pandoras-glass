-- Where somebody was before in one place where folders are shown, for Back and Forward. It belongs to that place, such as a window, and goes along when something else is shown there.
--
--   visits.new(saved) -> Visits. saved: an earlier out(), or nil
--     left(entry): from there somebody went to another folder. What was ahead is gone
--     next(is_forth) -> where Back or Forward leads, or nil
--     went(is_forth, entry): that was done, and entry is what was left by it
--     drop(is_forth): where that leads doesn't exist any more
--     moved(after): after(at) -> the thing's new address and name, or nil if it hasn't moved
--     out() -> JSON, or nil if there is nothing to go to
--   Entry: at, name: of the thing. view, kept: how it was left: of the window's out(), such as what was selected and where it was scrolled to
--     w, h, place: the size and the place that its window had, as in the window's out(); nil: unknown
--     steps: the place that it was opened from, as its pdog.neighbor_navigation wrote it; nil: none that can be reached again
--   At most MOST entries are kept in each direction.
local json = require("web.json")
local values = require("web.json_validation")

local M = {}

local MOST = 50

--: local Json = json.Json
--: Entry = { address = String, name = String, view = Optional(Json), kept = Optional(Json), steps = Optional(Json), w = Optional(Json), h = Optional(Json), place = Optional(Json) }
local Visits = {} --: is_interface(Visits)
function Visits.left(left_history_entry)
	--: is(left_history_entry, Entry)
	--: returns()
end
function Visits.next(is_forward)
	--: is(is_forward, Boolean)
	--: returns(Optional(Entry))
end
function Visits.went(is_forward, left_history_entry)
	--: is(is_forward, Boolean); is(left_history_entry, Entry)
	--: returns()
end
function Visits.drop(is_forward)
	--: is(is_forward, Boolean)
	--: returns()
end
function Visits.update_moved_addresses(find_moved_address)
	--: is(find_moved_address, Function({ String }, { Optional(String), Optional(String) }))
	--: returns()
end
function Visits.out()
	--: returns(Optional(Json))
end

local function read(saved)
	--: is(saved, Json)
	--: returns(List(Entry))
	local out = {} --: is(out, List(Entry))
	for _, one in ipairs(values.expect_items(saved)) do
		local fields = values.expect_fields(one)
		out[#out + 1] = { address = values.expect_text(fields.at), name = values.expect_text(fields.name), view = fields.view, kept = fields.kept, steps = fields.steps, w = fields.w, h = fields.h, place = fields.place }
	end
	return out
end

local function written(list)
	--: is(list, List(Entry))
	--: returns(Json)
	local items = {} --: is(items, List(Json))
	for i, one in ipairs(list) do
		local fields = { at = one.address, name = one.name } --: is(fields, Map(String, Json))
		if one.view ~= nil then fields.view = one.view end
		if one.kept ~= nil then fields.kept = one.kept end
		if one.steps ~= nil then fields.steps = one.steps end
		if one.w ~= nil then fields.w = one.w end
		if one.h ~= nil then fields.h = one.h end
		if one.place ~= nil then fields.place = one.place end
		items[i] = { discriminator = "object", fields = fields }
	end
	return { discriminator = "list", items = items }
end

function M.new(saved)
	--: is(saved, Optional(Json))
	--: returns(Visits)
	-- The last one of each is where that leads.
	local back, forth = {}, {} --: is(back, List(Entry)); is(forth, List(Entry))
	if saved ~= nil then
		local given = saved
		pcall(function()
			local fields = values.expect_fields(given)
			local behind, ahead = fields.back, fields.forth
			if behind ~= nil and ahead ~= nil then back, forth = read(behind), read(ahead) end
		end)
	end
	local function add(list, entry)
		--: is(list, List(Entry)); is(entry, Entry)
		--: returns()
		list[#list + 1] = entry
		if #list > MOST then table.remove(list, 1) end
	end
	local own = { left = function(entry)
		add(back, entry)
		forth = {}
	end, next = function(is_forth)
		local list = is_forth and forth or back
		return list[#list]
	end, went = function(is_forth, entry)
		table.remove(is_forth and forth or back)
		add(is_forth and back or forth, entry)
	end, drop = function(is_forth) table.remove(is_forth and forth or back) end, update_moved_addresses = function(after)
		for _, list in ipairs({ back, forth }) do
			for _, one in ipairs(list) do
				local now, name = after(one.address)
				if now then one.address, one.name = now, name or one.name end
			end
		end
	end, out = function()
		if #back == 0 and #forth == 0 then return nil end
		return { discriminator = "object", fields = { back = written(back), forth = written(forth) } }
	end } --: is(own, Visits)
	return own
end

M.Visits = Visits
return M
