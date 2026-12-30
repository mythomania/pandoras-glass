-- Copies of a game's saves, and going back to one.
--
--   saves.back_up(tools, entry, backups, name, told): copies them into a new folder with this name in `backups`; tells it
--   saves.restore(tools, entry, backup, backups, name, told): backs up what is there now, under this name, and puts what is in `backup` in its place. If it stops in
--     between, all is still in the two backups, and it says so
-- Both fail while the game runs, as far as that can be known, since it could be writing them.
local folders = require("folders.folder")
local games = require("games.game")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: Fail = Function({ results.ErrorResult }, {})
--: extends(results.ResultCallback(T), Fail)

local function check(tools, steps, entry, fail, next_)
	--: is(tools, results.EventLoop)
	--: is(steps, results.OperationSequence)
	--: is(entry, games.Entry)
	--: is(fail, Fail)
	--: is(next_, Function({ folders.Folder }, {}))
	--: returns()
	local saves, game = entry.saves, entry.game
	local list_plays = game and game.list_plays
	local function go_on()
		if saves then return next_(saves) end
		tools.schedule(function() fail(results.failed("the location of its saves is unknown")) end, tools.now_ms())
	end
	if not list_plays then return go_on() end
	steps.set_current_operation(list_plays(function(plays)
		if plays.discriminator ~= "done" then return fail(plays) end
		if #plays.value > 0 then return fail({ discriminator = "not now", error_message = "the game is running" }) end
		go_on()
	end))
end

-- Copies each of what is in one into the other.
local function copy_all(steps, from, to, fail, next_)
	--: is(steps, results.OperationSequence)
	--: is(from, folders.Folder)
	--: is(to, folders.Folder)
	--: is(fail, Fail)
	--: is(next_, Function({}, {}))
	--: returns()
	steps.set_current_operation(results.list_all(from.list, function(listed)
		--: is(listed, results.Result(List(folders.Entry)))
		if listed.discriminator ~= "done" then return fail(listed) end
		local at = 0
		local function next_one()
			--: returns()
			at = at + 1
			local one = listed.value[at]
			if not one then return next_() end
			if one.discriminator == "file" then steps.set_current_operation(folders.add_copy(one.file, { folder = to, name = one.name }, function(result) if result.discriminator == "done" then next_one() else fail(result) end end))
			elseif one.discriminator == "folder" then
				steps.set_current_operation(folders.copy_folder(one, { folder = to, name = one.name }, nil, function(result)
					if result.discriminator ~= "done" then return fail(result) end
					if #result.value.losses > 0 then return fail(results.failed("something in " .. one.name .. " can't be copied")) end
					next_one()
				end))
			else fail(results.failed(one.name .. " is neither a file nor a folder")) end
		end
		next_one()
	end))
end

local function back_up(tools, steps, entry, backups, name, fail, next_)
	--: is(tools, results.EventLoop)
	--: is(steps, results.OperationSequence)
	--: is(entry, games.Entry)
	--: is(backups, folders.Folder)
	--: is(name, String)
	--: is(fail, Fail)
	--: is(next_, Function({ folders.Folder, folders.Subfolder }, {}))
	--: returns()
	check(tools, steps, entry, fail, function(saves)
		local add_folder = backups.add_folder
		if not add_folder then return fail(results.failed("nothing can be added to the backups")) end
		steps.set_current_operation(add_folder(name, function(added)
			if added.discriminator ~= "done" then return fail(added) end
			copy_all(steps, saves, added.value, fail, function() next_(saves, added.value) end)
		end))
	end)
end

function M.back_up(tools, entry, backups, name, told)
	--: is(tools, results.EventLoop)
	--: is(entry, games.Entry)
	--: is(backups, folders.Folder)
	--: is(name, String)
	--: is(told, results.ResultCallback(folders.Subfolder))
	--: returns(Running)
	local steps = results.create_operation_sequence()
	back_up(tools, steps, entry, backups, name, told, function(_, copy) told(results.success(copy)) end)
	return steps.operation
end

function M.restore(tools, entry, backup, backups, name, told)
	--: is(tools, results.EventLoop)
	--: is(entry, games.Entry)
	--: is(backup, folders.Folder)
	--: is(backups, folders.Folder)
	--: is(name, String)
	--: is(told, results.ResultCallback(folders.Subfolder))
	--: returns(Running)
	local steps = results.create_operation_sequence()
	back_up(tools, steps, entry, backups, name, told, function(saves, copy)
		local function broke_off(trouble)
			--: is(trouble, results.ErrorResult)
			told(results.failed("the saves are only partly there; what was there is in the backup " .. name .. ": " .. results.error_message_from_result(trouble)))
		end
		--: is(broke_off, Fail)
		steps.set_current_operation(results.list_all(saves.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.discriminator ~= "done" then return told(listed) end
			local at = 0
			local function next_one(result)
				--: is(result, results.Result(results.NoValue))
				if result.discriminator ~= "done" then return broke_off(result) end
				at = at + 1
				local one = listed.value[at]
				if not one then return copy_all(steps, backup, saves, broke_off, function() told(results.success(copy)) end) end
				if one.discriminator == "folder" then return steps.set_current_operation(folders.remove_with_contents(one, next_one)) end
				local remove = one.remove
				if remove then steps.set_current_operation(remove(next_one)) else next_one(results.failed(one.name .. " can't be removed")) end
			end
			--: is(next_one, results.ResultCallback(results.NoValue))
			next_one(results.success_without_value)
		end))
	end)
	return steps.operation
end

return M
