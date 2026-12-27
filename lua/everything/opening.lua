-- An Opener for the files on this computer.
--
--   opening({ at, place, kind, home, tools, formats }) -> an Opener. place(address, told): the folder on another machine (folders.remote's open). at(path) -> a folder.Folder. kind(path) -> "file", "dir" or nil, as in linux.files. home: the path of the home folder
--     formats: files.inside's Formats, in the order in which they're tried
--
-- Every address inside an archive leads through open_inside, so the listings of the last KEPT archives are kept, by the version of the file on disk.
local files = require("files.file")
local folders = require("folders.folder")
local insides = require("files.inside")
local opener = require("everything.opener")
local results = require("results")

--: Options = { place = Function({ String, results.Told(folders.Folder) }, { results.Running }), at = Function({ String }, { folders.Folder }), kind = Function({ String }, { Optional(String) }), home = String, tools = results.Tools, formats = List(insides.Format) }
--: Kept = { told_by = String, folder = folders.Folder }

local KEPT = 8
-- How many times a single content can be packed again, as in "a.tar.gz.xz".
local DEEPEST = 8

-- The same content, but nothing can be changed, so the Formats offer no changes either (docs/archives.md).
local function read_only(file)
	--: is(file, files.File)
	local own = { is_same_as = file.is_same_as, size_bytes = file.size_bytes, changed_at_unix_seconds = file.changed_at_unix_seconds, version = file.version, is_program = file.is_program, unpacks_before_bytes = file.unpacks_before_bytes,
		loses_if_changed = file.loses_if_changed, read = file.read, read_part = file.read_part, list_properties = file.list_properties } --: is(own, files.File)
	return own
end
--: is_function(read_only, { files.File }, { files.File })

local function opening(o)
	--: is(o, Options)
	local function path_of(given)
		--: is(given, String)
		local path = given:match("^%s*(.-)%s*$") or ""
		if path == "~" or path:sub(1, 2) == "~/" then path = o.home .. path:sub(2) end
		if #path > 1 then path = path:gsub("/+$", "") end
		if path:sub(1, 1) ~= "/" then return nil, "A path must start with “/” or “~/”." end
		return path, nil
	end
	--: is_function(path_of, { String }, { Optional(String), Optional(String) })

	local kept, order = {}, {} --: is(kept, Map(String, Kept)); is(order, List(String))
	local function keep(key, told_by, folder)
		--: is(key, String); is(told_by, String); is(folder, folders.Folder)
		for i, one in ipairs(order) do if one == key then table.remove(order, i) break end end
		order[#order + 1], kept[key] = key, { told_by = told_by, folder = folder }
		if #order > KEPT then kept[table.remove(order, 1) or ""] = nil end
	end

	-- The folder in a file, through contents that are only packed, such as the gzip around a tar.
	local function look(steps, file, name, depth, fail, next_)
		--: is(steps, results.Steps); is(file, files.File); is(name, String); is(depth, Number)
		--: is(fail, Function({ results.Trouble }, {})); is(next_, Function({ folders.Folder }, {}))
		steps.now(insides.find_formats(o.formats, file, function(found)
			if found.is == "failed" then return fail(results.failed("Can't open “" .. name .. "”: " .. found.why)) end
			if found.is ~= "done" then return fail(found) end
			local format = found.value[1]
			if not format then return fail(results.failed("Can't open “" .. name .. (depth > 0 and "”: it contains no supported archive." or "”: not a supported archive."))) end
			steps.now(format.look_inside(read_only(file), function(looked)
				if looked.is ~= "done" then return fail(results.failed("Can't open “" .. name .. "” (" .. format.name .. "): " .. results.why(looked))) end
				local inside = looked.value
				if inside.is == "folder" then return next_(inside.folder) end
				if inside.is ~= "one content" then return fail(results.failed("Can't open “" .. name .. "”: it contains no folders.")) end
				if depth >= DEEPEST then return fail(results.failed("Can't open “" .. name .. "”: too many nested archives.")) end
				look(steps, inside.file, name, depth + 1, fail, next_)
			end))
		end))
	end
	--: is_function(look, { results.Steps, files.File, String, Number, Function({ results.Trouble }, {}), Function({ folders.Folder }, {}) }, {})

	-- The file at a path inside a folder of an archive.
	local function find_file(steps, folder, path, fail, next_)
		--: is(steps, results.Steps); is(folder, folders.Folder); is(path, String)
		--: is(fail, Function({ results.Trouble }, {})); is(next_, Function({ files.File }, {}))
		local names = {} --: is(names, List(String))
		for name in path:gmatch("[^/]+") do names[#names + 1] = name end
		local function go_on(from, i)
			--: is(from, folders.Folder); is(i, Number)
			local name = names[i]
			if not name then return fail(results.failed("“" .. path .. "” isn't a file.")) end
			steps.now(folders.find(from, name, function(found)
				if found.is ~= "done" then return fail(found) end
				local entry = found.value
				if entry.is == "folder" then return go_on(entry, i + 1) end
				if entry.is ~= "file" or names[i + 1] then return fail(results.failed("“" .. path .. "” isn't a file.")) end
				next_(entry.file)
			end))
		end
		--: is_function(go_on, { folders.Folder, Number }, {})
		go_on(folder, 1)
	end
	--: is_function(find_file, { results.Steps, folders.Folder, String, Function({ results.Trouble }, {}), Function({ files.File }, {}) }, {})

	return { open_folder = function(where, told)
		local path, why = path_of(where.path)
		if not path then return results.later(o.tools, told, results.failed(why or "")) end
		local kind = o.kind(path)
		if not kind then return results.later(o.tools, told, results.failed(path .. " doesn't exist.")) end
		if kind ~= "dir" then return results.later(o.tools, told, results.failed("“" .. path .. "” isn't a folder.")) end
		return results.later(o.tools, told, results.done(o.at(path)))
	end, open_place = function(where, told) return o.place(where.address, told) end, open_inside = function(where, told)
		local path, why = path_of(where.path)
		local parent, name = (path or ""):match("^(.*)/([^/]+)$")
		if not path or not parent or not name then return results.later(o.tools, told, results.failed(why or "“" .. where.path .. "” isn't a file.")) end
		local steps = results.steps()
		steps.now(folders.find(o.at(parent == "" and "/" or parent), name, function(found)
			if found.is ~= "done" then return told(found) end
			local entry = found.value
			if entry.is ~= "file" then return told(results.failed("“" .. path .. "” isn't a file.")) end
			local told_by = entry.told_by
			-- at: how many of `within` the folder is in. key: of that one.
			local function go_on(folder, at, key)
				--: is(folder, folders.Folder); is(at, Number); is(key, String)
				local inner = where.within[at + 1]
				if not inner then return told(results.done(folder)) end
				local own = key .. "\0" .. inner
				local known = kept[own]
				if known and known.told_by == told_by and told_by ~= "" then return go_on(known.folder, at + 1, own) end
				find_file(steps, folder, inner, told, function(file)
					look(steps, file, inner:match("[^/]*$") or inner, 0, told, function(inside)
						keep(own, told_by, inside)
						go_on(inside, at + 1, own)
					end)
				end)
			end
			--: is_function(go_on, { folders.Folder, Number, String }, {})
			local known = kept[path]
			if known and known.told_by == told_by and told_by ~= "" then return go_on(known.folder, 0, path) end
			look(steps, entry.file, name, 0, told, function(inside)
				keep(path, told_by, inside)
				go_on(inside, 0, path)
			end)
		end))
		return steps.running
	end }
end
--: is_function(opening, { Options }, { opener.Opener })

return opening
