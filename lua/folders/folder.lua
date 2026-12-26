-- A place with files and folders in it, wherever that is.
--
--   Folder:
--     list(told): what is directly in it, in no particular order
--     add_file(file, told): fails if there is something with this name already
--     add_folder(name, told): likewise; it's empty then
--   What is in it is an Entry, by `is`. Each is as it was when it was told, and isn't changed by what happens later:
--     "file": size_bytes. changed_at_unix_seconds: nil if nobody knows
--       read(told): the whole content, as it is now
--       replace(content, told): the new File. Fails if somebody else has changed the file since this one was told, so nothing is lost that
--         nobody has seen. A File that was replaced can't be replaced again, but the new one can
--       remove(told): fails for the same reason
--     "folder": a Folder itself. remove_if_empty(told): fails if there is something in it
--     "other": what is neither, such as a link or a device. It can be seen and removed, but nothing leads where it leads
--   A change that failed or is unclear leaves a file as it was, or as it was to become, and never something in between.
--   A name is bytes, without "/" and "\0", and isn't "", "." or "..". Some folders can't have every name: they fail, and say why.
--
--   folder.problem_of_name(name) -> why nothing can be called that, or nil. For impls
--   folder.remove_with_contents(subfolder, told): removes one after the other, and stops at the first that it can't. Those before are gone then
--   folder.copy_file(file, folder, told): the File in the other folder
local results = require("results")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: NewFile = { name = String, content = String }
--: File = { is = "file", name = String, size_bytes = Number, changed_at_unix_seconds = Optional(Number), read = Function({ results.Told(String) }, { Running }), replace = Function({ String, results.Told(File) }, { Running }), remove = Function({ results.Told(Nothing) }, { Running }) }
--: Folder = { list = Function({ results.Told(results.Part(Entry)) }, { Running }), add_file = Function({ NewFile, results.Told(File) }, { Running }), add_folder = Function({ String, results.Told(Subfolder) }, { Running }) }
--: Subfolder = { is = "folder", name = String, list = Function({ results.Told(results.Part(Entry)) }, { Running }), add_file = Function({ NewFile, results.Told(File) }, { Running }), add_folder = Function({ String, results.Told(Subfolder) }, { Running }), remove_if_empty = Function({ results.Told(Nothing) }, { Running }) }
--: extends(Subfolder, Folder)
--: Other = { is = "other", name = String, remove = Function({ results.Told(Nothing) }, { Running }) }
--: Entry = OneOf(File, Subfolder, Other)

function M.problem_of_name(name)
	--: is(name, String)
	if name == "" or name == "." or name == ".." or name:find("[/%z]") then return ("nothing can be called %q"):format(name) end
	return nil
end
--: is_function(M.problem_of_name, { String }, { Optional(String) })

function M.remove_with_contents(subfolder, told)
	--: is(subfolder, Subfolder)
	--: is(told, results.Told(Nothing))
	local steps = results.steps()
	steps.now(results.list_all(subfolder.list, function(listed)
		--: is(listed, results.Result(List(Entry)))
		if listed.is ~= "done" then return told(listed) end
		local left = listed.value
		local function remove_next(result)
			--: is(result, results.Result(Nothing))
			if result.is ~= "done" then return told(result) end
			local entry = table.remove(left)
			if not entry then return steps.now(subfolder.remove_if_empty(told)) end
			if entry.is == "folder" then steps.now(M.remove_with_contents(entry, remove_next))
			elseif entry.is == "file" then steps.now(entry.remove(remove_next))
			else steps.now(entry.remove(remove_next)) end
		end
		--: is_function(remove_next, { results.Result(Nothing) }, {})
		remove_next(results.nothing)
	end))
	return steps.running
end
--: is_function(M.remove_with_contents, { Subfolder, results.Told(Nothing) }, { Running })

function M.copy_file(file, folder, told)
	--: is(file, File)
	--: is(folder, Folder)
	--: is(told, results.Told(File))
	local steps = results.steps()
	steps.now(file.read(function(read)
		if read.is ~= "done" then return told(read) end
		steps.now(folder.add_file({ name = file.name, content = read.value }, told))
	end))
	return steps.running
end
--: is_function(M.copy_file, { File, Folder, results.Told(File) }, { Running })

return M
