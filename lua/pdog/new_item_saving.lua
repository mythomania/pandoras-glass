-- Saving something as a new item: asking where with a prompt, writing it there, and asking again if that fails (docs/capture.md).
--
-- A file that is replaced stays in its place until the new one is completely written: the new one is written beside it, under a free name,
-- then the old one is moved to the trash, and then the new one gets its name.
--: local actions = require("actions.action")
--: local doing = require("pdog.undoable_actions")
--: local json = require("web.json")
--: local lookup = require("pdog.save_destination_lookup")
--: local item_access = require("pdog.read_only_item_access")
--: local parsing = require("pdog.typed_save_path_parsing")
local places = require("actions.new_item_location")
--: local prompts = require("pdog.status_line_text_prompt")
--: local replacing = require("pdog.existing_file_replacement_decision")
--: local way = require("pdog.viewer")
local thing = require("pdog.resource")
local texts = require("unicode.text_operations")

local M = {}

-- What of a window saving uses. saved_item_address(): of what it shows now. record_done_change(change): into its history.
--: SaveRequestingWindow = {
--:   prompt_view = prompts.StatusLinePromptView,
--:   saved_item_address = Function({}, { String }),
--:   show_save_message = Function({ String }, {}),
--:   record_done_change = Function({ way.Change }, {}),
--:   is_window_closed = Function({}, { Boolean }),
--:   bring_window_to_front = Function({}, {}),
--: }
--: is_data_type(SaveRequestingWindow)
-- on_file_written(saved_address, creation_change): creation_change is nil if a file was replaced. on_save_abandoned(): nothing was saved, and nothing else follows.
--: NewItemSaveRequest = { save_requesting_window = SaveRequestingWindow, new_item_content_request = way.NewItemContentRequest, on_file_written = Function({ String, Optional(way.Change) }, {}), on_save_abandoned = Function({}, {}) }
--: is_data_type(NewItemSaveRequest)
-- choose_new_item_location(save_requesting_window, parameter, arguments, on_chosen): on_chosen(argument) or on_chosen(nil) if the person gave up; returns a function that withdraws the question.
--: NewItemSaving = {
--:   choose_new_item_location = Function({ SaveRequestingWindow, actions.ActionParameter, actions.ActionArguments, Function({ Optional(json.Json) }, {}) }, { Function({}, {}) }),
--:   save_new_item = Function({ NewItemSaveRequest }, {}),
--: }
--: is_data_type(NewItemSaving)

-- find_default_folder_address(saved_item_address): where a relative path leads at first; nil: nowhere.
-- show_folder_with_prompt(folder_address): opens a window of the folder, which takes the prompt over; nil: there are no folder windows.
-- create_new_item_file(name, content, folder_address, on_created(change, why, address)): under a free name, if the name is taken.
-- replaced_file_operations: nil: nothing can be replaced. In it, on_renamed(why) and on_removed(why) get "" if it went well.
-- adjust_unfinished_save_count(by): the program doesn't end while one is unfinished.
--: ReplacedFileOperations = {
--:   move_item_to_trash = Function({ thing.Resource, doing.Done }, {}),
--:   rename_item = Function({ thing.Resource, String, Function({ String }, {}) }, {}),
--:   remove_new_file = Function({ thing.Resource, Function({ String }, {}) }, {}),
--: }
--: is_data_type(ReplacedFileOperations)
--: NewItemSavingDependencies = {
--:   parse_typed_path = Function({ String }, { Optional(parsing.ParsedSavePath), String }),
--:   look_up_destination = lookup.SaveDestinationLookup,
--:   decide_about_existing_file = replacing.ReplacementDecision,
--:   new_item_prompt_host = prompts.StatusLinePromptHost,
--:   find_default_folder_address = Function({ String }, { Optional(String) }),
--:   show_folder_with_prompt = Optional(Function({ String }, {})),
--:   written_item_access = item_access.ReadOnlyItemAccess,
--:   create_new_item_file = Function({ String, way.Content, String, doing.Added }, {}),
--:   replaced_file_operations = Optional(ReplacedFileOperations),
--:   adjust_unfinished_save_count = Function({ Number }, {}),
--:   report_save_failure_of_closed_window = Function({ String }, {}),
--: }
--: is_data_type(NewItemSavingDependencies)

