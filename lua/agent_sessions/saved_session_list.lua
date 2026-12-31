-- Lists of saved sessions, which are files.
--
--   listing.newest_first(folder, pattern, deepest, told): all files whose name fits the Lua pattern, in this folder and in those in it, down to `deepest` levels, the last changed first. An inner folder that can't be listed is a loss
--   listing.find_one(folder, name, deepest, told): the file with this name in one of these folders, or nil. It looks into each folder, but not at what else is in it
--   listing.parts(all, count, make, told): these as results.Part: make(one, told) for each, `count` at once. It tells no item for one that doesn't belong in this list. One that fails is a loss.
--     lost: what was lost before, which the first part tells
local folders = require("folders.folder")
local lines = require("agent_sessions.jsonl_files")
local results = require("results")

local M = {}

--: Found = { source = lines.Source, changed_at_unix_seconds = Number }
--: function Made(T) return { item = Optional(T) } end

function M.newest_first(folder, pattern, deepest, told)
	--: is(folder, folders.Folder)
	--: is(pattern, String)
	--: is(deepest, Number)
	--: is(told, results.ResultCallback(results.WithDataLosses(List(Found))))
	--: returns(results.Operation)
	local steps, all, left, losses = results.create_operation_sequence(), {}, { { folder = folder, depth = 0, name = "" } }, {}
	--: is(all, List(Found)); is(left, List({ folder = folders.Folder, depth = Number, name = String })); is(losses, List(results.DataLoss))
	local next_one
	function next_one()
		--: returns()
		local at = table.remove(left)
		if not at then
			table.sort(all, function(a, b)
				--: is(a, Found)
				--: is(b, Found)
				if a.changed_at_unix_seconds ~= b.changed_at_unix_seconds then return a.changed_at_unix_seconds > b.changed_at_unix_seconds end
				return a.source.name > b.source.name
			end)
			return told(results.success_with_data_losses(all, losses))
		end
		steps.set_current_operation(results.list_all_with_data_losses(at.folder.list, function(result)
			--: is(result, results.Result(results.WithDataLosses(List(folders.Entry))))
			if result.discriminator == "stopped" or result.discriminator ~= "done" and at.depth == 0 then return told(result) end
			if result.discriminator ~= "done" then
				losses[#losses + 1] = { lost_item_description = at.name, reason = results.error_message_from_result(result) }
				return next_one()
			end
			for _, loss in ipairs(result.value.data_losses) do losses[#losses + 1] = loss end
			for _, one in ipairs(result.value.value) do
				local inner, file = one.discriminator == "folder" and one, one.discriminator == "file" and one
				if inner and at.depth < deepest then left[#left + 1] = { folder = inner, depth = at.depth + 1, name = inner.name } end
				if file and file.name:find(pattern) then all[#all + 1] = { source = { folder = at.folder, name = file.name }, changed_at_unix_seconds = file.file.changed_at_unix_seconds or 0 } end
			end
			next_one()
		end))
	end
	next_one()
	return steps.operation
end

function M.find_one(folder, name, deepest, told)
	--: is(folder, folders.Folder)
	--: is(name, String)
	--: is(deepest, Number)
	--: is(told, results.ResultCallback(Optional(Found)))
	--: returns(results.Operation)
	local steps, left = results.create_operation_sequence(), { { folder = folder, depth = 0 } }
	--: is(left, List({ folder = folders.Folder, depth = Number }))
	local function next_one()
		--: returns()
		local at = table.remove(left)
		if not at then return told(results.success(nil)) end
		steps.set_current_operation(at.folder.find_entry_by_name(name, function(found)
			if found.discriminator ~= "done" then return told(found) end
			local one = found.value
			if one and one.discriminator == "file" then
				local own = { source = { folder = at.folder, name = name }, changed_at_unix_seconds = one.file.changed_at_unix_seconds or 0 } --: is(own, Found)
				return told(results.success(own))
			end
			if at.depth == deepest then return next_one() end
			steps.set_current_operation(results.list_all_ignoring_data_losses(at.folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.discriminator ~= "done" then return told(listed) end
				for _, inner in ipairs(listed.value) do if inner.discriminator == "folder" then left[#left + 1] = { folder = inner, depth = at.depth + 1 } else continue end end
				next_one()
			end))
		end))
	end
	next_one()
	return steps.operation
end

function M.load_pages(all, count, lost, make, told)
	--: is(all, List(Found))
	--: is(lost, List(results.DataLoss))
	--: is(count, Number)
	--: is(make, Function({ Found, results.ResultCallback(Made(N)) }, { results.Operation }))
	--: is(told, results.ResultCallback(results.ListPage(N)))
	--: returns(results.Operation)
	local function from(first, tell)
		--: is(first, Number)
		--: is(tell, results.ResultCallback(results.ListPage(N)))
		--: returns(results.Operation)
		local steps, made, losses = results.create_operation_sequence(), {}, {}
		--: is(made, List(N)); is(losses, List(results.DataLoss))
		if first == 1 then for _, loss in ipairs(lost) do losses[#losses + 1] = loss end end
		local function go(i)
			--: is(i, Number)
			--: returns()
			local one = all[i]
			if one == nil or i >= first + count then
				local more = nil --: is(more, Optional(Function({ results.ResultCallback(results.ListPage(N)) }, { results.Operation })))
				if one ~= nil then more = function(hear) return from(i, hear) end end
				return tell(results.success_with_list_page(made, more, losses))
			end
			steps.set_current_operation(make(one, function(result)
				if result.discriminator == "done" then
					made[#made + 1] = result.value.item
					go(i + 1)
				elseif result.discriminator == "failed" then
					losses[#losses + 1] = { lost_item_description = one.source.name, reason = result.error_message }
					go(i + 1)
				else tell(result) end
			end))
		end
		go(first)
		return steps.operation
	end
	return from(1, told)
end

return M
