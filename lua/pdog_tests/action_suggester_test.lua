-- The suggesters of the row of suggested actions, and how their suggestions are combined (actions.action_suggester).
local combined_action_suggesters = require("actions.combined_action_suggester")
local contextual_action_uses = require("actions.contextual_action_use_in_memory")
local coroutine_condition_variable = require("coroutine_condition_variable")
local default_action_suggesters = require("actions.default_action_suggester")
local follow_up_action_suggesters = require("actions.follow_up_action_suggester")
local recently_used_actions = require("actions.recently_used_actions_in_memory")
local support = ...
local eq = support.eq
local T = {}

local function fixed_suggester(reason, action_ids)
	return { suggest_actions = function()
		local suggestions = {}
		for i, action_id in ipairs(action_ids) do suggestions[i] = { suggested_action_id = action_id, suggestion_reason = reason } end
		return suggestions, nil
	end }
end

local function list_suggestions(suggester)
	local parts = {}
	for i, suggestion in ipairs(suggester.suggest_actions()) do parts[i] = suggestion.suggested_action_id .. " " .. suggestion.suggestion_reason end
	return table.concat(parts, ", ")
end

local function open_contextual_action_use(saved, max_remembered_context_count)
	local state = { saved = saved }
	state.reader, state.recorder, state.eraser = contextual_action_uses.create_in_memory_contextual_action_use({ saved_action_use_history = saved,
		max_remembered_context_count = max_remembered_context_count or 10, save_action_use_history = function(history) state.saved = history end })
	return state
end

local function list_frequent(state, context_name) return table.concat(state.reader.list_frequent_action_ids_in_context(context_name), " ") end

function T.suggesters_take_turns_without_repeating_an_action()
	local combined = combined_action_suggesters.create_combined_action_suggester({ is_action_suggestible = function(action_id) return action_id ~= "edit" end,
		action_suggesters = { fixed_suggester("first", { "edit", "copy", "rename" }), fixed_suggester("second", {}), fixed_suggester("third", { "copy", "convert", "move_to", "pick_color", "find" }) } })
	-- "copy" is both suggesters' first, so the third one adds its next, and the reason of "copy" is the first one's.
	eq(list_suggestions(combined), "copy first, convert third, rename first, move_to third, pick_color third, find third")
end

function T.the_recently_used_actions_are_saved_the_last_used_first_up_to_their_limit()
	local saved_action_ids = nil
	local _, action_use_recorder = recently_used_actions.create_in_memory_recently_used_actions({ saved_recently_used_action_ids = { "copy" }, max_remembered_action_count = 3,
		save_recently_used_action_ids = function(action_ids) saved_action_ids = table.concat(action_ids, " ") end, create_condition_variable = coroutine_condition_variable.create_condition_variable })
	for _, action_id in ipairs({ "crop", "edit", "rename", "crop" }) do action_use_recorder.record_action_use(action_id) end
	eq(saved_action_ids, "crop rename edit")
end

function T.the_default_selection_puts_unused_actions_first()
	local suggester = default_action_suggesters.create_default_action_suggester({ default_suggested_action_ids = { "copy", "rename", "convert" }, default_suggestion_reason = "ours",
		has_action_been_used = function(action_id) return action_id == "copy" end })
	eq(list_suggestions(suggester), "rename ours, convert ours, copy ours")
end

function T.only_actions_used_more_than_once_are_frequent_and_they_are_saved()
	local state = open_contextual_action_use(nil)
	state.recorder.record_action_use_in_context("folder", "copy")
	eq(list_frequent(state, "folder"), "")
	state.recorder.record_action_use_in_context("folder", "rename")
	state.recorder.record_action_use_in_context("folder", "rename")
	state.recorder.record_action_use_in_context("folder", "copy")
	state.recorder.record_action_use_in_context("folder", "rename")
	eq(list_frequent(state, "folder"), "rename copy")
	eq(list_frequent(state, "another folder"), "")
	eq(list_frequent(open_contextual_action_use(state.saved), "folder"), "rename copy")
	state.eraser.erase_action_use_history()
	eq(list_frequent(state, "folder"), "")
	eq(#state.saved.items, 0)
end

function T.the_context_used_in_least_recently_is_forgotten()
	local state = open_contextual_action_use(nil, 2)
	for _, context_name in ipairs({ "a", "b", "a", "c" }) do
		state.recorder.record_action_use_in_context(context_name, "copy")
		state.recorder.record_action_use_in_context(context_name, "copy")
	end
	eq(list_frequent(state, "a"), "copy")
	eq(list_frequent(state, "b"), "")
	eq(list_frequent(state, "c"), "copy")
	eq(#state.saved.items, 2)
end

function T.what_follows_the_action_used_last_is_suggested()
	local state = open_contextual_action_use(nil)
	local recorder, read_previously_used_action_id, eraser = follow_up_action_suggesters.create_follow_up_action_use_recorder({ contextual_action_use_recorder = state.recorder })
	local suggester = follow_up_action_suggesters.create_follow_up_action_suggester({ contextual_action_use_reader = state.reader, read_previously_used_action_id = read_previously_used_action_id,
		describe_follow_up_suggestion_reason = function(previous_action_id) return "after " .. previous_action_id end })
	eq(list_suggestions(suggester), "")
	for _, action_id in ipairs({ "copy", "rename", "copy", "rename", "copy" }) do recorder.record_action_use(action_id) end
	eq(list_suggestions(suggester), "rename after copy")
	eraser.erase_action_use_history()
	eq(list_suggestions(suggester), "")
end

return T
