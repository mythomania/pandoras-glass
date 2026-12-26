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

--: local Running = results.Running
--: Fail = Function({ results.Trouble }, {})
--: extends(results.Told(T), Fail)

local function check(tools, steps, entry, fail, next_)
	--: is(tools, results.Tools)
	--: is(steps, results.Steps)
	--: is(entry, games.Entry)
	--: is(fail, Fail)
	--: is(next_, Function({ folders.Folder }, {}))
	local saves, game = entry.saves, entry.game
	local list_plays = game and game.list_plays
	local function go_on()
		if saves then return next_(saves) end
		tools.wake(function() fail(results.failed("the location of its saves is unknown")) end, tools.now_ms())
	end
	if not list_plays then return go_on() end
	steps.now(list_plays(function(plays)
		if plays.is ~= "done" then return fail(plays) end
		if #plays.value > 0 then return fail({ is = "not now", why = "the game is running" }) end
		go_on()
	end))
end
--: is_function(check, { results.Tools, results.Steps, games.Entry, Fail, Function({ folders.Folder }, {}) }, {})

-- Copies each of what is in one into the other.
local function copy_all(steps, from, to, fail, next_)
	--: is(steps, results.Steps)
	--: is(from, folders.Folder)
	--: is(to, folders.Folder)
	--: is(fail, Fail)
	--: is(next_, Function({}, {}))
	steps.now(results.list_all(from.list, function(listed)
		--: is(listed, results.Result(List(folders.Entry)))
		if listed.is ~= "done" then return fail(listed) end
		local at = 0
		local function next_one()
			at = at + 1
			local one = listed.value[at]
			if not one then return next_() end
			if one.is == "file" then steps.now(folders.add_copy(one.file, { folder = to, name = one.name }, function(result) if result.is == "done" then next_one() else fail(result) end end))
			elseif one.is == "folder" then
				steps.now(folders.copy_folder(one, { folder = to, name = one.name }, nil, function(result)
					if result.is ~= "done" then return fail(result) end
					if #result.value.losses > 0 then return fail(results.failed("something in " .. one.name .. " can't be copied")) end
					next_one()
				end))
			else fail(results.failed(one.name .. " is neither a file nor a folder")) end
		end
		--: is_function(next_one, {}, {})
		next_one()
	end))
end
--: is_function(copy_all, { results.Steps, folders.Folder, folders.Folder, Fail, Function({}, {}) }, {})

local function back_up(tools, steps, entry, backups, name, fail, next_)
	--: is(tools, results.Tools)
	--: is(steps, results.Steps)
	--: is(entry, games.Entry)
	--: is(backups, folders.Folder)
	--: is(name, String)
	--: is(fail, Fail)
	--: is(next_, Function({ folders.Folder, folders.Subfolder }, {}))
	check(tools, steps, entry, fail, function(saves)
		local add_folder = backups.add_folder
		if not add_folder then return fail(results.failed("nothing can be added to the backups")) end
		steps.now(add_folder(name, function(added)
			if added.is ~= "done" then return fail(added) end
			copy_all(steps, saves, added.value, fail, function() next_(saves, added.value) end)
		end))
	end)
end
--: is_function(back_up, { results.Tools, results.Steps, games.Entry, folders.Folder, String, Fail, Function({ folders.Folder, folders.Subfolder }, {}) }, {})

function M.back_up(tools, entry, backups, name, told)
	--: is(tools, results.Tools)
	--: is(entry, games.Entry)
	--: is(backups, folders.Folder)
	--: is(name, String)
	--: is(told, results.Told(folders.Subfolder))
	local steps = results.steps()
	back_up(tools, steps, entry, backups, name, told, function(_, copy) told(results.done(copy)) end)
	return steps.running
end
--: is_function(M.back_up, { results.Tools, games.Entry, folders.Folder, String, results.Told(folders.Subfolder) }, { Running })

function M.restore(tools, entry, backup, backups, name, told)
	--: is(tools, results.Tools)
	--: is(entry, games.Entry)
	--: is(backup, folders.Folder)
	--: is(backups, folders.Folder)
	--: is(name, String)
	--: is(told, results.Told(folders.Subfolder))
	local steps = results.steps()
	back_up(tools, steps, entry, backups, name, told, function(saves, copy)
		local function broke_off(trouble)
			--: is(trouble, results.Trouble)
			told(results.failed("the saves are only partly there; what was there is in the backup " .. name .. ": " .. results.why(trouble)))
		end
		--: is(broke_off, Fail)
		steps.now(results.list_all(saves.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return told(listed) end
			local at = 0
			local function next_one(result)
				--: is(result, results.Result(results.Nothing))
				if result.is ~= "done" then return broke_off(result) end
				at = at + 1
				local one = listed.value[at]
				if not one then return copy_all(steps, backup, saves, broke_off, function() told(results.done(copy)) end) end
				if one.is == "folder" then return steps.now(folders.remove_with_contents(one, next_one)) end
				local remove = one.remove
				if remove then steps.now(remove(next_one)) else next_one(results.failed(one.name .. " can't be removed")) end
			end
			--: is(next_one, results.Told(results.Nothing))
			next_one(results.nothing)
		end))
	end)
	return steps.running
end
--: is_function(M.restore, { results.Tools, games.Entry, folders.Folder, folders.Folder, String, results.Told(folders.Subfolder) }, { Running })

return M
