-- The notebooks that a device can search in what is shared with it, for everything.notes_source and everything.task_source: those in the shared folder, or the shared folder itself if it's in one.
--
--   shared_notebooks.of(all, path, name, is_single) -> the Shared ones. all: note_files.Folder of every notebook. path, name: of the shared folder. is_single: only one of its files is shared
--   shared_notebooks.new(tools, reach, root, list) -> Places. root: everything.looking's, without a path. list() -> the Shared ones now
--   Shared: names: the folders that lead to it from the shared one, outermost first. path: where it is on disk, for its index; nil: an index would find what isn't shared
--   Places: folders, roots, path_of and read as the two sources and everything.looking take them. Paths begin at the shared folder, so nothing says where that is
-- Everything is reached through root's folder, one name after the other, so that nothing is found which the device couldn't open.
local folders = require("folders.folder")
local in_folder = require("notes.in_folder")
local looking = require("everything.looking")
local note_files = require("everything.note_files")
local notes_source = require("everything.notes_source")
local percent = require("web.percent")
local reaching = require("everything.reach")
local results = require("results")
local thing = require("everything.thing")

local M = {}

-- days: note_files.Folder's, with its folder as it is from what is shared
--: Shared = { names = List(String), name = String, kind = note_files.Kind, path = Optional(String), days = Optional(note_files.Days) }
--: Places = { folders = Function({}, { List(note_files.Folder) }), roots = Function({}, { List(looking.Root) }), path_of = Function({ String }, { Optional(String) }), read = notes_source.Read }

local function is_below(path, outer) return outer == "/" or path:sub(1, #outer + 1) == outer .. "/" end
--: is_function(is_below, { String, String }, { Boolean })

function M.of(all, path, name, is_single)
	--: is(all, List(note_files.Folder)); is(path, String); is(name, String); is(is_single, Boolean)
	local out, around, longest = {}, nil, -1 --: is(out, List(Shared)); is(around, Optional(note_files.Folder)); is(longest, Number)
	for _, one in ipairs(all) do
		local own = one.path:gsub("(.)/+$", "%1")
		if own == path or is_below(path, own) then
			if #own > longest then around, longest = one, #own end
		elseif not is_single and is_below(own, path) then
			local names = {} --: is(names, List(String))
			for part in own:sub(#path + 1):gmatch("[^/]+") do names[#names + 1] = part end
			out[#out + 1] = { names = names, name = one.name, kind = one.kind, path = own, days = one.days }
		end
	end
	if around then
		-- A part of a notebook: the pages of days are where they are from there, if they are in it at all. "": all of it is their folder.
		local days, inside = around.days, path:sub(#(around.path:gsub("(.)/+$", "%1")) + 2)
		if days and inside ~= "" then
			local folder = days.folder
			local there = { title = days.title, file = days.file, folder = folder:sub(#inside + 2) } --: is(there, note_files.Days)
			if folder == inside or is_below(folder, inside) then days = there else days = nil end
		end
		out[#out + 1] = { names = {}, name = name, kind = around.kind, path = not is_single and path or nil, days = days }
	end
	return out
end
--: is_function(M.of, { List(note_files.Folder), String, String, Boolean }, { List(Shared) })

-- The folder that these names lead to, which is looked for when it's used.
local function folder_below(outer, names)
	--: is(outer, folders.Folder); is(names, List(String))
	if #names == 0 then return outer end
	local function reached(steps, fail, use)
		--: is(steps, results.Steps); is(fail, Function({ results.Trouble }, {})); is(use, Function({ folders.Folder }, {}))
		local function go(at, i)
			--: is(at, folders.Folder); is(i, Number)
			local name = names[i]
			if not name then return use(at) end
			steps.now(at.find_one(name, function(found)
				if found.is ~= "done" then return fail(found) end
				local there = found.value
				if not there or there.is ~= "folder" then return fail(results.failed("“" .. name .. "” isn't there anymore.")) end
				go(there, i + 1)
			end))
		end
		--: is_function(go, { folders.Folder, Number }, {})
		go(outer, 1)
	end
	--: is_function(reached, { results.Steps, Function({ results.Trouble }, {}), Function({ folders.Folder }, {}) }, {})
	return { list = function(told)
		local steps = results.steps()
		reached(steps, told, function(folder) steps.now(folder.list(told)) end)
		return steps.running
	end, find_one = function(name, told)
		local steps = results.steps()
		reached(steps, told, function(folder) steps.now(folder.find_one(name, told)) end)
		return steps.running
	end }
end
--: is_function(folder_below, { folders.Folder, List(String) }, { folders.Folder })

function M.new(tools, reach, root, list)
	--: is(tools, results.Tools); is(reach, reaching.Reach); is(root, looking.Root); is(list, Function({}, { List(Shared) }))
	return { folders = function()
		local out = {} --: is(out, List(note_files.Folder))
		-- "" for the shared folder itself, as a path in it begins with "/".
		for i, one in ipairs(list()) do out[i] = { path = #one.names > 0 and "/" .. table.concat(one.names, "/") or "", name = one.name, kind = one.kind, days = one.days } end
		return out
	end, roots = function()
		local out = {} --: is(out, List(looking.Root))
		for i, one in ipairs(list()) do
			local at = root.at
			for _, name in ipairs(one.names) do at = thing.in_folder(reach, at, name) end
			out[i] = { at = at, name = one.name, folder = folder_below(root.folder, one.names), path = one.path }
		end
		return out
	end, path_of = function(at)
		if at:sub(1, #root.at) ~= root.at then return nil end
		local names, rest = {}, at:sub(#root.at + 1) --: is(names, List(String)); is(rest, String)
		while rest ~= "" do
			local name, more = rest:match("^/list/([^/#]+)(.*)$")
			if not name or not more then return nil end
			names[#names + 1], rest = percent.decoded(name), more
		end
		return "/" .. table.concat(names, "/")
	end, read = function(folder, paths, told)
		local names = {} --: is(names, List(String))
		for part in folder.path:gmatch("[^/]+") do names[#names + 1] = part end
		return in_folder.read(tools, folder_below(root.folder, names), paths, told)
	end }
end
--: is_function(M.new, { results.Tools, reaching.Reach, looking.Root, Function({}, { List(Shared) }) }, { Places })

return M
