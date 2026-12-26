-- What takes up the space in a folder, on whatever disk or server that is.
--
--   space_use.find(tools, folder, most, told) -> a Running, with how many files it has looked at: tells a Use
--   Use: of the folder itself. size_bytes: of all files in it, however deep, as they say it themselves: what a disk needs for them can be more or, with holes and the like, less. largest: at most `most` of what
--     is directly in it, the largest first, each a Use again
--     entry: what it is, so that something can be done with it. nil for the outermost
--     unknown: how many folders in it couldn't be looked into, whose size isn't counted: with one of them, all of it is only "at least"
--   Links aren't followed. The same file under two names counts twice, as a Folder can't tell
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: Use = { name = String, size_bytes = Number, files = Number, unknown = Number, entry = Optional(folders.Entry), largest = List(Use) }

-- How often it's told how far it is.
local EACH = 100

function M.find(tools, folder, most, told)
	--: is(tools, results.Tools)
	--: is(folder, folders.Folder)
	--: is(most, Number)
	--: is(told, results.Told(Use))
	local steps, seen, last_told = results.steps_with_progress(), 0, 0
	local function keep(own)
		--: is(own, Use)
		table.sort(own.largest, function(a, b)
			if a.size_bytes ~= b.size_bytes then return a.size_bytes > b.size_bytes end
			return a.name < b.name
		end)
		for i = #own.largest, most + 1, -1 do own.largest[i] = nil end
	end
	local function look(at, own, done)
		--: is(at, folders.Folder)
		--: is(own, Use)
		--: is(done, Function({}, {}))
		steps.now(results.list_all(at.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is == "stopped" or steps.is_stopped() then return told({ is = "stopped" }) end
			if listed.is ~= "done" then
				if own.entry == nil then return told(listed) end
				own.unknown = own.unknown + 1
				return done()
			end
			local left = listed.value
			local function go()
				while true do
					local entry = table.remove(left)
					if not entry then
						keep(own)
						return done()
					end
					if entry.is == "folder" then
						local inner = { name = entry.name, size_bytes = 0, files = 0, unknown = 0, entry = entry, largest = {} } --: is(inner, Use)
						-- Not from here, as folders in folders would make the stack ever deeper.
						tools.wake(function()
							look(entry, inner, function()
								own.size_bytes, own.files, own.unknown = own.size_bytes + inner.size_bytes, own.files + inner.files, own.unknown + inner.unknown
								own.largest[#own.largest + 1] = inner
								if #own.largest > 4 * most + 64 then keep(own) end
								go()
							end)
						end, tools.now_ms())
						return
					end
					local size = 0
					if entry.is == "file" then size = entry.file.size_bytes ?? 0 else size = 0 end
					own.size_bytes, own.files, seen = own.size_bytes + size, own.files + 1, seen + 1
					own.largest[#own.largest + 1] = { name = entry.name, size_bytes = size, files = 1, unknown = 0, entry = entry, largest = {} }
					if #own.largest > 4 * most + 64 then keep(own) end
					if seen - last_told >= EACH then
						last_told = seen
						steps.tell_progress({ done = seen, total = nil, unit = "files" })
					end
				end
			end
			--: is_function(go, {}, {})
			go()
		end))
	end
	--: is_function(look, { folders.Folder, Use, Function({}, {}) }, {})
	local all = { name = "", size_bytes = 0, files = 0, unknown = 0, entry = nil, largest = {} } --: is(all, Use)
	look(folder, all, function()
		steps.tell_progress({ done = seen, total = seen, unit = "files" })
		told(results.done(all))
	end)
	return steps.running
end
--: is_function(M.find, { results.Tools, folders.Folder, Number, results.Told(Use) }, { results.Running })

return M
