-- Suggests what is usually done in the folder that is open. Its recorder has to hear of each use there.
local action_suggester = require("actions.action_suggester")
local contextual_action_use = require("actions.contextual_action_use")
local recently_used_actions = require("actions.recently_used_actions")

local M = {}

-- The contexts are the addresses of folders. read_open_folder_address(): nil where what is open is in no folder, such as a screenshot that isn't saved.
-- For constructors that are given the address of the folder that is open.
--: OpenFolderAddressDependency = { read_open_folder_address = Function({}, { Optional(String) }) }
--: is_data_type(OpenFolderAddressDependency)
--: FolderActionUseRecorderDependencies = { contextual_action_use_recorder = contextual_action_use.ContextualActionUseRecorder, read_open_folder_address = Function({}, { Optional(String) }) }
--: is_data_type(FolderActionUseRecorderDependencies)
--: extends(FolderActionUseRecorderDependencies, contextual_action_use.ContextualActionUseRecorderDependency); extends(FolderActionUseRecorderDependencies, OpenFolderAddressDependency)

function M.create_folder_action_use_recorder(dependencies)
	--: is(dependencies, FolderActionUseRecorderDependencies)
	--: returns(recently_used_actions.ActionUseRecorder)
	return { record_action_use = function(used_action_id)
		local folder_address = dependencies.read_open_folder_address()
		if not folder_address then return true, nil end
		return dependencies.contextual_action_use_recorder.record_action_use_in_context(folder_address, used_action_id)
	end }
end

--: FolderActionSuggesterDependencies = { contextual_action_use_reader = contextual_action_use.ContextualActionUseReader, read_open_folder_address = Function({}, { Optional(String) }), folder_suggestion_reason = String }
--: is_data_type(FolderActionSuggesterDependencies)
--: extends(FolderActionSuggesterDependencies, contextual_action_use.ContextualActionUseReaderDependency); extends(FolderActionSuggesterDependencies, OpenFolderAddressDependency)

function M.create_folder_action_suggester(dependencies)
	--: is(dependencies, FolderActionSuggesterDependencies)
	--: returns(action_suggester.ActionSuggester)
	return { suggest_actions = function()
		local suggestions = {} --: is(suggestions, List(action_suggester.ActionSuggestion))
		local folder_address = dependencies.read_open_folder_address()
		if not folder_address then return suggestions, nil end
		local action_ids, read_error = dependencies.contextual_action_use_reader.list_frequent_action_ids_in_context(folder_address)
		if not action_ids then return nil, read_error end
		for i, action_id in ipairs(action_ids) do suggestions[i] = { suggested_action_id = action_id, suggestion_reason = dependencies.folder_suggestion_reason } end
		return suggestions, nil
	end }
end

return M
