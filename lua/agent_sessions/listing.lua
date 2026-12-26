-- Lists of saved sessions, which are files.
--
--   listing.newest_first(folder, pattern, deepest, told): all files whose name fits the Lua pattern, in this folder and in those in it, down to `deepest` levels, the last changed first
--   listing.parts(all, count, make, told): these as results.Part: make(one, told(result)) for each, `count` at once. One that fails is left out: it is gone by then, or none for this list
local folders = require("folders.folder")
local lines = require("agent_sessions.lines")
local results = require("results")

local M = {}

--: Found = { source = lines.Source, changed_at_unix_seconds = Number }

function M.newest_first(folder, pattern, deepest, told)
	--: is(folder, folders.Folder)
	--: is(pattern, String)
	--: is(deepest, Number)
	--: is(told, results.Told(List(Found)))
	local steps, all, left = results.steps(), {}, { { folder = folder, depth = 0 } }
	--: is(all, List(Found)); is(left, List({ folder = folders.Folder, depth = Number }))
	local function next_one()
		local at = table.remove(left)
		if not at then
			table.sort(all, function(a, b)
				--: is(a, Found)
				--: is(b, Found)
				if a.changed_at_unix_seconds ~= b.changed_at_unix_seconds then return a.changed_at_unix_seconds > b.changed_at_unix_seconds end
				return a.source.name > b.source.name
			end)
			return told(results.done(all))
		end
		steps.now(results.list_all(at.folder.list, function(result)
			--: is(result, results.Result(List(folders.Entry)))
			if result.is ~= "done" then return told(result) end
			for _, one in ipairs(result.value) do
				local inner, file = one.is == "folder" and one, one.is == "file" and one
				if inner and at.depth < deepest then left[#left + 1] = { folder = inner, depth = at.depth + 1 } end
				if file and file.name:find(pattern) then all[#all + 1] = { source = { folder = at.folder, name = file.name }, changed_at_unix_seconds = file.file.changed_at_unix_seconds or 0 } end
			end
			next_one()
		end))
	end
	--: is_function(next_one, {}, {})
	next_one()
	return steps.running
end
--: is_function(M.newest_first, { folders.Folder, String, Number, results.Told(List(Found)) }, { results.Running })

function M.parts(all, count, make, told)
	--: is(all, List(T))
	--: is(count, Number)
	--: is(make, Function({ T, results.Told(N) }, { results.Running }))
	--: is(told, results.Told(results.Part(N)))
	local function from(first, tell)
		--: is(first, Number)
		--: is(tell, results.Told(results.Part(N)))
		local steps, made = results.steps(), {}
		--: is(made, List(N))
		local function go(i)
			--: is(i, Number)
			local one = all[i]
			if one == nil or i >= first + count then
				local more = nil --: is(more, Optional(Function({ results.Told(results.Part(N)) }, { results.Running })))
				if one ~= nil then more = function(hear) return from(i, hear) end end
				return tell(results.part(made, more))
			end
			steps.now(make(one, function(result)
				if result.is == "done" then
					made[#made + 1] = result.value
					go(i + 1)
				elseif result.is == "failed" then go(i + 1)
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
--: is_function(M.parts, { List(T), Number, Function({ T, results.Told(N) }, { results.Running }), results.Told(results.Part(N)) }, { results.Running })

return M
