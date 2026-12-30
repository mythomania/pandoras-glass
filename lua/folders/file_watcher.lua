-- Hears which files in a folder and those below it others have changed, added or removed.
--
--   followed_files(tools, folder_at, path, kind, most_followed) -> follow(hear) -> stop
--     folder_at(path): the folder there. kind(path): files.file_system's. most_followed: of more folders than that, the rest isn't followed
--     hear(changes): some time after the changes, together, by the names in the folder. hear(nil): some were missed, and nobody knows which
-- Hidden folders and those that a .gitignore leaves out aren't followed.
local commands = require("commands.process_runner")
local finding = require("folders.folder_search")
local found_changes = require("search.change_detection")
local left_out = require("folders.ignore_rules")
local results = require("results")

-- What changes within this time is told together.
local TOGETHER_MS = 200

--: FollowFiles = Function({ Function({ Optional(List(commands.Change)) }, {}) }, { Function({}, {}) })

return function(tools, folder_at, path, kind_of, most_followed)
	--: is(tools, finding.Tools); is(folder_at, left_out.GetFolder); is(path, String); is(kind_of, Function({ String }, { Optional(String) })); is(most_followed, Number)
	local function start(hear)
		--: is(hear, Function({ Optional(List(commands.Change)) }, {}))
		local is_over = false
		local noted = left_out.noted({ tools = tools, folder_at = folder_at, path = path, private = {} })
		local source = finding.source({ tools = tools, folder = noted.folder, read_text = nil, read_properties = nil, about = noted.about, most_followed = most_followed })
		local known, waiting, is_due = {}, {}, false --: is(known, Set(String)); is(waiting, Set(String))
		local function tell()
			is_due = false
			local names, out = waiting, {} --: is(out, List(commands.Change))
			waiting = {}
			if is_over then return end
			for name in pairs(names) do
				local kind = kind_of(path .. "/" .. name)
				if kind == "file" then
					out[#out + 1] = { path = name, change_type = known[name] and "changed" or "new" }
					known[name] = true
				elseif not kind then
					-- A folder takes what is in it along.
					local below = name .. "/"
					for one in pairs(known) do
						if one == name or one:sub(1, #below) == below then
							out[#out + 1] = { path = one, change_type = "gone" }
							known[one] = nil
						end
					end
				end
			end
			if #out > 0 then hear(out) end
		end
		local follow = source.follow
		local following = follow and follow(function(keys, was_gap)
			if is_over then return end
			-- Without a gap, that only asks for another look at folders that aren't followed.
			if not keys then
				if was_gap then hear(nil) end
				return
			end
			for _, key in ipairs(keys) do waiting[key] = true end
			if is_due then return end
			is_due = true
			tools.schedule(tell, tools.now_ms() + TOGETHER_MS)
		end, function() end)
		-- Looking at all folders is what begins to follow them.
		local steps = results.create_operation_sequence()
		local function take(listed)
			--: is(listed, results.Result(found_changes.ChangeSet(finding.FolderSearchResult)))
			if is_over or listed.discriminator ~= "done" then return end
			for _, one in ipairs(listed.value.changed_items) do
				local thing = one.item
				if thing and thing.entry.discriminator == "file" then known[one.key] = true end
			end
			local more = listed.value.list_more
			if more then steps.set_current_operation(more(take)) end
		end
		--: is(take, results.ResultCallback(found_changes.ChangeSet(finding.FolderSearchResult)))
		if following then steps.set_current_operation(source.list_changes(found_changes.create_empty_previous_state(tools), take)) end
		return function()
			is_over = true
			steps.operation.cancel()
			if following then following.cancel() end
		end
	end
	--: is(start, FollowFiles)
	return start
end
