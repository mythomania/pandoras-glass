-- Which actions the buttons beside a window have, and how the menu with all of them is arranged. Both follow from what can be done now and from everything.shipped, not from what kind of thing it is.
--
--   offered.first(slots, is_left_out, most) -> the ids of the most used actions. slots: as in the marking menu. is_left_out(id): it has a control of its own
--   offered.groups(ids, groups, choice_of) -> for ui.chooser. groups: everything.shipped's. The first group also gets the ids that are in none
local choosers = require("ui.chooser")

local M = {}

--: Group = { label = String, ids = String }

-- The horizontal and vertical slots are the easiest to reach, so they have what is used most.
local ORDER = { 5, 3, 7, 1, 4, 6, 8, 2 } --: is(ORDER, List(Number))

function M.first(slots, is_left_out, most)
	--: is(slots, Map(Number, String)); is(is_left_out, Function({ String }, { Boolean })); is(most, Number)
	local out = {} --: is(out, List(String))
	for _, slot in ipairs(ORDER) do
		local id = slots[slot]
		if id and #out < most and not is_left_out(id) then out[#out + 1] = id end
	end
	return out
end
--: is_function(M.first, { Map(Number, String), Function({ String }, { Boolean }), Number }, { List(String) })

function M.groups(ids, groups, choice_of)
	--: is(ids, List(String)); is(groups, List(Group)); is(choice_of, Function({ String }, { choosers.Choice }))
	local there, lists = {}, {} --: is(there, Set(String)); is(lists, List(List(choosers.Choice)))
	for _, id in ipairs(ids) do there[id] = true end
	for i, group in ipairs(groups) do
		local all = {} --: is(all, List(choosers.Choice))
		for id in group.ids:gmatch("%S+") do
			if there[id] then
				local one = choice_of(id)
				all[#all + 1], there[id] = one, nil
			end
		end
		lists[#lists + 1] = all
	end
	local first = lists[1] or {}
	for _, id in ipairs(ids) do if there[id] then first[#first + 1] = choice_of(id) end end
	local shown = {} --: is(shown, List(choosers.Group))
	for i, group in ipairs(groups) do
		local all = lists[i] or {}
		if #all > 0 then shown[#shown + 1] = { label = group.label, is = "do", choices = all } end
	end
	return shown
end
--: is_function(M.groups, { List(String), List(Group), Function({ String }, { choosers.Choice }) }, { List(choosers.Group) })

return M
