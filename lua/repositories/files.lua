-- Single files of a folder.Folder by their path in it, such as "a/b", which is how the programs of repositories name them.
--
--   files.find(steps, folder, path, fail, next): next(Entry), or next(nil) if there is none
--   files.read(steps, folder, path, fail, next): next(content), of a link where it leads. Fails if there is none
--   files.set(steps, folder, path, content, fail, next): makes it this content, with the folders that it needs; nil: takes it away, and the folders that are
--     empty then. Fails if something else than a file has its place
local contents = require("files.file")
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: local Steps = results.OperationSequence

local function in_folder(steps, at, name, fail, next_)
	--: is(steps, Steps)
	--: is(at, folders.Folder)
	--: is(name, String)
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ Optional(folders.Entry) }, {}))
	--: returns()
	steps.set_current_operation(results.list_all_ignoring_data_losses(at.list, function(listed)
		--: is(listed, results.Result(List(folders.Entry)))
		if listed.discriminator ~= "done" then return fail(listed) end
		for _, one in ipairs(listed.value) do if one.name == name then return next_(one) end end
		next_(nil)
	end))
end

function M.find_entry(steps, folder, path, fail, next_)
	--: is(steps, Steps)
	--: is(folder, folders.Folder)
	--: is(path, String)
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ Optional(folders.Entry) }, {}))
	--: returns()
	local first, rest = path:match("^([^/]+)/(.+)$")
	in_folder(steps, folder, first or path, fail, function(entry)
		if not rest or not entry then return next_(entry) end
		if entry.discriminator == "folder" then M.find_entry(steps, entry, rest, fail, next_) else next_(nil) end
	end)
end

function M.read(steps, folder, path, fail, next_)
	--: is(steps, Steps)
	--: is(folder, folders.Folder)
	--: is(path, String)
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({ String }, {}))
	--: returns()
	M.find_entry(steps, folder, path, fail, function(entry)
		if not entry then return fail(results.failed("there is no " .. path .. " any more")) end
		if entry.discriminator == "link" then return next_(entry.link_target) end
		if entry.discriminator ~= "file" then return fail(results.failed(path .. " isn't a file")) end
		steps.set_current_operation(entry.file.read(function(content)
			if content.discriminator == "done" then next_(content.value) else fail(content) end
		end))
	end)
end

function M.set(steps, at, path, content, fail, next_)
	--: is(steps, Steps)
	--: is(at, folders.Folder)
	--: is(path, String)
	--: is(content, Optional(String))
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({}, {}))
	--: returns()
	local first, rest = path:match("^([^/]+)/(.+)$")
	local name = first or path
	local function heard(result)
		--: is(result, results.Result(folders.FileEntry))
		if result.discriminator == "done" then next_() else fail(result) end
	end
	--: is(heard, results.ResultCallback(folders.FileEntry))
	local function replaced(result)
		--: is(result, results.Result(contents.File))
		if result.discriminator == "done" then next_() else fail(result) end
	end
	--: is(replaced, results.ResultCallback(contents.File))
	local function cant() fail(results.failed(name .. " can't be changed there")) end
	local function gone(result)
		--: is(result, results.Result(results.NoValue))
		if result.discriminator == "done" then next_() else fail(result) end
	end
	--: is(gone, results.ResultCallback(results.NoValue))
	in_folder(steps, at, name, fail, function(entry)
		if rest then
			local function inside(folder_there)
				--: is(folder_there, folders.Subfolder)
				--: returns()
				M.set(steps, folder_there, rest, content, fail, function()
					if content then return next_() end
					steps.set_current_operation(results.list_all_ignoring_data_losses(folder_there.list, function(left)
						--: is(left, results.Result(List(folders.Entry)))
						if left.discriminator ~= "done" then return fail(left) end
						if #left.value > 0 then return next_() end
						local remove_if_empty = folder_there.remove_if_empty
						if remove_if_empty then steps.set_current_operation(remove_if_empty(gone)) else cant() end
					end))
				end)
			end
			if entry and entry.discriminator == "folder" then return inside(entry) end
			if entry then return fail(results.failed(name .. " is in the way")) end
			if not content then return next_() end
			local add_folder = at.add_folder
			if not add_folder then return cant() end
			return steps.set_current_operation(add_folder(name, function(made)
				if made.discriminator == "done" then inside(made.value) else fail(made) end
			end))
		end
		if not entry then
			if not content then return next_() end
			local add_file = at.add_file
			if add_file then return steps.set_current_operation(add_file({ name = name, content = content }, heard)) else return cant() end
		end
		if entry.discriminator ~= "file" and (entry.discriminator ~= "link" or content) then return fail(results.failed(name .. " is in the way")) end
		if not content then
			local remove = entry.remove
			if remove then return steps.set_current_operation(remove(gone)) else return cant() end
		end
		if entry.discriminator ~= "file" then return end
		local replace, separate = entry.file.replace, entry.break_hard_link
		if replace then return steps.set_current_operation(replace(content, replaced)) end
		if not separate then return cant() end
		-- At its other places it stays as it is, as when a program of a repository writes it.
		steps.set_current_operation(separate(function(made)
			if made.discriminator ~= "done" then return fail(made) end
			local replace_one = made.value.file.replace
			if replace_one then steps.set_current_operation(replace_one(content, replaced)) else cant() end
		end))
	end)
end

return M
