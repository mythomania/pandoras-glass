-- Single files of a folder.Folder by their path in it, such as "a/b", which is how the programs of repositories name them.
--
--   files.find(steps, folder, path, fail, next): next(Entry), or next(nil) if there is none
--   files.read(steps, folder, path, fail, next): next(content), of a link where it leads. Fails if there is none
--   files.set(steps, folder, path, content, fail, next): makes it this content, with the folders that it needs; nil: takes it away, and the folders that are
--     empty then. Fails if something else than a file has its place
local folders = require("folders.folder")
local results = require("results")

local M = {}

--: local Steps = results.Steps

local function in_folder(steps, at, name, fail, next_)
	--: is(steps, Steps)
	--: is(at, folders.Folder)
	--: is(name, String)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ Optional(folders.Entry) }, {}))
	steps.now(results.list_all(at.list, function(listed)
		--: is(listed, results.Result(List(folders.Entry)))
		if listed.is ~= "done" then return fail(listed) end
		for _, one in ipairs(listed.value) do if one.name == name then return next_(one) end end
		next_(nil)
	end))
end

function M.find(steps, folder, path, fail, next_)
	--: is(steps, Steps)
	--: is(folder, folders.Folder)
	--: is(path, String)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ Optional(folders.Entry) }, {}))
	local first, rest = path:match("^([^/]+)/(.+)$")
	in_folder(steps, folder, first or path, fail, function(entry)
		if not rest or not entry then return next_(entry) end
		if entry.is == "folder" then M.find(steps, entry, rest, fail, next_) else next_(nil) end
	end)
end
--: is_function(M.find, { Steps, folders.Folder, String, Function({ results.Trouble }, {}), Function({ Optional(folders.Entry) }, {}) }, {})

function M.read(steps, folder, path, fail, next_)
	--: is(steps, Steps)
	--: is(folder, folders.Folder)
	--: is(path, String)
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({ String }, {}))
	M.find(steps, folder, path, fail, function(entry)
		if not entry then return fail(results.failed("there is no " .. path .. " any more")) end
		if entry.is == "link" then return next_(entry.leads_to) end
		if entry.is ~= "file" then return fail(results.failed(path .. " isn't a file")) end
		steps.now(entry.read(function(content)
			if content.is == "done" then next_(content.value) else fail(content) end
		end))
	end)
end
--: is_function(M.read, { Steps, folders.Folder, String, Function({ results.Trouble }, {}), Function({ String }, {}) }, {})

function M.set(steps, at, path, content, fail, next_)
	--: is(steps, Steps)
	--: is(at, folders.Folder)
	--: is(path, String)
	--: is(content, Optional(String))
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({}, {}))
	local first, rest = path:match("^([^/]+)/(.+)$")
	local name = first or path
	local function heard(result)
		--: is(result, results.Result(folders.File))
		if result.is == "done" then next_() else fail(result) end
	end
	--: is(heard, results.Told(folders.File))
	local function gone(result)
		--: is(result, results.Result(results.Nothing))
		if result.is == "done" then next_() else fail(result) end
	end
	--: is(gone, results.Told(results.Nothing))
	in_folder(steps, at, name, fail, function(entry)
		if rest then
			local function inside(folder_there)
				--: is(folder_there, folders.Subfolder)
				M.set(steps, folder_there, rest, content, fail, function()
					if content then return next_() end
					steps.now(results.list_all(folder_there.list, function(left)
						--: is(left, results.Result(List(folders.Entry)))
						if left.is ~= "done" then return fail(left) end
						if #left.value > 0 then return next_() end
						steps.now(folder_there.remove_if_empty(gone))
					end))
				end)
			end
			if entry and entry.is == "folder" then return inside(entry) end
			if entry then return fail(results.failed(name .. " is in the way")) end
			if not content then return next_() end
			return steps.now(at.add_folder(name, function(made)
				if made.is == "done" then inside(made.value) else fail(made) end
			end))
		end
		if not entry then
			if content then return steps.now(at.add_file({ name = name, content = content }, heard)) end
			return next_()
		end
		if entry.is == "link" and not content then return steps.now(entry.remove(gone)) end
		if entry.is ~= "file" then return fail(results.failed(name .. " is in the way")) end
		if content then steps.now(entry.replace(content, heard)) else steps.now(entry.remove(gone)) end
	end)
end
--: is_function(M.set, { Steps, folders.Folder, String, Optional(String), Function({ results.Trouble }, {}), Function({}, {}) }, {})

return M
