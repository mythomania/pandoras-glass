-- Saves the texts of many files, all or none. Files can be new or removed, so that a move is saved like any other change. While they are written, one file has the old and the new
-- text of each, so that what was stopped in between is finished later.
--
-- saving(disk) -> M. It has types, unlike the files around it, so that the checker notices when the disk's functions change.
-- M.save_all(all) -> whether the new texts are saved, or why not. If one can't be written, the files are as they were
-- M.finish_saving() -> how many files a save that was stopped has left to be finished, which are finished then, or nil if there was none; or nil and why it can't be finished
local file_system = require("files.file_system")

-- content_before, content_after: Of the file before and after; nil where there is no file.
-- new_permission_bits: Of the file afterwards, if not those that it has now: for a file that was moved here.
--: SavedFile = { saved_path = String, content_before = Optional(String), content_after = Optional(String), new_permission_bits = Optional(Number) }
-- For each file it has "<bytes of the old text> <bytes of the new one> <permission bits> <path>", a line end and both texts. "-" stands for what there isn't.
local UNFINISHED = ".change-unfinished"

return function(disk)
	--: is(disk, file_system.FileSystem)
	--: returns({ save_all = Function({ List(SavedFile) }, { Boolean, Optional(String) }), finish_saving = Function({}, { Optional(Number), Optional(String) }) })
	-- Removes a file, and the folders that are empty then.
	local function remove(path)
		--: is(path, String)
		--: returns(Optional(Boolean), Optional(String))
		if not disk.status(path) then return true, nil end
		local is_removed, why = disk.remove_file_or_link(path)
		if why then return is_removed, why end
		local folder = path:match("^(.*)/[^/]*$")
		while folder and disk.remove_empty_directory(folder) do folder = folder:match("^(.*)/[^/]*$") end
		return true, nil
	end
	local function write(path, text, permission_bits)
		--: is(path, String); is(text, String); is(permission_bits, Optional(Number))
		--: returns(Optional(Boolean), Optional(String))
		local folder = ""
		for part in path:gmatch("([^/]*)/") do
			folder = folder .. part
			if folder ~= "" and not disk.status(folder) then
				local is_made, why = disk.create_directory(folder)
				if not is_made then return is_made, why end
			end
			folder = folder .. "/"
		end
		local status = disk.status(path)
		local is_written, why = disk.replace_file_without_sync(path, text)
		local bits = permission_bits or status and status.permission_bits
		if not is_written or not bits then return is_written, why end
		return disk.set_permissions(path, bits)
	end
	-- Gives each file its new text, or its old one. Removals come first, as a folder can take the place of a file and the other way around. Gives the first file that fails
	-- and why: with the new texts it stops there, with the old ones it goes on with the others.
	local function put(all, is_new)
		--: is(all, List(SavedFile)); is(is_new, Boolean)
		--: returns(Optional(String), Optional(String))
		local failed, cause = nil, nil --: is(failed, Optional(String)); is(cause, Optional(String))
		for _, one in ipairs(all) do
			local text = one.content_before
			if is_new then text = one.content_after end
			if not text then
				local is_removed, why = remove(one.saved_path)
				if not is_removed and not failed then failed, cause = one.saved_path, tostring(why) end
				if failed and is_new then return failed, cause end
			end
		end
		for _, one in ipairs(all) do
			local text = one.content_before
			if is_new then text = one.content_after end
			if text then
				local is_written, why = write(one.saved_path, text, one.new_permission_bits)
				if not is_written and not failed then failed, cause = one.saved_path, tostring(why) end
				if failed and is_new then return failed, cause end
			end
		end
		return failed, cause
	end
	local function write_all(all)
		--: is(all, List(SavedFile))
		--: returns(Boolean, Optional(String))
		local failed, why = put(all, true)
		if not failed then
			disk.remove_file_or_link(UNFINISHED)
			return true, nil
		end
		local problem = failed .. ": " .. tostring(why)
		local not_back, cause = put(all, false)
		-- The file that couldn't be written may well still not be writable, and is as it was.
		if not_back and not_back ~= failed then
			return false, problem .. "\n" .. not_back .. " isn't as it was: " .. tostring(cause) .. ". " .. UNFINISHED .. " has its old text"
		end
		disk.remove_file_or_link(UNFINISHED)
		return false, problem
	end

	local function save(all)
		--: is(all, List(SavedFile))
		--: returns(Boolean, Optional(String))
		local parts = {} --: is(parts, List(String))
		for index, one in ipairs(all) do
			local before, after = one.content_before, one.content_after
			local bits = one.new_permission_bits
			parts[index] = ("%s %s %s %s\n"):format(before and tostring(#before) or "-", after and tostring(#after) or "-", bits and tostring(bits) or "-", one.saved_path) .. (before or "") .. (after or "")
		end
		local is_written, why = disk.replace_file(UNFINISHED, table.concat(parts))
		if not is_written then return false, why end
		return write_all(all)
	end
	local function finish()
		--: returns(Optional(Number), Optional(String))
		if not disk.status(UNFINISHED) then return nil, nil end
		local text, cause = disk.read_file(UNFINISHED)
		if not text then return nil, cause end
		local at, all = 1, {} --: is(at, Number); is(all, List(SavedFile))
		local function take(size)
			--: is(size, String)
			--: returns(Optional(String))
			if size == "-" then return nil end
			local from = at
			at = at + assert(tonumber(size))
			return text:sub(from, at - 1)
		end
		while at <= #text do
			local _, head_end, old_size, new_size, bits, path = text:find("^([%d-]+) ([%d-]+) ([%d-]+) ([^\n]*)\n", at)
			if not head_end or not old_size or not new_size or not bits or not path then return nil, UNFINISHED .. " can't be read" end
			at = head_end + 1
			local before = take(old_size)
			local after = take(new_size)
			all[#all + 1] = { saved_path = path, content_before = before, content_after = after, new_permission_bits = tonumber(bits) }
		end
		for _, one in ipairs(all) do
			local now = disk.read_file(one.saved_path)
			if now ~= one.content_before and now ~= one.content_after then
				return nil, "an earlier change was stopped while it was saved, and " .. one.saved_path .. " was changed since. " .. UNFINISHED .. " has the old and the new text of its files: remove it once they are right"
			end
		end
		local is_saved, why = write_all(all)
		if not is_saved then return nil, why end
		return #all, nil
	end
	return { save_all = save, finish_saving = finish }
end
