-- An Opener for the files on this computer.
--
--   opening({ at, place, kind, home, tools, formats }) -> an Opener. place(address, told): the folder on another machine (folders.remote_folders's open). at(path) -> a folder.Folder. kind(path) -> "file", "dir" or nil, as in linux.files. home: the path of the home folder
--     formats: files.container_formats's Formats, in the order in which they're tried
--
-- Every address inside an archive leads through open_inside, so the listings of the last KEPT archives are kept, by the version of the file on disk.
local files = require("files.file")
local folders = require("folders.folder")
local insides = require("files.container_formats")
local opener = require("pdog.resource_opener")
local results = require("results")

--: Options = { place = Function({ String, results.ResultCallback(folders.Folder) }, { results.Operation }), at = Function({ String }, { folders.Folder }), kind = Function({ String }, { Optional(String) }), home = String, tools = results.EventLoop, formats = List(insides.ContainerFormat) }
--: is_data_type(Options)
--: Kept = { entity_tag = String, folder = folders.Folder }

local KEPT = 8
-- How many times a single content can be packed again, as in "a.tar.gz.xz".
local DEEPEST = 8

-- The same content, but nothing can be changed, so the Formats offer no changes either (docs/archives.md).
local function read_only(file)
	--: is(file, files.File)
	--: returns(files.File)
	local own = { is_same_as = file.is_same_as, size_bytes = file.size_bytes, changed_at_unix_seconds = file.changed_at_unix_seconds, version = file.version, is_program = file.is_program, unpacked_bytes_before_start = file.unpacked_bytes_before_start,
		data_losses_on_change = file.data_losses_on_change, read = file.read, read_part = file.read_part, list_properties = file.list_properties, list_conversion_data_losses = file.list_conversion_data_losses } --: is(own, files.File)
	return own
end

local function opening(o)
	--: is(o, Options)
	--: returns(opener.Opener)
	local function path_of(given)
		--: is(given, String)
		--: returns(Optional(String), Optional(String))
		local path = given:match("^%s*(.-)%s*$") or ""
		if path == "~" or path:sub(1, 2) == "~/" then path = o.home .. path:sub(2) end
		if #path > 1 then path = path:gsub("/+$", "") end
		if path:sub(1, 1) ~= "/" then return nil, "A path must start with “/” or “~/”." end
		return path, nil
	end

	local kept, order = {}, {} --: is(kept, Map(String, Kept)); is(order, List(String))
	local function keep(key, entity_tag, folder)
		--: is(key, String); is(entity_tag, String); is(folder, folders.Folder)
		--: returns()
		for i, one in ipairs(order) do if one == key then table.remove(order, i) break end end
		order[#order + 1], kept[key] = key, { entity_tag = entity_tag, folder = folder }
		if #order > KEPT then kept[table.remove(order, 1) or ""] = nil end
	end

	-- The folder in a file, through contents that are only packed, such as the gzip around a tar.
	local function look(steps, file, name, depth, fail, next_)
		--: is(steps, results.OperationSequence); is(file, files.File); is(name, String); is(depth, Number)
		--: is(fail, Function({ results.ErrorResult }, {})); is(next_, Function({ folders.Folder }, {}))
		--: returns()
		steps.set_current_operation(insides.find_formats(o.formats, file, function(found)
			if found.discriminator == "failed" then return fail(results.failed("Can't open “" .. name .. "”: " .. found.error_message)) end
			if found.discriminator ~= "done" then return fail(found) end
			local format = found.value[1]
			if not format then return fail(results.failed("Can't open “" .. name .. (depth > 0 and "”: it contains no supported archive." or "”: not a supported archive."))) end
			steps.set_current_operation(format.read_inner_content(read_only(file), function(looked)
				if looked.discriminator ~= "done" then return fail(results.failed("Can't open “" .. name .. "” (" .. format.name .. "): " .. results.error_message_from_result(looked))) end
				local inside = looked.value
				if inside.discriminator == "folder" then return next_(inside.folder) end
				if inside.discriminator ~= "one content" then return fail(results.failed("Can't open “" .. name .. "”: it contains no folders.")) end
				if depth >= DEEPEST then return fail(results.failed("Can't open “" .. name .. "”: too many nested archives.")) end
				look(steps, inside.file, name, depth + 1, fail, next_)
			end))
		end))
	end

	-- The file at a path inside a folder of an archive.
	local function find_file(steps, folder, path, fail, next_)
		--: is(steps, results.OperationSequence); is(folder, folders.Folder); is(path, String)
		--: is(fail, Function({ results.ErrorResult }, {})); is(next_, Function({ files.File }, {}))
		--: returns()
		local names = {} --: is(names, List(String))
		for name in path:gmatch("[^/]+") do names[#names + 1] = name end
		local function go_on(from, i)
			--: is(from, folders.Folder); is(i, Number)
			--: returns()
			local name = names[i]
			if not name then return fail(results.failed("“" .. path .. "” isn't a file.")) end
			steps.set_current_operation(folders.get_entry_by_name(from, name, function(found)
				if found.discriminator ~= "done" then return fail(found) end
				local entry = found.value
				if entry.discriminator == "folder" then return go_on(entry, i + 1) end
				if entry.discriminator ~= "file" or names[i + 1] then return fail(results.failed("“" .. path .. "” isn't a file.")) end
				next_(entry.file)
			end))
		end
		go_on(folder, 1)
	end

	return { open_folder = function(where, told)
		local path, why = path_of(where.path)
		if not path then return results.deliver_later(o.tools, told, results.failed(why or "")) end
		local kind = o.kind(path)
		if not kind then return results.deliver_later(o.tools, told, results.failed(path .. " doesn't exist.")) end
		if kind ~= "dir" then return results.deliver_later(o.tools, told, results.failed("“" .. path .. "” isn't a folder.")) end
		return results.deliver_later(o.tools, told, results.success(o.at(path)))
	end, open_place = function(where, told) return o.place(where.address, told) end, open_inside = function(where, told)
		local path, why = path_of(where.path)
		local parent, name = (path or ""):match("^(.*)/([^/]+)$")
		if not path or not parent or not name then return results.deliver_later(o.tools, told, results.failed(why or "“" .. where.path .. "” isn't a file.")) end
		local steps = results.create_operation_sequence()
		steps.set_current_operation(folders.get_entry_by_name(o.at(parent == "" and "/" or parent), name, function(found)
			if found.discriminator ~= "done" then return told(found) end
			local entry = found.value
			if entry.discriminator ~= "file" then return told(results.failed("“" .. path .. "” isn't a file.")) end
			local entity_tag = entry.entity_tag
			-- at: how many of `within` the folder is in. key: of that one.
			local function go_on(folder, at, key)
				--: is(folder, folders.Folder); is(at, Number); is(key, String)
				--: returns()
				local inner = where.within[at + 1]
				if not inner then return told(results.success(folder)) end
				local own = key .. "\0" .. inner
				local known = kept[own]
				if known and known.entity_tag == entity_tag and entity_tag ~= "" then return go_on(known.folder, at + 1, own) end
				find_file(steps, folder, inner, told, function(file)
					look(steps, file, inner:match("[^/]*$") or inner, 0, told, function(inside)
						keep(own, entity_tag, inside)
						go_on(inside, at + 1, own)
					end)
				end)
			end
			local known = kept[path]
			if known and known.entity_tag == entity_tag and entity_tag ~= "" then return go_on(known.folder, 0, path) end
			look(steps, entry.file, name, 0, told, function(inside)
				keep(path, entity_tag, inside)
				go_on(inside, 0, path)
			end)
		end))
		return steps.operation
	end }
end

return opening
