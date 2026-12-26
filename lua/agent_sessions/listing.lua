-- Lists of saved sessions, which are files.
--
--   listing.newest_first(folder, pattern, deepest, told): all files whose name fits the Lua pattern, in this folder and in those in it, down to `deepest` levels, the last changed first. An inner folder that can't be listed is a loss
--   listing.find_one(folder, name, deepest, told): the file with this name in one of these folders, or nil. It looks into each folder, but not at what else is in it
--   listing.parts(all, count, make, told): these as results.Part: make(one, told) for each, `count` at once. It tells no item for one that doesn't belong in this list. One that fails is a loss.
--     lost: what was lost before, which the first part tells
local folders = require("folders.folder")
local lines = require("agent_sessions.lines")
local results = require("results")

local M = {}

--: Found = { source = lines.Source, changed_at_unix_seconds = Number }
--: function Made(T) return { item = Optional(T) } end

function M.newest_first(folder, pattern, deepest, told)
	--: is(folder, folders.Folder)
	--: is(pattern, String)
	--: is(deepest, Number)
	--: is(told, results.Told(results.WithLosses(List(Found))))
	local steps, all, left, losses = results.steps(), {}, { { folder = folder, depth = 0, name = "" } }, {}
	--: is(all, List(Found)); is(left, List({ folder = folders.Folder, depth = Number, name = String })); is(losses, List(results.Loss))
	local next_one
	function next_one()
		local at = table.remove(left)
		if not at then
			table.sort(all, function(a, b)
				--: is(a, Found)
				--: is(b, Found)
				if a.changed_at_unix_seconds ~= b.changed_at_unix_seconds then return a.changed_at_unix_seconds > b.changed_at_unix_seconds end
				return a.source.name > b.source.name
			end)
			return told(results.with_losses(all, losses))
		end
		steps.now(results.list_all_with_losses(at.folder.list, function(result)
			--: is(result, results.Result(results.WithLosses(List(folders.Entry))))
			if result.is == "stopped" or result.is ~= "done" and at.depth == 0 then return told(result) end
			if result.is ~= "done" then
				losses[#losses + 1] = { what = at.name, why = results.why(result) }
				return next_one()
			end
			for _, loss in ipairs(result.value.losses) do losses[#losses + 1] = loss end
			for _, one in ipairs(result.value.value) do
				local inner, file = one.is == "folder" and one, one.is == "file" and one
				if inner and at.depth < deepest then left[#left + 1] = { folder = inner, depth = at.depth + 1, name = inner.name } end
				if file and file.name:find(pattern) then all[#all + 1] = { source = { folder = at.folder, name = file.name }, changed_at_unix_seconds = file.file.changed_at_unix_seconds or 0 } end
			end
			next_one()
		end))
	end
	--: is_function(next_one, {}, {})
	next_one()
	return steps.running
end
--: is_function(M.newest_first, { folders.Folder, String, Number, results.Told(results.WithLosses(List(Found))) }, { results.Running })

function M.find_one(folder, name, deepest, told)
	--: is(folder, folders.Folder)
	--: is(name, String)
	--: is(deepest, Number)
	--: is(told, results.Told(Optional(Found)))
	local steps, left = results.steps(), { { folder = folder, depth = 0 } }
	--: is(left, List({ folder = folders.Folder, depth = Number }))
	local function next_one()
		local at = table.remove(left)
		if not at then return told(results.done(nil)) end
		steps.now(at.folder.find_one(name, function(found)
			if found.is ~= "done" then return told(found) end
			local one = found.value
			if one and one.is == "file" then
				local own = { source = { folder = at.folder, name = name }, changed_at_unix_seconds = one.file.changed_at_unix_seconds or 0 } --: is(own, Found)
				return told(results.done(own))
			end
			if at.depth == deepest then return next_one() end
			steps.now(results.list_all(at.folder.list, function(listed)
				--: is(listed, results.Result(List(folders.Entry)))
				if listed.is ~= "done" then return told(listed) end
				for _, inner in ipairs(listed.value) do if inner.is == "folder" then left[#left + 1] = { folder = inner, depth = at.depth + 1 } else continue end end
				next_one()
			end))
		end))
	end
	--: is_function(next_one, {}, {})
	next_one()
	return steps.running
end
--: is_function(M.find_one, { folders.Folder, String, Number, results.Told(Optional(Found)) }, { results.Running })

function M.parts(all, count, lost, make, told)
	--: is(all, List(Found))
	--: is(lost, List(results.Loss))
	--: is(count, Number)
	--: is(make, Function({ Found, results.Told(Made(N)) }, { results.Running }))
	--: is(told, results.Told(results.Part(N)))
	local function from(first, tell)
		--: is(first, Number)
		--: is(tell, results.Told(results.Part(N)))
		local steps, made, losses = results.steps(), {}, {}
		--: is(made, List(N)); is(losses, List(results.Loss))
		if first == 1 then for _, loss in ipairs(lost) do losses[#losses + 1] = loss end end
		local function go(i)
			--: is(i, Number)
			local one = all[i]
			if one == nil or i >= first + count then
				local more = nil --: is(more, Optional(Function({ results.Told(results.Part(N)) }, { results.Running })))
				if one ~= nil then more = function(hear) return from(i, hear) end end
				return tell(results.part(made, more, losses))
			end
			steps.now(make(one, function(result)
				if result.is == "done" then
					made[#made + 1] = result.value.item
					go(i + 1)
				elseif result.is == "failed" then
					losses[#losses + 1] = { what = one.source.name, why = result.why }
					go(i + 1)
				else tell(result) end
			end))
		end
		--: is_function(go, { Number }, {})
		go(first)
		return steps.running
	end
	--: is_function(from, { Number, results.Told(results.Part(N)) }, { results.Running })
	return from(1, told)
end
--: is_function(M.parts, { List(Found), Number, List(results.Loss), Function({ Found, results.Told(Made(N)) }, { results.Running }), results.Told(results.Part(N)) }, { results.Running })

return M
