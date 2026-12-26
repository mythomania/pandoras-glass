-- A file that is read and written as a whole, by a program and by others beside it: what is in it, and changes that lose nothing that nobody has seen.
--
--   text_file(folder, name) -> TextFile:
--     read(told): what is in it; "" if there is none yet
--     change(edit, told): edit(text) -> what it's to be, or nil and why not. It tells what is there then. Fails if somebody else changes it in between
--     remove(told): done, too, if there is none
local folders = require("folders.folder")
local results = require("results")

--: local Running = results.Running
--: Edit = Function({ String }, { Optional(String), Optional(String) })
--: TextFile = { read = Function({ results.Told(String) }, { Running }), change = Function({ Edit, results.Told(String) }, { Running }), remove = Function({ results.Told(results.Nothing) }, { Running }) }

local function text_file(folder, name)
	--: is(folder, folders.Folder)
	--: is(name, String)
	local function look(steps, fail, next_)
		--: is(steps, results.Steps)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Optional(folders.PlacedFile), String }, {}))
		steps.now(results.list_all(folder.list, function(listed)
			--: is(listed, results.Result(List(folders.Entry)))
			if listed.is ~= "done" then return fail(listed) end
			for _, one in ipairs(listed.value) do
				if one.name == name then
					if one.is ~= "file" then return fail(results.failed(name .. " isn't a file")) end
					local file = one
					return steps.now(file.file.read(function(read) if read.is == "done" then next_(file, read.value) else fail(read) end end))
				end
			end
			next_(nil, "")
		end))
	end
	--: is_function(look, { results.Steps, Function({ results.Trouble }, {}), Function({ Optional(folders.PlacedFile), String }, {}) }, {})
	local own = { read = function(told)
		local steps = results.steps()
		look(steps, told, function(_, text) told(results.done(text)) end)
		return steps.running
	end, change = function(edit, told)
		local steps = results.steps()
		look(steps, told, function(file, text)
			local content, why = edit(text)
			if not content then return told(results.failed(why or "it can't be changed like that")) end
			if content == text then return told(results.done(text)) end
			if not file then
				local add_file = folder.add_file
				if not add_file then return told(results.failed("nothing can be added there")) end
				return steps.now(add_file({ name = name, content = content }, function(result) if result.is == "done" then told(results.done(content)) else told(result) end end))
			end
			local replace = file.file.replace
			if not replace then return told(results.failed((file.count_places or 1) > 1 and name .. " has several places, and can only be changed at one" or name .. " can't be changed there")) end
			steps.now(replace(content, function(result) if result.is == "done" then told(results.done(content)) else told(result) end end))
		end)
		return steps.running
	end, remove = function(told)
		local steps = results.steps()
		look(steps, told, function(file)
			if not file then return told(results.nothing) end
			local remove = file.remove
			if remove then steps.now(remove(told)) else told(results.failed("nothing can be removed there")) end
		end)
		return steps.running
	end } --: is(own, TextFile)
	return own
end
--: is_function(text_file, { folders.Folder, String }, { TextFile })

local M = { open = text_file }
return M
