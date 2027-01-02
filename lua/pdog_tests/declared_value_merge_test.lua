-- Merging two changes of a list or a record (declared_state.declared_value_merge).
local declared_value_merge = require("declared_state.declared_value_merge")
local entry_states = require("declared_state.declared_entry_state")
local support = ...
local eq = support.eq
local T = {}

-- A list of single letters, as "a b c". A text with "=" is a record: "a=1,b=2".
local function list(text)
	local items = {}
	for word in text:gmatch("%S+") do
		if not word:find("=", 1, true) then items[#items + 1] = word continue end
		local fields = {}
		for name, field_value in word:gmatch("(%w+)=(%w+)") do fields[name] = field_value end
		items[#items + 1] = { discriminator = "declared record", declared_record_fields = fields }
	end
	return { discriminator = "declared list", declared_list_items = items }
end
local function describe(value)
	if value == nil then return "nothing" end
	if type(value) ~= "table" then return value end
	if value.discriminator == "declared record" then
		local fields = {}
		for name, field_value in pairs(value.declared_record_fields) do fields[#fields + 1] = name .. "=" .. field_value end
		table.sort(fields)
		return table.concat(fields, ",")
	end
	local words = {}
	for i, item in ipairs(value.declared_list_items) do words[i] = describe(item) end
	return table.concat(words, " ")
end
local function merge(common, current, other)
	local merged = declared_value_merge.merge_declared_values(common, current, other)
	if declared_value_merge.is_completely_merged(merged) then return describe(merged.merged_current_value) end
	return describe(merged.merged_current_value) .. " | " .. describe(merged.merged_other_value) .. " | " .. describe(merged.merged_common_value)
end
local function merge_lists(common, current, other) return merge(list(common), list(current), list(other)) end

function T.different_items()
	eq(merge_lists("a b c", "A b c", "a b C"), "A b C")
	eq(merge_lists("a b", "A b", "a B"), "A B")
	eq(merge_lists("a b c", "b c", "a b C"), "b C")
	eq(merge_lists("a b c", "a x b c", "a b c y"), "a x b c y")
	eq(merge_lists("a b c", "c a b", "a b c d"), "c a b d")
	eq(merge_lists("a b c", "a c", "b c"), "c")
	eq(merge_lists("a", "a x", "a x"), "a x")
	eq(merge_lists("a a", "a a a", "a a b"), merge_lists("a a", "a a b", "a a a"))
end

-- Both added something at the same place: everything is kept, in the same order on both computers.
function T.both_add_at_the_same_place()
	eq(merge_lists("a", "a x", "a y"), "a x y")
	eq(merge_lists("a", "a y", "a x"), "a x y")
	eq(merge_lists("", "b c x", "a c y"), "a b c x y")
end

function T.only_the_same_item_is_in_conflict()
	eq(merge_lists("a b c", "a X C", "N a Y c"), "N a X C | N a Y C | N a b C")
	eq(merge_lists("a b c", "a c", "A B c"), "A c | A B c | A b c")
	-- One moved what the other one removed, and both moved the same one to different places.
	eq(merge_lists("a b c", "b c a", "b c D"), "b c a D | b c D | a b c D")
	eq(merge_lists("a b c d", "b a c d", "b c d a x"), "b a c d x | b c d a x | a b c d x")
end

function T.fields_of_the_same_item()
	eq(merge_lists("k=a,r=1,s=1 b", "k=a,r=2,s=1 b", "k=a,r=1,s=2 b"), "k=a,r=2,s=2 b")
	eq(merge_lists("k=a,r=1,s=1 b", "k=a,r=2,s=1 b", "k=a,r=3,s=2 c"), "k=a,r=2,s=2 c | k=a,r=3,s=2 c | k=a,r=1,s=2 c")
end

function T.a_single_value_and_a_list()
	eq(merge("a", list("a b"), list("c a")), "c a b")
	eq(merge(list("a b"), "a", list("a b c")), "a c")
	eq(merge(list("a b"), "a", "b"), "nothing")
	eq(merge("a", "b", "c"), "b | c | a")
	eq(merge("a", list("x"), "c"), "x | c | a")
	eq(merge("a", nil, "c"), "nothing | c | a")
	eq(merge("a", nil, "a"), "nothing")
end

-- For random lists: both sides give the same result, merging the results again changes nothing, and nothing that only one side changed gets lost or comes back.
function T.random_lists()
	local state = 7
	local function random(low, high)
		state = (state * 48271) % 2147483647
		return low + state % (high - low + 1)
	end
	local function change(items)
		local changed = { unpack(items) }
		for _ = 1, random(0, 3) do
			local kind, position = random(1, 4), random(1, #changed + 1)
			if kind == 1 then table.insert(changed, position, ("%d"):format(random(1, 9)))
			elseif position <= #changed then
				if kind == 2 then table.remove(changed, position) elseif kind == 3 then changed[position] = ("%d"):format(random(1, 9)) else table.insert(changed, random(1, #changed), (table.remove(changed, position))) end
			end
		end
		return changed
	end
	local function create_list(items) return { discriminator = "declared list", declared_list_items = items } end
	local function count(value)
		local counts = {}
		for _, item in ipairs(value.declared_list_items) do counts[item] = (counts[item] or 0) + 1 end
		return counts
	end
	local merged_count = 0
	for round = 1, 4000 do
		local common_items = {}
		for i = 1, random(0, 6) do common_items[i] = ("%d"):format(random(1, 9)) end
		local common, current, other = create_list(common_items), create_list(change(common_items)), create_list(change(common_items))
		local message = ("round %d: %s / %s / %s"):format(round, describe(common), describe(current), describe(other))
		local merged, swapped = declared_value_merge.merge_declared_values(common, current, other), declared_value_merge.merge_declared_values(common, other, current)
		eq(describe(swapped.merged_other_value), describe(merged.merged_current_value), message)
		eq(describe(swapped.merged_current_value), describe(merged.merged_other_value), message)
		eq(describe(swapped.merged_common_value), describe(merged.merged_common_value), message)
		local again = declared_value_merge.merge_declared_values(merged.merged_common_value, merged.merged_current_value, merged.merged_other_value)
		eq(describe(again.merged_current_value), describe(merged.merged_current_value), message)
		eq(describe(again.merged_other_value), describe(merged.merged_other_value), message)
		if not declared_value_merge.is_completely_merged(merged) then continue end
		merged_count = merged_count + 1
		local common_count, current_count, other_count, result_count = count(common), count(current), count(other), count(merged.merged_current_value)
		for item = 1, 9 do
			local key = ("%d"):format(item)
			local c, m, o = common_count[key] or 0, current_count[key] or 0, other_count[key] or 0
			local wanted = (m == o or o == c) and m or m == c and o or m + o - c
			eq(result_count[key] or 0, wanted, message .. " gives " .. describe(merged.merged_current_value))
		end
	end
	assert(merged_count > 2000, merged_count)
	assert(entry_states.are_entry_states_equal(nil, nil))
end

return T
