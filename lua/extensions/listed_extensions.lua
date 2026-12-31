-- The extensions of all programs that were found, as one list (search.item_list): a row for each extension in each program, so one that two programs have is two rows.
--
--   listed_extensions(tools, programs) -> ExtensionsOfAll. programs: extensions.extensible's, in the order in which they're shown
--     rows_of_all: the Listing. Each `list` asks all programs again. It tells who follows it what look_at finds to be different; what other programs change in between is only seen by the next `list`
--     list_known_rows(told): as `list`, from what was found last if anything was, for who asks often
--     look_at(program, told): asks this program again
--     known_in(program) -> what was found there last, or nil
--     extension_at(key) -> the program and its extension that this row was last, or nil
--   Rows have no functions: what changes an extension can be undone, which the functions of rows can't (pdog.changing_extensions). Properties, of which a row has those that are known:
--     app: the program. program: its program_id. version. identifier: the extension's id. note: what it says it is. folder: where its files are
--     fixed: why it can't be changed or removed here, as extensions.extensible has it
local extensible = require("extensions.extensible")
local property = require("search.property")
local results = require("results")
local rows = require("search.item_list")

--: local Extensible = extensible.ExtensibleProgram
--: local Installed = extensible.InstalledExtension
--: local There = extensible.InstalledThere
--: ProgramExtension = { in_program = Extensible, there_extension = Installed }
--: ExtensionsOfAll = {
--:   rows_of_all = rows.Listing,
--:   list_known_rows = Function({ results.ResultCallback(results.ListPage(rows.Row)) }, { results.Operation }),
--:   look_at = Function({ Extensible, results.ResultCallback(results.WithDataLosses(There)) }, { results.Operation }),
--:   known_in = Function({ Extensible }, { Optional(There) }),
--:   extension_at = Function({ String }, { Optional(ProgramExtension) }),
--: }

-- A key is part of an address, so it has letters, digits, "." and "-" as they are, and every other byte as "_" and two digits.
local function key_of(program, id)
	--: is(program, Extensible); is(id, String)
	--: returns(String)
	return ((program.program_id .. "/" .. id):gsub("[^%w.-]", function(one) return ("_%02x"):format(one:byte() or 0) end))
end

local function row_of(program, one)
	--: is(program, Extensible); is(one, Installed)
	--: returns(rows.Row)
	local properties = {} --: is(properties, List(property.Property))
	local function add(name, value)
		--: is(name, String); is(value, Optional(String))
		--: returns()
		if value then properties[#properties + 1] = { discriminator = "text", name = name, text = value } end
	end
	add("app", program.app_name)
	add("program", program.program_id)
	add("version", one.extension_version)
	add("identifier", one.extension_id)
	add("note", one.extension_about)
	add("folder", one.extension_folder)
	add("fixed", one.extension_fixed)
	local row = { key = key_of(program, one.extension_id), name = one.extension_name, properties = properties } --: is(row, rows.Row)
	return row
end

local function is_same(one, other)
	--: is(one, Installed); is(other, Installed)
	--: returns(Boolean)
	return one.extension_name == other.extension_name and one.extension_version == other.extension_version and one.extension_about == other.extension_about and one.extension_folder == other.extension_folder and one.extension_fixed == other.extension_fixed
end

return function(tools, programs)
	--: is(tools, results.EventLoop); is(programs, List(Extensible))
	local states = {} --: is(states, Map(String, There))
	local followers = {} --: is(followers, List(results.EventListener(rows.ListChanges)))

	local function look(program, told)
		--: is(program, Extensible); is(told, results.ResultCallback(results.WithDataLosses(There)))
		--: returns(results.Operation)
		return program.list_extensions(function(listed)
			if listed.discriminator ~= "done" then return told(listed) end
			local before, now = states[program.program_id], listed.value.value
			states[program.program_id] = now
			if before and #followers > 0 then
				local changed, gone, was = {}, {}, {} --: is(changed, List(rows.Row)); is(gone, List(String)); is(was, Map(String, Installed))
				for _, one in ipairs(before.extensions) do was[one.extension_id] = one end
				for _, one in ipairs(now.extensions) do
					local old = was[one.extension_id]
					if not old or not is_same(old, one) then changed[#changed + 1] = row_of(program, one) end
					was[one.extension_id] = nil
				end
				for id in pairs(was) do gone[#gone + 1] = key_of(program, id) end
				if #changed + #gone > 0 then for _, one in ipairs({ unpack(followers) }) do one.on_event({ changed_rows = changed, deleted_keys = gone }) end end
			end
			told(listed)
		end)
	end

	-- All programs at once, as each takes a second or more. asks_again: also those that answered before.
	local function list(told, asks_again)
		--: is(told, results.ResultCallback(results.ListPage(rows.Row))); is(asks_again, Boolean)
		--: returns(results.Operation)
		local running, left, is_stopped = {}, #programs, false --: is(running, List(results.Operation))
		local losses = {} --: is(losses, List(results.DataLoss))
		local function finish()
			--: returns()
			local all = {} --: is(all, List(rows.Row))
			for _, program in ipairs(programs) do
				local state = states[program.program_id]
				for _, one in ipairs(state and state.extensions or {}) do all[#all + 1] = row_of(program, one) end
			end
			told(results.success_with_list_page(all, nil, losses))
		end
		if left == 0 then return results.deliver_later(tools, told, results.success_with_list_page({}, nil, losses)) end
		local function over()
			--: returns()
			left = left - 1
			if left == 0 and not is_stopped then finish() end
		end
		for _, program in ipairs(programs) do
			if states[program.program_id] and not asks_again then
				tools.schedule(function() over() end, tools.now_ms())
				continue
			end
			running[#running + 1] = look(program, function(listed)
				if listed.discriminator == "done" then for _, one in ipairs(listed.value.data_losses) do losses[#losses + 1] = one end
				else
					states[program.program_id] = nil
					losses[#losses + 1] = { lost_item_description = "the extensions of " .. program.app_name, reason = results.error_message_from_result(listed) }
				end
				over()
			end)
		end
		return { cancel = function()
			if is_stopped or left == 0 then return end
			is_stopped = true
			for _, one in ipairs(running) do one.cancel() end
			told({ discriminator = "stopped" })
		end }
	end

	local function find(key)
		--: is(key, String)
		--: returns(Optional(ProgramExtension))
		for _, program in ipairs(programs) do
			local state = states[program.program_id]
			for _, one in ipairs(state and state.extensions or {}) do if key_of(program, one.extension_id) == key then return { in_program = program, there_extension = one } end end
		end
		return nil
	end

	local listing = { list = function(told) return list(told, true) end, find_row_by_key = function(key, told)
		local steps = results.create_operation_sequence()
		steps.set_current_operation(list(function(listed)
			if listed.discriminator ~= "done" then return told(listed) end
			local found = find(key)
			told(results.success(found and row_of(found.in_program, found.there_extension) or nil))
		end, false))
		return steps.operation
	end, subscribe_to_changes = function(follower)
		followers[#followers + 1] = follower
		tools.schedule(function() follower.on_started({ can_have_missed_events = false }) end, tools.now_ms())
		return { cancel = function() for i, one in ipairs(followers) do if one == follower then table.remove(followers, i) break end end end }
	end } --: is(listing, rows.Listing)
	local own = { rows_of_all = listing, list_known_rows = function(told) return list(told, false) end, look_at = look, known_in = function(program) return states[program.program_id] end, extension_at = find } --: is(own, ExtensionsOfAll)
	return own
end
