-- Finds which of many sets of conditions match an item, without checking all of them. Used for rules about appearance, sounds and
-- notifications. See docs/finding.md, "Which conditions fit".
--
-- Each set is indexed under one of its conditions, or under each part of an "any of". Sets that can't be indexed are checked for every
-- item: those with only "not" conditions or empty texts, and empty sets.
-- "text has" conditions are indexed under the substring that has the fewest sets so far, so adding a set never requires rebuilding the
-- index.
local property = require("search.property")
local interval_tree = require("search.interval_tree")

local M = {}

-- candidate_count: The number of its conditions under which the set could be indexed.
--: function ConditionSet(T) return { folded_conditions = List(property.Condition), matched_value = T, containing_buckets = List(IndexBucket(T)), candidate_count = Number } end
-- The condition sets that are indexed under the same key. remove_bucket(): Called when the last set is removed.
--: function IndexBucket(T) return { condition_sets = Map(ConditionSet(T), Boolean), set_count = Number, next_rebalance_count = Number, remove_bucket = Function({}, {}) } end
-- add_conditions(conditions, value): Returns a function that removes them.
-- find_matches(properties, unread): Returns the values of all sets whose conditions match, in no particular order. The unread texts aren't
--   read, so conditions that depend on them don't match, not even negated ones.
--: function ConditionMatcher(T) return { add_conditions = Function({ List(property.Condition), T }, { Function({}, {}) }), find_matches = Function({ List(property.Property), Optional(List(property.UnreadText)) }, { List(T) }) } end
-- A place where a condition can be indexed. estimated_cost: The number of sets that are already there, plus a penalty for keys that match
--   many items.
-- get_buckets(): Returns the buckets, and creates them if they don't exist.
--: function BucketCandidate(T) return { estimated_cost = Number, get_buckets = Function({}, { List(IndexBucket(T)) }) } end

-- The possible lengths of indexed substrings, in bytes. The first one that the text is long enough for is used.
local SUBSTRING_LENGTHS = { 8, 4, 3, 2, 1 }
-- The length in bytes of the prefix that is indexed for "text is".
local TEXT_PREFIX_LENGTH = 60
-- The penalty for conditions that match many items: "has", "is so", and "text has" with one or two bytes.
local COMMON_CONDITION_COST = 16
-- When a bucket reaches this number of sets, and each time the number doubles, sets that can be indexed elsewhere are moved.
local MIN_REBALANCE_COUNT = 32

