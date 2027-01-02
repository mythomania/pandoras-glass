-- Merges two changes of a value that were both made from the same common value: of a list item by item, and of a record field by field.
--
-- Where both changed the same item, or moved it to different places, only that item is in conflict. Everything else is merged, so there are three results, which differ only in what is in conflict:
-- the current value, the other value and the common value, each with all changes that don't conflict. Merging these three again gives the same.
local document_diff = require("documents.document_diff")
local entry_states = require("declared_state.declared_entry_state")
local targets = require("declared_state.declared_state_target")

local M = {}

--: local DeclaredValue = targets.DeclaredValue
-- Each is nil if that side has no value.
--: MergedDeclaredValues = { merged_current_value = Optional(DeclaredValue), merged_other_value = Optional(DeclaredValue), merged_common_value = Optional(DeclaredValue) }
-- changed_item: nil if the item was removed.
--: ListItemChange = { changed_item = Optional(DeclaredValue) }
-- What one side did to the common list. inserted_items_by_gap: in front of the common item with this index, or behind the last one.
--: DeclaredListChangesSinceCommonValue = { change_by_common_index = Map(Number, ListItemChange), inserted_items_by_gap = Map(Number, List(DeclaredValue)) }

local function canonical_text(value)
	--: is(value, Optional(DeclaredValue))
	--: returns(String)
	return value == nil and "" or entry_states.canonical_text_from_declared_value(value)
end

function M.is_completely_merged(merged_values)
	--: is(merged_values, MergedDeclaredValues)
	--: returns(Boolean)
	local current_text = canonical_text(merged_values.merged_current_value)
	return current_text == canonical_text(merged_values.merged_other_value) and current_text == canonical_text(merged_values.merged_common_value)
end

local function get_list_items(value)
	--: is(value, DeclaredValue)
	--: returns(Optional(List(DeclaredValue)))
	if type(value) ~= "table" then return nil end
	if value.discriminator == "declared list" then return value.declared_list_items else return nil end
end
local function get_record_fields(value)
	--: is(value, DeclaredValue)
	--: returns(Optional(Map(String, DeclaredValue)))
	if type(value) ~= "table" then return nil end
	if value.discriminator == "declared record" then return value.declared_record_fields else return nil end
end

local function list_canonical_texts(items)
	--: is(items, List(DeclaredValue))
	--: returns(List(String))
	local texts = {} --: is(texts, List(String))
	for i, item in ipairs(items) do texts[i] = canonical_text(item) end
	return texts
end

local function find_list_changes(common_items, changed_items)
	--: is(common_items, List(DeclaredValue)); is(changed_items, List(DeclaredValue))
	--: returns(DeclaredListChangesSinceCommonValue)
	local changed_index_by_common_index = document_diff.map_unchanged_items(list_canonical_texts(common_items), list_canonical_texts(changed_items))
	local changes = { change_by_common_index = {}, inserted_items_by_gap = {} } --: is(changes, DeclaredListChangesSinceCommonValue)
	local common_index, changed_index = 1, 1
	for common_end = 1, #common_items + 1 do
		local changed_end = common_end == #common_items + 1 and #changed_items + 1 or changed_index_by_common_index[common_end]
		if not changed_end then continue end
		-- Between two items that stayed: the first ones replace each other in turn, and the rest was removed or inserted.
		while common_index < common_end do
			changes.change_by_common_index[common_index] = { changed_item = changed_index < changed_end and changed_items[changed_index] or nil }
			common_index, changed_index = common_index + 1, math.min(changed_index + 1, changed_end)
		end
		if changed_index < changed_end then changes.inserted_items_by_gap[common_end] = { unpack(changed_items, changed_index, changed_end - 1) } end
		common_index, changed_index = common_end + 1, changed_end + 1
	end
	return changes
end

