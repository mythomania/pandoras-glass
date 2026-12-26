-- Documents that are a ZIP archive with files in it, as docx and epub are, in memory.
--
--   archive.open(tools, content, told): tells an Archive. tools: those of files.formats.zip
--   Archive: files: by their path. read(path, told). write(files, told): the content of the archive with these instead of what was called that, or besides; all others stay as
--     they are, byte by byte. The Archive itself doesn't change
local files = require("files.file")
local folders = require("folders.folder")
local results = require("results")
local zip = require("files.formats.zip")

local M = {}

--: local File = files.File
--: Archive = { files = Map(String, File), read = Function({ String, results.Told(String) }, { results.Running }), write = Function({ Map(String, String), results.Told(String) }, { results.Running }) }
--: Holder = { content = String }

-- A File that is only in memory. holder: has its content after each change.
local function held(tools, holder)
	--: is(tools, zip.Tools); is(holder, Holder)
	local content = holder.content
	return { is_same_as = function() return true end, size_bytes = #content, changed_at_unix_seconds = nil, is_program = nil, unpacks_before_bytes = nil, loses_if_changed = {}, read = function(told) return results.later(tools, told, results.done(content)) end, read_part = function(range, told)
		return results.later(tools, told, results.done(content:sub(range.from_byte + 1, range.from_byte + range.count_bytes)))
	end, replace = function(new, told)
		holder.content = new
		return results.later(tools, told, results.done(held(tools, holder)))
	end }
end
--: is_function(held, { zip.Tools, Holder }, { File })

local function folder_of(tools, holder, told)
	--: is(tools, zip.Tools); is(holder, Holder); is(told, results.Told(folders.Folder))
	return zip(tools).look_inside(held(tools, holder), function(looked)
		if looked.is ~= "done" then return told(looked) end
		local inside = looked.value
		if inside.is == "folder" then told(results.done(inside.folder)) else told(results.failed("this isn't an archive with files")) end
	end)
end
--: is_function(folder_of, { zip.Tools, Holder, results.Told(folders.Folder) }, { results.Running })

function M.open(tools, content, told)
	--: is(tools, zip.Tools); is(content, String); is(told, results.Told(Archive))
	local steps, there = results.steps(), {}
	--: is(there, Map(String, File))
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
				elseif entry.is == "file" then there[before .. entry.name] = entry.file
				else return go_on() end
				go_on()
			end
			--: is_function(go_on, {}, {})
			go_on()
		end))
	end
	--: is_function(look, { folders.Folder, String, Function({}, {}) }, {})
	local function opened()
		local archive = { files = there, read = function(path, heard)
			local file = there[path]
			if not file then return results.later(tools, heard, results.failed("there is no " .. path .. " in it")) end
			return file.read(heard)
		end, write = function(new, heard)
			--: is(new, Map(String, String))
			local holder, left = { content = content }, {}
			--: is(holder, Holder); is(left, List(String))
			for path in pairs(new) do left[#left + 1] = path end
			table.sort(left)
			local writing = results.steps()
			local go_on = nil
			--: is(go_on, Optional(Function({}, {})))
			local function put(folder, names, text)
				--: is(folder, folders.Folder); is(names, List(String)); is(text, String)
				local name = table.remove(names, 1) or ""
				writing.now(results.list_all(folder.list, function(listed)
					--: is(listed, results.Result(List(folders.Entry)))
					if listed.is ~= "done" then return heard(listed) end
					local function next_one()
						local go = go_on
						if go then go() end
					end
					for _, entry in ipairs(listed.value) do
						if entry.name == name then
							if entry.is == "folder" and #names > 0 then return put(entry, names, text)
							elseif entry.is == "file" and #names == 0 then 								local replace = entry.file.replace
								if not replace then return heard(results.failed(name .. " can't be replaced")) end
								return writing.now(replace(text, function(replaced) if replaced.is ~= "done" then heard(replaced) else next_one() end end))
							else return heard(results.failed(name .. " is something else")) end
						end
					end
					local add_file, add_folder, file = folder.add_file, folder.add_folder, { name = name, content = text } --: is(file, folders.NewFile)
					if not add_file or not add_folder then return heard(results.failed("nothing can be added to this archive")) end
					if #names == 0 then return writing.now(add_file(file, function(added) if added.is ~= "done" then heard(added) else next_one() end end)) end
					writing.now(add_folder(name, function(added)
						if added.is ~= "done" then return heard(added) end
						put(added.value, names, text)
					end))
				end))
			end
			--: is_function(put, { folders.Folder, List(String), String }, {})
			local function begin(own)
			--: is(own, folders.Folder)
			go_on = function()
				if writing.is_stopped() then return heard({ is = "stopped" }) end
				local path = table.remove(left)
				if not path then return heard(results.done(holder.content)) end
				local names = {}
				--: is(names, List(String))
				for name in path:gmatch("[^/]+") do names[#names + 1] = name end
				put(own, names, new[path] or "")
			end
			local go = go_on
			if go then go() end
			end
			--: is_function(begin, { folders.Folder }, {})
			if #left == 0 then return results.later(tools, heard, results.done(content)) end
			writing.now(folder_of(tools, holder, function(found) if found.is ~= "done" then heard(found) else begin(found.value) end end))
			return writing.running
		end } --: is(archive, Archive)
		told(results.done(archive))
	end
	--: is_function(opened, {}, {})
	steps.now(folder_of(tools, { content = content }, function(found)
		if found.is ~= "done" then return told(found) end
		look(found.value, "", opened)
	end))
	return steps.running
end
--: is_function(M.open, { zip.Tools, String, results.Told(Archive) }, { results.Running })

return M