function M.create_condition_matcher()
	--: returns(ConditionMatcher(T))
	local buckets_by_text, buckets_by_substring, buckets_by_name, buckets_by_boolean, interval_trees_by_name, unindexed_bucket, bucket_counts_by_length = {}, {}, {}, {}, {}, nil, {}
	--: is(buckets_by_text, Map(String, IndexBucket(T))); is(buckets_by_substring, Map(String, IndexBucket(T))); is(buckets_by_name, Map(String, IndexBucket(T))); is(buckets_by_boolean, Map(String, IndexBucket(T)))
	--: is(interval_trees_by_name, Map(String, interval_tree.IntervalTree(IndexBucket(T)))); is(unindexed_bucket, Optional(IndexBucket(T))); is(bucket_counts_by_length, Map(Number, Number))

	local function create_bucket(remove_bucket)
		--: is(remove_bucket, Function({}, {}))
		--: returns(IndexBucket(T))
		return { condition_sets = {}, set_count = 0, next_rebalance_count = MIN_REBALANCE_COUNT, remove_bucket = remove_bucket }
	end
	local function create_candidate(buckets_by_key, key, extra_cost)
		--: is(buckets_by_key, Map(String, IndexBucket(T))); is(key, String); is(extra_cost, Number)
		--: returns(BucketCandidate(T))
		local existing_bucket = buckets_by_key[key]
		return { estimated_cost = (existing_bucket and existing_bucket.set_count or 0) + extra_cost, get_buckets = function()
			local bucket = buckets_by_key[key]
			if bucket then return { bucket } end
			local new_bucket = create_bucket(function() buckets_by_key[key] = nil end)
			buckets_by_key[key] = new_bucket
			return { new_bucket }
		end }
	end
	local function create_range_candidate(name, min_number, max_number)
		--: is(name, String); is(min_number, Number); is(max_number, Number)
		--: returns(BucketCandidate(T))
		local set_count, existing_tree = 0, interval_trees_by_name[name]
		-- Counts the sets at one end of the range, because the middle of an unlimited range isn't a number.
		if existing_tree then existing_tree.for_each_containing(min_number > -math.huge and min_number or max_number, function(bucket) set_count = set_count + bucket.set_count end) end
		return { estimated_cost = set_count + 1, get_buckets = function()
			local tree = interval_trees_by_name[name]
			if not tree then
				local new_tree = interval_tree.create_interval_tree(function() return create_bucket(function() end) end) --: is(new_tree, interval_tree.IntervalTree(IndexBucket(T)))
				tree = new_tree
				interval_trees_by_name[name] = new_tree
			end
			local bucket, containing_tree = tree.get_or_create_value(min_number, max_number), tree
			bucket.remove_bucket = function() containing_tree.remove_interval(min_number, max_number) end
			return { bucket }
		end }
	end

	local find_best_candidate
	-- Returns where the condition can be indexed, or nil. Names get the prefix "=", to distinguish an empty name from none.
	local function find_candidate(condition)
		--: is(condition, property.Condition)
		--: returns(Optional(BucketCandidate(T)))
		if condition.discriminator == "not" then return nil end
		if condition.discriminator == "any of" then
			local candidates, cost = {}, 0
			--: is(candidates, List(BucketCandidate(T)))
			for i, inner_condition in ipairs(condition.conditions) do
				local candidate = find_best_candidate({ inner_condition })
				if not candidate then return nil end
				candidates[i], cost = candidate, cost + candidate.estimated_cost
			end
			return { estimated_cost = cost, get_buckets = function()
				local buckets = {}
				--: is(buckets, List(IndexBucket(T)))
				for _, candidate in ipairs(candidates) do for _, bucket in ipairs(candidate.get_buckets()) do buckets[#buckets + 1] = bucket end end
				return buckets
			end }
		end
		local name = condition.name and "=" .. condition.name or ""
		if condition.discriminator == "has" then return create_candidate(buckets_by_name, name, COMMON_CONDITION_COST) end
		if condition.discriminator == "is so" then return create_candidate(buckets_by_boolean, name .. (condition.is_true and "\0yes" or "\0no"), COMMON_CONDITION_COST) end
		if condition.discriminator == "number from to" then return create_range_candidate("number " .. name, condition.min_number or -math.huge, condition.max_number or math.huge) end
		if condition.discriminator == "time from before" then return create_range_candidate("time " .. name, condition.from_unix_seconds or -math.huge, condition.before_unix_seconds or math.huge) end
		if condition.discriminator == "text is" then return create_candidate(buckets_by_text, name .. "\0" .. condition.text:sub(1, TEXT_PREFIX_LENGTH), 0) end
		if condition.discriminator ~= "text has" then return nil end
		local text, length = condition.text, 0
		for _, substring_length in ipairs(SUBSTRING_LENGTHS) do if #text >= substring_length then length = substring_length break end end
		if length == 0 then return nil end
		local cheapest_candidate = nil
		--: is(cheapest_candidate, Optional(BucketCandidate(T)))
		for position = 1, #text - length + 1 do
			local candidate = create_candidate(buckets_by_substring, text:sub(position, position + length - 1), 1)
			if not cheapest_candidate or candidate.estimated_cost < cheapest_candidate.estimated_cost then cheapest_candidate = candidate end
		end
		local chosen_candidate = cheapest_candidate
		if not chosen_candidate then return nil end
		return { estimated_cost = chosen_candidate.estimated_cost + (length < 3 and COMMON_CONDITION_COST or 0), get_buckets = function()
			local buckets = chosen_candidate.get_buckets()
			local first_bucket = buckets[1]
			if first_bucket and first_bucket.set_count == 0 then
				local remove_bucket = first_bucket.remove_bucket
				bucket_counts_by_length[length] = (bucket_counts_by_length[length] or 0) + 1
				first_bucket.remove_bucket = function()
					bucket_counts_by_length[length] = (bucket_counts_by_length[length] or 0) - 1
					if bucket_counts_by_length[length] == 0 then bucket_counts_by_length[length] = nil end
					remove_bucket()
				end
			end
			return buckets
		end }
	end
	find_best_candidate = function(conditions)
		--: is(conditions, List(property.Condition))
		--: returns(Optional(BucketCandidate(T)), Number)
		local cheapest_candidate, candidate_count = nil, 0
		--: is(cheapest_candidate, Optional(BucketCandidate(T)))
		for _, condition in ipairs(conditions) do
			local candidate = find_candidate(condition)
			if candidate then
				candidate_count = candidate_count + 1
				if not cheapest_candidate or candidate.estimated_cost < cheapest_candidate.estimated_cost then cheapest_candidate = candidate end
			end
		end
		return cheapest_candidate, candidate_count
	end

	local function remove_from_buckets(condition_set)
		--: is(condition_set, ConditionSet(T))
		--: returns()
		for _, bucket in ipairs(condition_set.containing_buckets) do
			if bucket.condition_sets[condition_set] then
				bucket.condition_sets[condition_set], bucket.set_count = nil, bucket.set_count - 1
				if bucket.set_count == 0 then bucket.remove_bucket() end
			end
		end
		condition_set.containing_buckets = {}
	end
	local function add_to_buckets(condition_set, candidate)
		--: is(condition_set, ConditionSet(T)); is(candidate, BucketCandidate(T))
		--: returns()
		condition_set.containing_buckets = candidate.get_buckets()
		for _, bucket in ipairs(condition_set.containing_buckets) do
			if not bucket.condition_sets[condition_set] then bucket.condition_sets[condition_set], bucket.set_count = true, bucket.set_count + 1 end
		end
	end

	local function rebalance(bucket)
		--: is(bucket, IndexBucket(T))
		--: returns()
		if bucket.set_count < bucket.next_rebalance_count then return end
		bucket.next_rebalance_count = bucket.set_count * 2
		local movable_sets = {}
		--: is(movable_sets, List(ConditionSet(T)))
		for condition_set in pairs(bucket.condition_sets) do if condition_set.candidate_count > 1 then movable_sets[#movable_sets + 1] = condition_set end end
		for _, condition_set in ipairs(movable_sets) do
			local candidate = find_best_candidate(condition_set.folded_conditions)
			-- Only moves a set if the other bucket is less than half as full, so that sets don't move back and forth.
			if candidate and candidate.estimated_cost * 2 < bucket.set_count then
				remove_from_buckets(condition_set)
				add_to_buckets(condition_set, candidate)
			end
		end
	end

	return { add_conditions = function(conditions, value)
		--: is(conditions, List(property.Condition))
		local folded_conditions = property.case_fold_conditions(conditions)
		local candidate, candidate_count = find_best_candidate(folded_conditions)
		local condition_set = { folded_conditions = folded_conditions, matched_value = value, containing_buckets = {}, candidate_count = candidate_count } --: is(condition_set, ConditionSet(T))
		if candidate then add_to_buckets(condition_set, candidate)
		else
			local bucket = unindexed_bucket or create_bucket(function() unindexed_bucket = nil end)
			unindexed_bucket = bucket
			add_to_buckets(condition_set, { estimated_cost = 0, get_buckets = function() return { bucket } end })
		end
		for _, bucket in ipairs(condition_set.containing_buckets) do rebalance(bucket) end
		return function() remove_from_buckets(condition_set) end
	end, find_matches = function(properties, unread)
		--: is(properties, List(property.Property)); is(unread, Optional(List(property.UnreadText)))
		local folded_properties, matched_values, seen_sets, visited_buckets = property.case_fold_properties(properties), {}, {}, {}
		--: is(matched_values, List(T)); is(seen_sets, Map(ConditionSet(T), Boolean)); is(visited_buckets, Map(IndexBucket(T), Boolean))
		local function visit_bucket(bucket)
			--: is(bucket, Optional(IndexBucket(T)))
			--: returns()
			if not bucket or visited_buckets[bucket] then return end
			visited_buckets[bucket] = true
			for condition_set in pairs(bucket.condition_sets) do
				if not seen_sets[condition_set] then
					seen_sets[condition_set] = true
					if property.matches_case_folded_conditions(folded_properties, condition_set.folded_conditions, unread) then matched_values[#matched_values + 1] = condition_set.matched_value end
				end
			end
		end
		local function visit_ranges(key_prefix, name, number)
			--: is(key_prefix, String); is(name, String); is(number, Number)
			--: returns()
			for _, tree_key in ipairs({ key_prefix .. "=" .. name, key_prefix }) do
				local tree = interval_trees_by_name[tree_key]
				if tree then tree.for_each_containing(number, visit_bucket) end
			end
		end
		visit_bucket(unindexed_bucket)
		for _, folded_property in ipairs(folded_properties) do
			local name = "=" .. folded_property.name
			visit_bucket(buckets_by_name[name])
			if folded_property.discriminator == "text" then
				local text = folded_property.text
				local text_key = "\0" .. text:sub(1, TEXT_PREFIX_LENGTH)
				visit_bucket(buckets_by_text[name .. text_key])
				visit_bucket(buckets_by_text[text_key])
				for length in pairs(bucket_counts_by_length) do
					for position = 1, #text - length + 1 do
						local bucket = buckets_by_substring[text:sub(position, position + length - 1)]
						if bucket then visit_bucket(bucket) end
					end
				end
			elseif folded_property.discriminator == "number" then visit_ranges("number ", folded_property.name, folded_property.number)
			elseif folded_property.discriminator == "time" then visit_ranges("time ", folded_property.name, folded_property.unix_seconds)
			else
				local boolean_key = folded_property.is_true and "\0yes" or "\0no"
				visit_bucket(buckets_by_boolean[name .. boolean_key])
				visit_bucket(buckets_by_boolean[boolean_key])
			end
		end
		return matched_values
	end }
end

return M
