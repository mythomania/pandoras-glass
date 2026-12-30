-- A file that is read and written as a whole, by a program and by others beside it: what is in it, and changes that lose nothing that nobody has seen.
--
--   text_file(folder, name) -> TextFile:
--     read(told): what is in it; "" if there is none yet. It isn't read again as long as the File says that it's the same (version)
--     change(edit, told): edit(text) -> what it's to be, or nil and why not. It tells what is there then. Fails if somebody else changes it in between
--     remove(told): done, too, if there is none
local folders = require("folders.folder")
local results = require("results")

--: local Running = results.Operation
--: Edit = Function({ String }, { Optional(String), Optional(String) })
--: TextFile = { read = Function({ results.ResultCallback(String) }, { Running }), change = Function({ Edit, results.ResultCallback(String) }, { Running }), remove = Function({ results.ResultCallback(results.NoValue) }, { Running }) }

local function text_file(folder, name)
	--: is(folder, folders.Folder)
	--: is(name, String)
	--: returns(TextFile)
	local known = { version = nil, text = "" } --: is(known, { version = Optional(String), text = String })
	local function look(steps, can_be_known, fail, next_)
		--: is(steps, results.OperationSequence); is(can_be_known, Boolean)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Optional(folders.PlacedFile), String }, {}))
		--: returns()
		steps.set_current_operation(folder.find_one(name, function(found)
			if found.discriminator ~= "done" then return fail(found) end
			local file = found.value
			if not file then return next_(nil, "") end
			if file.discriminator ~= "file" then return fail(results.failed(name .. " isn't a file")) end
			local version = file.file.version
			if can_be_known and version and version == known.version then return next_(file, known.text) end
			steps.set_current_operation(file.file.read(function(read)
				if read.discriminator ~= "done" then return fail(read) end
				known.version, known.text = version, read.value
				next_(file, read.value)
			end))
		end))
	end
	local own = { read = function(told)
		local steps = results.create_operation_sequence()
		look(steps, true, told, function(_, text) told(results.success(text)) end)
		return steps.operation
	end, change = function(edit, told)
		local steps = results.create_operation_sequence()
		look(steps, false, told, function(file, text)
			local content, why = edit(text)
			if not content then return told(results.failed(why or "it can't be changed like that")) end
			if content == text then return told(results.success(text)) end
			if not file then
				local add_file = folder.add_file
				if not add_file then return told(results.failed("nothing can be added there")) end
				return steps.set_current_operation(add_file({ name = name, content = content }, function(result) if result.discriminator == "done" then told(results.success(content)) else told(result) end end))
			end
			local replace = file.file.replace
			if not replace then return told(results.failed((file.count_places or 1) > 1 and name .. " has several places, and can only be changed at one" or name .. " can't be changed there")) end
			steps.set_current_operation(replace(content, function(result) if result.discriminator == "done" then told(results.success(content)) else told(result) end end))
		end)
		return steps.operation
	end, remove = function(told)
		local steps = results.create_operation_sequence()
		look(steps, false, told, function(file)
			if not file then return told(results.success_without_value) end
			local remove = file.remove
			if remove then steps.set_current_operation(remove(told)) else told(results.failed("nothing can be removed there")) end
		end)
		return steps.operation
	end } --: is(own, TextFile)
	return own
end

local M = { open = text_file }
return M
