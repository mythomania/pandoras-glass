-- Implements actions.contextual_action_use in memory, with the counting of actions.usage_tracker. Whoever constructs it saves the history, as JSON.
local action_use_history_erasers = require("actions.action_use_history_eraser")
local contextual_action_use = require("actions.contextual_action_use")
local json = require("web.json")
local usage_trackers = require("actions.usage_tracker")
local values = require("web.json_validation")

local M = {}

-- Two uses, the first of which already counts a little less.
local MIN_USE_WEIGHT_OF_FREQUENT_ACTION = 1.5

-- saved_action_use_history: as given to save_action_use_history, or nil at first. Anything else counts as nil.
-- max_remembered_context_count: beyond it, the context that was used in least recently is forgotten.
--: InMemoryContextualActionUseDependencies = { saved_action_use_history = Optional(json.Json), save_action_use_history = Function({ json.Json }, {}), max_remembered_context_count = Number }
--: is_data_type(InMemoryContextualActionUseDependencies)

local function parse_action_use_history(saved_history)
	--: is(saved_history, Optional(json.Json))
	--: returns(usage_trackers.UsageByContext, List(String))
	local usage_by_context, context_names_by_recency = {}, {} --: is(usage_by_context, usage_trackers.UsageByContext); is(context_names_by_recency, List(String))
	pcall(function()
		for i, saved_context in ipairs(values.expect_items(saved_history)) do
			local context = values.expect_fields(saved_context)
			local usage_by_action_id = {} --: is(usage_by_action_id, Map(String, usage_trackers.ActionUsage))
			for action_id, saved_usage in pairs(values.expect_fields(context.uses)) do
				local usage = values.expect_fields(saved_usage)
				usage_by_action_id[action_id] = { weight = values.expect_number(usage.weight), last_use_clock = values.expect_number(usage.at) }
			end
			local context_name = values.expect_text(context.name)
			usage_by_context[context_name], context_names_by_recency[i] = { clock = values.expect_number(context.clock), usage_by_action_id = usage_by_action_id }, context_name
		end
	end)
	return usage_by_context, context_names_by_recency
end

local function serialize_action_use_history(usage_by_context, context_names_by_recency)
	--: is(usage_by_context, usage_trackers.UsageByContext); is(context_names_by_recency, List(String))
	--: returns(json.Json)
	local saved_contexts = {} --: is(saved_contexts, List(json.Json))
	for _, context_name in ipairs(context_names_by_recency) do
		local context = usage_by_context[context_name]
		if not context then continue end
		local saved_uses = {} --: is(saved_uses, Map(String, json.Json))
		for action_id, usage in pairs(context.usage_by_action_id) do saved_uses[action_id] = { discriminator = "object", fields = { weight = usage.weight, at = usage.last_use_clock } } end
		saved_contexts[#saved_contexts + 1] = { discriminator = "object", fields = { name = context_name, clock = context.clock, uses = { discriminator = "object", fields = saved_uses } } }
	end
	return { discriminator = "list", items = saved_contexts }
end

function M.create_in_memory_contextual_action_use(dependencies)
	--: is(dependencies, InMemoryContextualActionUseDependencies)
	--: returns(contextual_action_use.ContextualActionUseReader, contextual_action_use.ContextualActionUseRecorder, action_use_history_erasers.ActionUseHistoryEraser)
	local usage_by_context, context_names_by_recency = parse_action_use_history(dependencies.saved_action_use_history)
	local function save()
		--: returns()
		dependencies.save_action_use_history(serialize_action_use_history(usage_by_context, context_names_by_recency))
	end
	local usage_tracker = usage_trackers.create_usage_tracker(usage_by_context, function() end)
	local contextual_action_use_reader = { list_frequent_action_ids_in_context = function(context_name)
		local context = usage_by_context[context_name]
		local frequent_action_ids, share_by_action_id = {}, {} --: is(frequent_action_ids, List(String)); is(share_by_action_id, Map(String, Number))
		for action_id, usage in pairs(context and context.usage_by_action_id or {}) do
			if usage.weight >= MIN_USE_WEIGHT_OF_FREQUENT_ACTION then
				frequent_action_ids[#frequent_action_ids + 1], share_by_action_id[action_id] = action_id, usage_tracker.estimate_usage_share({ context_name }, action_id)
			end
		end
		table.sort(frequent_action_ids, function(a, b)
			local share, other_share = share_by_action_id[a] or 0, share_by_action_id[b] or 0
			return share > other_share or share == other_share and a < b
		end)
		return frequent_action_ids, nil
	end } --: is(contextual_action_use_reader, contextual_action_use.ContextualActionUseReader)
	local contextual_action_use_recorder = { record_action_use_in_context = function(context_name, used_action_id)
		usage_tracker.record_use({ context_name }, used_action_id, nil)
		local new_context_names = { context_name } --: is(new_context_names, List(String))
		for _, other_context_name in ipairs(context_names_by_recency) do
			if other_context_name == context_name then continue end
			if #new_context_names < dependencies.max_remembered_context_count then new_context_names[#new_context_names + 1] = other_context_name
			else usage_by_context[other_context_name] = nil end
		end
		context_names_by_recency = new_context_names
		save()
		return true, nil
	end } --: is(contextual_action_use_recorder, contextual_action_use.ContextualActionUseRecorder)
	local action_use_history_eraser = { erase_action_use_history = function()
		for _, context_name in ipairs(context_names_by_recency) do usage_by_context[context_name] = nil end
		context_names_by_recency = {}
		save()
		return true, nil
	end } --: is(action_use_history_eraser, action_use_history_erasers.ActionUseHistoryEraser)
	return contextual_action_use_reader, contextual_action_use_recorder, action_use_history_eraser
end

return M
