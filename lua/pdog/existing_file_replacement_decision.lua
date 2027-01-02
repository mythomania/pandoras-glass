-- Decides what happens about a file that already has the name that something is to be saved as (docs/capture.md).
--: local lookup = require("pdog.save_destination_lookup")
--: local confirms = require("pdog.confirmation_dialog")

local M = {}

-- is_same_file(address, other_address). has_unsaved_changes(address): in a window, or kept. ask_to_confirm(question): nil: nothing can be replaced, as in a web page.
--: ReplacementDecisionDependencies = { is_same_file_address = Function({ String, String }, { Boolean }), has_unsaved_changes = Function({ String }, { Boolean }), ask_to_confirm = Optional(Function({ confirms.Asked }, {})) }
--: is_data_type(ReplacementDecisionDependencies)
-- saved_file_address: of what is being saved. on_approved(): it can be replaced, or nothing is there. on_refused(why). on_dialog_closed(): the question went away, whatever was answered.
--: ReplacementRequest = { resolved_destination = lookup.ResolvedSaveDestination, saved_file_address = String, on_approved = Function({}, {}), on_refused = Function({ String }, {}), on_dialog_closed = Function({}, {}) }
--: is_data_type(ReplacementRequest)
--: ReplacementDecision = Function({ ReplacementRequest }, {})

function M.create_existing_file_replacement_decision(dependencies)
	--: is(dependencies, ReplacementDecisionDependencies)
	--: returns(ReplacementDecision)
	return function(request)
		--: is(request, ReplacementRequest)
		--: returns()
		local destination = request.resolved_destination
		local existing_file, displayed_path = destination.replaceable_file, destination.displayed_destination_path
		if not existing_file then return request.on_approved() end
		if dependencies.is_same_file_address(existing_file.address, request.saved_file_address) then return request.on_refused(displayed_path .. " is the file that is open here. Type another name.") end
		local ask_to_confirm = dependencies.ask_to_confirm
		if not ask_to_confirm then return request.on_refused(displayed_path .. " already exists. Type another name.") end
		if dependencies.has_unsaved_changes(existing_file.address) then return request.on_refused(displayed_path .. " has unsaved changes. Type another name.") end
		ask_to_confirm({ question = "Replace “" .. destination.destination_file_name .. "”?", description = displayed_path .. " already exists. It is moved to the trash, and the new file gets its name.", yes = "Replace", is_destructive = true,
			run = request.on_approved, closed = request.on_dialog_closed })
	end
end

return M