-- What both inserted at the same place: what both have in common once, and the rest of both. Which of two rests comes first depends only on what is in them, so that every computer gets the same.
local function join_insertions(current_items, other_items)
	--: is(current_items, List(DeclaredValue)); is(other_items, List(DeclaredValue))
	--: returns(List(DeclaredValue))
	local other_index_by_current_index = document_diff.map_unchanged_items(list_canonical_texts(current_items), list_canonical_texts(other_items))
	local joined_items, current_index, other_index = {}, 1, 1 --: is(joined_items, List(DeclaredValue))
	for current_end = 1, #current_items + 1 do
		local other_end = current_end == #current_items + 1 and #other_items + 1 or other_index_by_current_index[current_end]
		if not other_end then continue end
		local first_rest, second_rest = { unpack(current_items, current_index, current_end - 1) }, { unpack(other_items, other_index, other_end - 1) }
		if table.concat(list_canonical_texts(first_rest)) > table.concat(list_canonical_texts(second_rest)) then first_rest, second_rest = second_rest, first_rest end
		for _, items in ipairs({ first_rest, second_rest }) do for _, item in ipairs(items) do joined_items[#joined_items + 1] = item end end
		if current_items[current_end] ~= nil then joined_items[#joined_items + 1] = current_items[current_end] end
		current_index, other_index = current_end + 1, other_end + 1
	end
	return joined_items
end

local function count_texts(items)
	--: is(items, List(DeclaredValue))
	--: returns(Map(String, Number))
	local counts = {} --: is(counts, Map(String, Number))
	for _, text in ipairs(list_canonical_texts(items)) do counts[text] = (counts[text] or 0) + 1 end
	return counts
end

-- How often an item has to be there after merging.
local function merge_counts(common_count, current_count, other_count)
	--: is(common_count, Number); is(current_count, Number); is(other_count, Number)
	--: returns(Number)
	if current_count == other_count or other_count == common_count then return current_count end
	if current_count == common_count then return other_count end
	return current_count + other_count - common_count
end

local function merge_lists_once(common_items, current_items, other_items)
	--: is(common_items, List(DeclaredValue)); is(current_items, List(DeclaredValue)); is(other_items, List(DeclaredValue))
	--: returns(MergedDeclaredValues)
	local current_changes, other_changes = find_list_changes(common_items, current_items), find_list_changes(common_items, other_items)
	local common_counts, current_counts, other_counts = count_texts(common_items), count_texts(current_items), count_texts(other_items)
	-- The canonical texts of items of which it's not clear where or how often they belong in the list, as when one side moved an item that the other one removed. What the sides did with these stays
	-- with each side.
	local is_contested = {} --: is(is_contested, Set(String))
	local function is_item_contested(item)
		--: is(item, Optional(DeclaredValue))
		--: returns(Boolean)
		return item ~= nil and is_contested[canonical_text(item)] == true
	end

	while true do
		local merged_current, merged_other, merged_common = {}, {}, {} --: is(merged_current, List(DeclaredValue)); is(merged_other, List(DeclaredValue)); is(merged_common, List(DeclaredValue))
		local merged_counts, newly_contested = {}, {} --: is(merged_counts, Map(String, Number)); is(newly_contested, Set(String))
		-- Items that were merged field by field are gone on both sides, and a new one is there instead.
		local replaced_counts = {} --: is(replaced_counts, Map(String, Number))
		local function add_items(current_item, other_item, common_item)
			--: is(current_item, Optional(DeclaredValue)); is(other_item, Optional(DeclaredValue)); is(common_item, Optional(DeclaredValue))
			--: returns()
			merged_current[#merged_current + 1], merged_other[#merged_other + 1], merged_common[#merged_common + 1] = current_item, other_item, common_item
		end
		local function add_merged_item(item)
			--: is(item, Optional(DeclaredValue))
			--: returns()
			if item == nil then return end
			add_items(item, item, item)
			local text = canonical_text(item)
			merged_counts[text] = (merged_counts[text] or 0) + 1
		end
		local function add_insertions(gap)
			--: is(gap, Number)
			--: returns()
			local current_inserted, other_inserted = current_changes.inserted_items_by_gap[gap] or {}, other_changes.inserted_items_by_gap[gap] or {}
			local clear_current, clear_other = {}, {} --: is(clear_current, List(DeclaredValue)); is(clear_other, List(DeclaredValue))
			for _, item in ipairs(current_inserted) do if is_item_contested(item) then add_items(item, nil, nil) else clear_current[#clear_current + 1] = item end end
			for _, item in ipairs(other_inserted) do if is_item_contested(item) then add_items(nil, item, nil) else clear_other[#clear_other + 1] = item end end
			for _, item in ipairs(join_insertions(clear_current, clear_other)) do add_merged_item(item) end
		end
		for i, common_item in ipairs(common_items) do
			add_insertions(i)
			local current_change, other_change = current_changes.change_by_common_index[i], other_changes.change_by_common_index[i]
			local current_item, other_item = common_item, common_item --: is(current_item, Optional(DeclaredValue)); is(other_item, Optional(DeclaredValue))
			if current_change then current_item = current_change.changed_item end
			if other_change then other_item = other_change.changed_item end
			if (current_change or other_change) and (is_item_contested(common_item) or is_item_contested(current_item) or is_item_contested(other_item)) then add_items(current_item, other_item, common_item)
			elseif not current_change then add_merged_item(other_item)
			elseif not other_change or canonical_text(current_item) == canonical_text(other_item) then add_merged_item(current_item)
			else
				local merged = nil --: is(merged, Optional(MergedDeclaredValues))
				if current_item ~= nil and other_item ~= nil then merged = M.merge_declared_values(common_item, current_item, other_item) end
				local is_unchanged = merged ~= nil and canonical_text(merged.merged_current_value) == canonical_text(current_item) and canonical_text(merged.merged_other_value) == canonical_text(other_item)
				if merged and not is_unchanged then
					add_items(merged.merged_current_value, merged.merged_other_value, merged.merged_common_value)
					for _, item in ipairs({ common_item, current_item, other_item }) do replaced_counts[canonical_text(item)] = (replaced_counts[canonical_text(item)] or 0) + 1 end
				else
					add_items(current_item, other_item, common_item)
					for _, item in ipairs({ common_item, current_item or common_item, other_item or common_item }) do newly_contested[canonical_text(item)] = true end
				end
			end
		end
		add_insertions(#common_items + 1)
		for _, counts in ipairs({ common_counts, current_counts, other_counts }) do
			for text in pairs(counts) do
				if is_contested[text] or replaced_counts[text] then continue end
				if (merged_counts[text] or 0) ~= merge_counts(common_counts[text] or 0, current_counts[text] or 0, other_counts[text] or 0) then newly_contested[text] = true end
			end
		end
		local has_new = false
		for text in pairs(newly_contested) do
			has_new = has_new or not is_contested[text]
			is_contested[text] = true
		end
		if not has_new then
			return {
				merged_current_value = { discriminator = "declared list", declared_list_items = merged_current }, merged_other_value = { discriminator = "declared list", declared_list_items = merged_other },
				merged_common_value = { discriminator = "declared list", declared_list_items = merged_common },
			}
		end
	end
end

-- The result if at most one side differs from the common value, or both made the same change.
local function merge_one_sided_change(common_value, current_value, other_value)
	--: is(common_value, Optional(DeclaredValue)); is(current_value, Optional(DeclaredValue)); is(other_value, Optional(DeclaredValue))
	--: returns(Optional(MergedDeclaredValues))
	local common_text, current_text, other_text = canonical_text(common_value), canonical_text(current_value), canonical_text(other_value)
	if current_text == other_text or other_text == common_text then return { merged_current_value = current_value, merged_other_value = current_value, merged_common_value = current_value } end
	if current_text == common_text then return { merged_current_value = other_value, merged_other_value = other_value, merged_common_value = other_value } end
	return nil
end

-- Merging can show that something in conflict isn't, as when one side moved an item behind another one that is gone now. So the results are merged again until nothing changes any more.
local function merge_lists(common_items, current_items, other_items)
	--: is(common_items, List(DeclaredValue)); is(current_items, List(DeclaredValue)); is(other_items, List(DeclaredValue))
	--: returns(MergedDeclaredValues)
	local merged = merge_lists_once(common_items, current_items, other_items)
	for _ = 1, #common_items + #current_items + #other_items do
		local common_value, current_value, other_value = merged.merged_common_value, merged.merged_current_value, merged.merged_other_value
		local one_sided = merge_one_sided_change(common_value, current_value, other_value)
		if one_sided then return one_sided end
		if common_value == nil or current_value == nil or other_value == nil then break end
		merged = merge_lists_once(get_list_items(common_value) or {}, get_list_items(current_value) or {}, get_list_items(other_value) or {})
		if canonical_text(common_value) == canonical_text(merged.merged_common_value) and canonical_text(current_value) == canonical_text(merged.merged_current_value) and canonical_text(other_value) == canonical_text(merged.merged_other_value) then break end
	end
	return merged
end

local function merge_record_fields(common_fields, current_fields, other_fields)
	--: is(common_fields, Map(String, DeclaredValue)); is(current_fields, Map(String, DeclaredValue)); is(other_fields, Map(String, DeclaredValue))
	--: returns(MergedDeclaredValues)
	local merged_current, merged_other, merged_common = {}, {}, {} --: is(merged_current, Map(String, DeclaredValue)); is(merged_other, Map(String, DeclaredValue)); is(merged_common, Map(String, DeclaredValue))
	for _, fields in ipairs({ common_fields, current_fields, other_fields }) do
		for name in pairs(fields) do
			local merged = M.merge_declared_values(common_fields[name], current_fields[name], other_fields[name])
			merged_current[name], merged_other[name], merged_common[name] = merged.merged_current_value, merged.merged_other_value, merged.merged_common_value
		end
	end
	return {
		merged_current_value = { discriminator = "declared record", declared_record_fields = merged_current }, merged_other_value = { discriminator = "declared record", declared_record_fields = merged_other },
		merged_common_value = { discriminator = "declared record", declared_record_fields = merged_common },
	}
end

-- A name that occurs once has a value, and one that occurs several times a list. So if a value is an item of all the lists here, it's taken as a list with one item. Returns nil if they can't all be
-- taken as lists.
local function take_as_lists(values)
	--: is(values, List(DeclaredValue))
	--: returns(Optional(List(List(DeclaredValue))))
	local lists = {} --: is(lists, List(List(DeclaredValue)))
	for i, value in ipairs(values) do
		local items = get_list_items(value)
		if not items then
			for _, other_value in ipairs(values) do
				local other_items, is_item = get_list_items(other_value), false
				for _, item in ipairs(other_items or {}) do is_item = is_item or canonical_text(item) == canonical_text(value) end
				if other_items and not is_item then return nil end
			end
		end
		lists[i] = items or { value }
	end
	return lists
end

-- nil: the side has no value.
function M.merge_declared_values(common_value, current_value, other_value)
	--: is(common_value, Optional(DeclaredValue)); is(current_value, Optional(DeclaredValue)); is(other_value, Optional(DeclaredValue))
	--: returns(MergedDeclaredValues)
	local one_sided = merge_one_sided_change(common_value, current_value, other_value)
	if one_sided then return one_sided end
	local unmerged = { merged_current_value = current_value, merged_other_value = other_value, merged_common_value = common_value } --: is(unmerged, MergedDeclaredValues)
	if common_value == nil or current_value == nil or other_value == nil then return unmerged end
	local common_fields, current_fields, other_fields = get_record_fields(common_value), get_record_fields(current_value), get_record_fields(other_value)
	if common_fields and current_fields and other_fields then return merge_record_fields(common_fields, current_fields, other_fields) end
	if not get_list_items(common_value) and not get_list_items(current_value) and not get_list_items(other_value) then return unmerged end
	local lists = take_as_lists({ common_value, current_value, other_value })
	local common_items, current_items, other_items = lists and lists[1], lists and lists[2], lists and lists[3]
	if not common_items or not current_items or not other_items then return unmerged end
	local merged = merge_lists(common_items, current_items, other_items)
	if get_list_items(common_value) and get_list_items(current_value) and get_list_items(other_value) then return merged end
	local function unwrap(value)
		--: is(value, Optional(DeclaredValue))
		--: returns(Optional(DeclaredValue))
		local items = value ~= nil and get_list_items(value) or nil
		if items and #items < 2 then return items[1] end
		return value
	end
	return { merged_current_value = unwrap(merged.merged_current_value), merged_other_value = unwrap(merged.merged_other_value), merged_common_value = unwrap(merged.merged_common_value) }
end

return M