function M.create_new_item_saving(dependencies)
	--: is(dependencies, NewItemSavingDependencies)
	--: returns(NewItemSaving)

	-- previous_location, save_failure_reason: of an attempt that failed, whose path is to be corrected.
	local function ask_for_new_item_location(save_requesting_window, parameter, arguments, previous_location, save_failure_reason, on_chosen)
		--: is(save_requesting_window, SaveRequestingWindow); is(parameter, actions.ActionParameter); is(arguments, actions.ActionArguments)
		--: is(previous_location, Optional(places.NewItemLocation)); is(save_failure_reason, Optional(String)); is(on_chosen, Function({ Optional(json.Json) }, {}))
		--: returns(Function({}, {}))
		local item_address = save_requesting_window.saved_item_address()
		local folder_address = previous_location and (previous_location.new_item_typed_in_folder_address or previous_location.new_item_folder_address) or dependencies.find_default_folder_address(item_address)
		if not folder_address then
			save_requesting_window.show_save_message("Not saved: this file isn't in a folder that a new file could go into.")
			on_chosen(nil)
			return function() end
		end
		local get_initial_text = parameter.get_initial_text
		local _, item_name = thing.split_entry_address(item_address)
		local initial_text = previous_location and (previous_location.new_item_typed_path or previous_location.new_item_file_name) or get_initial_text and get_initial_text(arguments) or item_name or ""
		local complete_typed_text = parameter.complete_typed_text
		local function complete_file_name(file_name)
			--: is(file_name, String)
			--: returns(String)
			return complete_typed_text and complete_typed_text(file_name, arguments) or file_name
		end

		local function resolve_typed_path(typed_path, shown_folder_address, on_resolved)
			--: is(typed_path, String); is(shown_folder_address, String); is(on_resolved, lookup.SaveDestinationCallback)
			--: returns()
			local parsed_path, why = dependencies.parse_typed_path(typed_path)
			if not parsed_path then return on_resolved(nil, why) end
			dependencies.look_up_destination(parsed_path, shown_folder_address, complete_file_name, on_resolved)
		end

		local prompt = nil --: is(prompt, Optional(prompts.StatusLinePrompt))
		local opened_prompt = dependencies.new_item_prompt_host.open_text_prompt({
			prompt_label = parameter.label or "Save as", prompt_initial_text = initial_text,
			-- What comes after the last dot says what it is, and is rarely what somebody wants to change.
			prompt_initial_selection_byte_count = texts.utf8_byte_count(initial_text:match("^(.+)%.[^./]+$") or initial_text),
			prompt_initial_error_line = save_failure_reason and "Not saved: " .. save_failure_reason or nil,
			prompt_opening_view = save_requesting_window.prompt_view, prompt_opening_context = folder_address,
			describe_prompt_text = function(typed_path, shown_folder_address, on_described)
				resolve_typed_path(typed_path, shown_folder_address, function(destination, why)
					if not destination then on_described(why)
					elseif destination.replaceable_file then on_described(destination.displayed_destination_path .. " already exists. Press Enter to be asked about replacing it.")
					else on_described("Saves to " .. destination.displayed_destination_path) end
				end)
			end,
			on_prompt_text_accepted = function(typed_path, shown_folder_address)
				resolve_typed_path(typed_path, shown_folder_address, function(destination, why)
					local asked_prompt = prompt
					if not asked_prompt or not asked_prompt.is_prompt_open() then return end
					if not destination then return asked_prompt.show_prompt_error(why) end
					local replaced_file = destination.replaceable_file
					dependencies.decide_about_existing_file({ resolved_destination = destination, saved_file_address = item_address, on_refused = asked_prompt.show_prompt_error,
						on_dialog_closed = function() if asked_prompt.is_prompt_open() then asked_prompt.request_prompt_focus() end end,
						on_approved = function()
							if not asked_prompt.is_prompt_open() then return end
							asked_prompt.close_prompt()
							on_chosen(places.json_from_location({ new_item_folder_address = destination.destination_folder_address, new_item_file_name = destination.destination_file_name, new_item_typed_path = typed_path,
								new_item_typed_in_folder_address = shown_folder_address, replaced_file_address = replaced_file and replaced_file.address or nil }))
						end })
				end)
			end,
			on_prompt_canceled = function()
				save_requesting_window.bring_window_to_front()
				on_chosen(nil)
			end,
		})
		prompt = opened_prompt
		local show_folder_with_prompt = dependencies.show_folder_with_prompt
		if show_folder_with_prompt then show_folder_with_prompt(folder_address) end
		return opened_prompt.close_prompt
	end

	-- The written file has a free name beside the file that it replaces: moves that one to the trash and gives the new one its name.
	local function replace_file_with_written_file(save_requesting_window, location, written_address, on_replaced, on_not_replaced)
		--: is(save_requesting_window, SaveRequestingWindow); is(location, places.NewItemLocation); is(written_address, String)
		--: is(on_replaced, Function({ String }, {})); is(on_not_replaced, Function({ String }, {}))
		--: returns()
		local file_name = location.new_item_file_name
		local operations = dependencies.replaced_file_operations
		if not operations then return on_not_replaced("“" .. file_name .. "” can't be replaced here") end
		local replaced_file_operations = operations --: is(replaced_file_operations, ReplacedFileOperations)
		local final_address = dependencies.written_item_access.find_child_item_address(location.new_item_folder_address, file_name)
		dependencies.written_item_access.find_resource_at_address(written_address, function(written_file, written_lookup_error)
			if not written_file then return on_not_replaced("the new file can't be found: " .. written_lookup_error) end
			local function remove_written_file_and_report(why)
				--: is(why, String)
				--: returns()
				replaced_file_operations.remove_new_file(written_file, function(removal_error)
					on_not_replaced(removal_error == "" and why or why .. ". What was to be saved is also in “" .. written_file.name .. "”")
				end)
			end
			local function rename_written_file(trashing_change)
				--: is(trashing_change, Optional(way.Change))
				--: returns()
				replaced_file_operations.rename_item(written_file, file_name, function(rename_error)
					if rename_error == "" then
						if trashing_change then save_requesting_window.record_done_change(trashing_change) end
						return on_replaced(final_address)
					end
					local why = "“" .. written_file.name .. "” can't be renamed to “" .. file_name .. "”: " .. rename_error
					if not trashing_change then return remove_written_file_and_report(why) end
					trashing_change.back(function(restore_error)
						if not restore_error then return remove_written_file_and_report(why) end
						-- The new file stays, so that both are there.
						save_requesting_window.record_done_change(trashing_change)
						on_not_replaced(why .. ". “" .. file_name .. "” is in the trash (" .. restore_error .. "), and the new content is in “" .. written_file.name .. "”")
					end)
				end)
			end
			dependencies.written_item_access.find_resource_at_address(final_address, function(replaced_file)
				-- It's gone by now.
				if not replaced_file then return rename_written_file(nil) end
				replaced_file_operations.move_item_to_trash(replaced_file, function(trashing_change, trashing_error)
					if trashing_error ~= "" then return remove_written_file_and_report("“" .. file_name .. "” can't be replaced: " .. trashing_error) end
					rename_written_file(trashing_change)
				end)
			end)
		end)
	end

	local function save_new_item(request)
		--: is(request, NewItemSaveRequest)
		--: returns()
		local save_requesting_window, new_item_content_request = request.save_requesting_window, request.new_item_content_request
		local function attempt_save(location)
			--: is(location, places.NewItemLocation)
			--: returns()
			dependencies.adjust_unfinished_save_count(1)
			local function ask_again_after_failure(why)
				--: is(why, String)
				--: returns()
				dependencies.adjust_unfinished_save_count(-1)
				if save_requesting_window.is_window_closed() then
					dependencies.report_save_failure_of_closed_window("Not saved: " .. why)
					return request.on_save_abandoned()
				end
				save_requesting_window.show_save_message("")
				ask_for_new_item_location(save_requesting_window, new_item_content_request.location_parameter, new_item_content_request.action_arguments, location, why, function(argument)
					local new_location, invalid_location_reason = places.location_from_json(argument)
					if new_location then return attempt_save(new_location) end
					if argument then save_requesting_window.show_save_message("Not saved: " .. (invalid_location_reason or "")) end
					request.on_save_abandoned()
				end)
			end
			local function finish_written_file(saved_address, creation_change)
				--: is(saved_address, String); is(creation_change, Optional(way.Change))
				--: returns()
				request.on_file_written(saved_address, creation_change)
				dependencies.adjust_unfinished_save_count(-1)
			end
			new_item_content_request.create_new_item_content(location.new_item_file_name, function(content, content_error)
				if not content then return ask_again_after_failure(content_error) end
				dependencies.create_new_item_file(location.new_item_file_name, content, location.new_item_folder_address, function(creation_change, creation_error, written_address)
					if not creation_change or not written_address then return ask_again_after_failure(creation_error) end
					local _, written_name = thing.split_entry_address(written_address)
					if not location.replaced_file_address or written_name == location.new_item_file_name then return finish_written_file(written_address, creation_change) end
					replace_file_with_written_file(save_requesting_window, location, written_address, function(saved_address) finish_written_file(saved_address, nil) end, ask_again_after_failure)
				end)
			end)
		end
		attempt_save(new_item_content_request.chosen_location)
	end

	return { choose_new_item_location = function(save_requesting_window, parameter, arguments, on_chosen) return ask_for_new_item_location(save_requesting_window, parameter, arguments, nil, nil, on_chosen) end, save_new_item = save_new_item }
end

return M
