-- Documents that are a ZIP archive with files in it, as docx and epub are, in memory.
--
--   archive.open(tools, content, told): tells an Archive. tools: those of folders.zip
--   Archive: files: by their path. read(path, told). write(files, told): the content of the archive with these instead of what was called that, or besides; all others stay as
--     they are, byte by byte. The Archive itself doesn't change
local folders = require("folders.folder")
local results = require("results")
local zips = require("folders.zip")

local M = {}

--: Archive = { files = Map(String, folders.File), read = Function({ String, results.Told(String) }, { results.Running }), write = Function({ Map(String, String), results.Told(String) }, { results.Running }) }
--: Holder = { content = String }

-- A File that is only in memory. holder: has its content after each change.
local function held(tools, holder)
	--: is(tools, zips.Tools); is(holder, Holder)
	local content = holder.content
	return { is = "file", name = "archive", is_same_as = function() return true end, size_bytes = #content, changed_at_unix_seconds = nil, is_program = nil, read = function(told) return results.later(tools, told, results.done(content)) end, read_part = function(range, told)
		return results.later(tools, told, results.done(content:sub(range.from_byte + 1, range.from_byte + range.count_bytes)))
	end, replace = function(new, told)
		holder.content = new
		return results.later(tools, told, results.done(held(tools, holder)))
	end, remove = function(told) return results.later(tools, told, results.failed("this is only in memory")) end }
end
--: is_function(held, { zips.Tools, Holder }, { folders.File })

local function folder_of(tools, holder)
	--: is(tools, zips.Tools); is(holder, Holder)
	return zips({ tools = tools, look = function(told) return results.later(tools, told, results.done(held(tools, holder))) end })
end

function M.open(tools, content, told)
	--: is(tools, zips.Tools); is(content, String); is(told, results.Told(Archive))
	local steps, files = results.steps(), {}
	--: is(files, Map(String, folders.File))
	local function look(folder, before, next_)
		--: is(folder, folders.Folder); is(before, String); is(next_, Function({}, {}))
		steps.now(results.list_all(folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return told(listed) end
			local left = listed.value
			local function go_on()
				local entry = table.remove(left)
				if not entry then return next_() end
				if entry.is == "folder" then return look(entry, before .. entry.name .. "/", go_on)
				elseif entry.is == "file" then files[before .. entry.name] = entry
				else return go_on() end
				go_on()
			end
			--: is_function(go_on, {}, {})
			go_on()
		end))
	end
	--: is_function(look, { folders.Folder, String, Function({}, {}) }, {})
	look(folder_of(tools, { content = content }), "", function()
		local archive = { files = files, read = function(path, heard)
			local file = files[path]
			if not file then return results.later(tools, heard, results.failed("there is no " .. path .. " in it")) end
			return file.read(heard)
		end, write = function(new, heard)
			--: is(new, Map(String, String))
			local holder, left = { content = content }, {}
			--: is(holder, Holder); is(left, List(String))
			for path in pairs(new) do left[#left + 1] = path end
			table.sort(left)
			local own, writing = folder_of(tools, holder), results.steps()
			local go_on = nil
			--: is(go_on, Optional(Function({}, {})))
			local function put(folder, names, text)
				--: is(folder, folders.Folder); is(names, List(String)); is(text, String)
				local name = table.remove(names, 1) or ""
				writing.now(results.list_all(folder.list, function(listed)
					--: is(listed, results.Result(List(folders.Entry)))
					if listed.is ~= "done" then return heard(listed) end
					local function written(result)
						--: is(result, results.Result(folders.File))
						if result.is ~= "done" then return heard(result) end
						local go = go_on
						if go then go() end
					end
					--: is(written, results.Told(folders.File))
					for _, entry in ipairs(listed.value) do
						if entry.name == name then
							if entry.is == "folder" and #names > 0 then return put(entry, names, text)
							elseif entry.is == "file" and #names == 0 then return writing.now(entry.replace(text, written))
							else return heard(results.failed(name .. " is something else")) end
						end
					end
					if #names == 0 then return writing.now(folder.add_file({ name = name, content = text }, written)) end
					writing.now(folder.add_folder(name, function(added)
						if added.is ~= "done" then return heard(added) end
						put(added.value, names, text)
					end))
				end))
			end
			--: is_function(put, { folders.Folder, List(String), String }, {})
			go_on = function()
				if writing.is_stopped() then return heard({ is = "stopped" }) end
				local path = table.remove(left)
				if not path then return heard(results.done(holder.content)) end
				local names = {}
				--: is(names, List(String))
				for name in path:gmatch("[^/]+") do names[#names + 1] = name end
				put(own, names, new[path] or "")
			end
			if #left == 0 then return results.later(tools, heard, results.done(content)) end
			local go = go_on
			if go then go() end
			return writing.running
		end } --: is(archive, Archive)
		told(results.done(archive))
	end)
	return steps.running
end
--: is_function(M.open, { zips.Tools, String, results.Told(Archive) }, { results.Running })

return M
