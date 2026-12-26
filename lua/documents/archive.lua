-- Documents that are a ZIP archive with files in it, as docx and epub are, in memory.
--
--   archive.open(tools, content, told): tells an Archive. tools: those of files.formats.zip. archive.open_file(tools, file, told): that of a file, of which only those parts are read that somebody asks for
--   Archive: files: by their path. read(path, told). write(files, told): the content of the archive with these instead of what was called that, or besides; all others stay as
--     they are, byte by byte. The Archive itself doesn't change
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")
local zips = require("files.formats.zip")

local M = {}

--: Archive = { files = Map(String, files.File), read = Function({ String, results.Told(String) }, { results.Running }), write = Function({ Map(String, String), results.Told(String) }, { results.Running }) }
--: Holder = { content = String }

-- A File that is only in memory. holder: has its content after each change.
local function held(tools, holder)
	--: is(tools, zips.Tools); is(holder, Holder)
	local content = holder.content
	return { is_same_as = function() return true end, size_bytes = #content, changed_at_unix_seconds = nil, is_program = nil, loses_if_changed = {}, read = function(told) return results.later(tools, told, results.done(content)) end, read_part = function(range, told)
		return results.later(tools, told, results.done(content:sub(range.from_byte + 1, range.from_byte + range.count_bytes)))
	end, replace = function(new, told)
		holder.content = new
		return results.later(tools, told, results.done(held(tools, holder)))
	end }
end
--: is_function(held, { zips.Tools, Holder }, { files.File })

local function open_folder(tools, file, told)
	--: is(tools, zips.Tools); is(file, files.File); is(told, results.Told(folders.Folder))
	return zips(tools).look_inside(file, function(looked)
		if looked.is ~= "done" then return told(looked) end
		local inside = looked.value
		if inside.is ~= "folder" then return told(results.failed("there is no folder in it")) end
		told(results.done(inside.folder))
	end)
end
--: is_function(open_folder, { zips.Tools, files.File, results.Told(folders.Folder) }, { results.Running })

function M.open_file(tools, original, told)
	--: is(tools, zips.Tools); is(original, files.File); is(told, results.Told(Archive))
	local steps, found = results.steps(), {}
	--: is(found, Map(String, files.File))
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
				elseif entry.is == "file" then found[before .. entry.name] = entry.file
				else return go_on() end
				go_on()
			end
			--: is_function(go_on, {}, {})
			go_on()
		end))
	end
	--: is_function(look, { folders.Folder, String, Function({}, {}) }, {})
	steps.now(open_folder(tools, original, function(opened)
	if opened.is ~= "done" then return told(opened) end
	look(opened.value, "", function()
		local archive = { files = found, read = function(path, heard)
			local file = found[path]
			if not file then return results.later(tools, heard, results.failed("there is no " .. path .. " in it")) end
			return file.read(heard)
		end, write = function(new, heard)
			--: is(new, Map(String, String))
			local holder, left = { content = "" }, {}
			--: is(holder, Holder); is(left, List(String))
			for path in pairs(new) do left[#left + 1] = path end
			table.sort(left)
			local writing = results.steps()
			local own, go_on = nil, nil
			--: is(own, Optional(folders.Folder)); is(go_on, Optional(Function({}, {})))
			local function put(folder, names, text)
				--: is(folder, folders.Folder); is(names, List(String)); is(text, String)
				local name = table.remove(names, 1) or ""
				writing.now(results.list_all(folder.list, function(listed)
					--: is(listed, results.Result(List(folders.Entry)))
					if listed.is ~= "done" then return heard(listed) end
					local function replaced(result)
						--: is(result, results.Result(files.File))
						local go = go_on
						if result.is ~= "done" then return heard(result) end
						if go then go() end
					end
					--: is(replaced, results.Told(files.File))
					local function added_one(result)
						--: is(result, results.Result(folders.PlacedFile))
						local go = go_on
						if result.is ~= "done" then return heard(result) end
						if go then go() end
					end
					--: is(added_one, results.Told(folders.PlacedFile))
					for _, entry in ipairs(listed.value) do
						if entry.name == name then
							local replace = entry.is == "file" and entry.file.replace or nil
							if entry.is == "folder" and #names > 0 then return put(entry, names, text)
							elseif replace and #names == 0 then return writing.now(replace(text, replaced))
							else return heard(results.failed(name .. " is something else")) end
						end
					end
					local add_file, add_folder = folder.add_file, folder.add_folder
					if not add_file or not add_folder then return heard(results.failed("nothing can be added to it")) end
					if #names == 0 then return writing.now(add_file({ name = name, content = text }, added_one)) end
					writing.now(add_folder(name, function(added)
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
				if own then put(own, names, new[path] or "") end
			end
			writing.now(original.read(function(whole)
				if whole.is ~= "done" or #left == 0 then return heard(whole) end
				holder.content = whole.value
				writing.now(open_folder(tools, held(tools, holder), function(again)
					if again.is ~= "done" then return heard(again) end
					own = again.value
					local go = go_on
					if go then go() end
				end))
			end))
			return writing.running
		end } --: is(archive, Archive)
		told(results.done(archive))
	end)
	end))
	return steps.running
end
--: is_function(M.open_file, { zips.Tools, files.File, results.Told(Archive) }, { results.Running })
function M.open(tools, content, told) return M.open_file(tools, held(tools, { content = content }), told) end
--: is_function(M.open, { zips.Tools, String, results.Told(Archive) }, { results.Running })

return M
