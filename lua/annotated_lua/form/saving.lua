-- Saves the texts of many files, all or none. While they are written, one file has the old and the new text of each, so that what was stopped in between is finished later.
--
-- saving(disk) -> M. It has types, unlike the files around it, so that the checker notices when the disk's functions change.
-- M.save_all(all) -> whether the new texts are saved, or why not. If one can't be written, the files are as they were
-- M.finish_saving() -> how many files a save that was stopped has left to be finished, which are finished then, or nil if there was none; or nil and why it can't be finished
local file_system = require("files.file_system")

-- content_before, content_after: Of the file before and after.
--: SavedFile = { saved_path = String, content_before = String, content_after = String }
-- For each file it has "<bytes of the old text> <bytes of the new one> <path>", a line end and both texts.
local UNFINISHED = ".change-unfinished"

return function(disk)
	--: is(disk, file_system.FileSystem)
	--: returns({ save_all = Function({ List(SavedFile) }, { Boolean, Optional(String) }), finish_saving = Function({}, { Optional(Number), Optional(String) }) })
	local function write(path, text)
		--: is(path, String); is(text, String)
		--: returns(Optional(Boolean), Optional(String))
		local status = disk.status(path)
		local is_written, why = disk.replace_file_without_sync(path, text)
		if not is_written or not status then return is_written, why end
		return disk.set_permissions(path, status.permission_bits)
	end
	local function write_all(all)
		--: is(all, List(SavedFile))
		--: returns(Boolean, Optional(String))
		for index, one in ipairs(all) do
			local is_written, why = write(one.saved_path, one.content_after)
			if not is_written then
				local problem = one.saved_path .. ": " .. tostring(why)
				for before = 1, index do
					local earlier = assert(all[before])
					local is_back, cause = write(earlier.saved_path, earlier.content_before)
					if not is_back and before < index then
						return false, problem .. "\n" .. earlier.saved_path .. " isn't as it was: " .. tostring(cause) .. ". " .. UNFINISHED .. " has its old text"
					end
				end
				disk.remove_file_or_link(UNFINISHED)
				return false, problem
			end
		end
		disk.remove_file_or_link(UNFINISHED)
		return true, nil
	end

	local function save(all)
		--: is(all, List(SavedFile))
		--: returns(Boolean, Optional(String))
		local parts = {}
		for index, one in ipairs(all) do parts[index] = ("%d %d %s\n"):format(#one.content_before, #one.content_after, one.saved_path) .. one.content_before .. one.content_after end
		local is_written, why = disk.replace_file(UNFINISHED, table.concat(parts))
		if not is_written then return false, why end
		return write_all(all)
	end
	local function finish()
		--: returns(Optional(Number), Optional(String))
		if not disk.status(UNFINISHED) then return nil, nil end
		local text, cause = disk.read_file(UNFINISHED)
		if not text then return nil, cause end
		local at, all = 1, {} --: is(all, List(SavedFile))
		while at <= #text do
			local _, head_end, old_size, new_size, path = text:find("^(%d+) (%d+) ([^\n]*)\n", at)
			if not head_end or not old_size or not new_size or not path then return nil, UNFINISHED .. " can't be read" end
			local middle = head_end + 1 + assert(tonumber(old_size))
			at = middle + assert(tonumber(new_size))
			all[#all + 1] = { saved_path = path, content_before = text:sub(head_end + 1, middle - 1), content_after = text:sub(middle, at - 1) }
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
