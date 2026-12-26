-- A folder on a disk of this computer.
--
--   folders({ c, memory, now_ms, wake, random }) -> at(path) -> a folder.Folder. c: the C library (c.libc); memory: bind.memory
--
-- Whoever has `at` can reach every file, so it's for the part of a program that decides who may reach what; the others get a Folder.
-- What is written goes into ".NAME.part-..." beside it first. If the program ends just then, that one stays. Another change in the moment between
-- looking and renaming isn't noticed. Contents go piece by piece, so that the program goes on meanwhile, but each piece is waited for, and so is
-- the disk at the end: a slow one, or one on a network that is gone, stops the program that long.
local files = require("linux.files")
local folders = require("folders.folder")
local hash = require("web.hash")
local libc = require("c.libc")
local memories = require("bind.memory")
local results = require("results")

--: Options = { c = libc.Library, memory = memories.Memory, now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Options, results.Tools)
--: local Running = results.Running
--: local Nothing = results.Nothing

-- Bytes that are read or written before anything else of the program has its turn.
local PIECE = 2 ^ 20

return function(options)
	--: is(options, Options)
	local disk, memory, random = files(options.c, options.memory), options.memory, options.random
	local M = {}

	-- Calls go() again and again, once each time that the program has its turn, until it tells something. Stopped, it calls give_up instead.
	local function piecewise(go, give_up)
		--: is(go, Function({}, { Boolean }))
		--: is(give_up, Function({}, {}))
		local is_stopped = false
		local function step()
			if is_stopped then return give_up() end
			if go() then options.wake(step, options.now_ms()) end
		end
		--: is_function(step, {}, {})
		options.wake(step, options.now_ms())
		return { stop = function() is_stopped = true end }
	end
	--: is_function(piecewise, { Function({}, { Boolean }), Function({}, {}) }, { Running })

	-- before: what the file was that this is to replace, or nil if there has to be none.
	local function write(full, name, content, before, told)
		--: is(full, String)
		--: is(name, String)
		--: is(content, String)
		--: is(before, Optional(files.Status))
		--: is(told, results.Told(folders.File))
		local part = full:sub(1, #full - #name) .. "." .. name:sub(1, 200) .. ".part-" .. hash.hex(random(8))
		local out, at = nil, 0
		--: is(out, Optional(files.File))
		local function close()
			if out then
				out:close()
				disk.remove(part)
			end
		end
		local function fail(why)
			--: is(why, Optional(String))
			close()
			told(results.failed(why or "it can't be written"))
			return false
		end
		--: is_function(fail, { Optional(String) }, { Boolean })
		return piecewise(function()
			if not out then
				if before and not M.is_still(full, before) then return fail(name .. " was changed since") end
				if not before and disk.status(full) then return fail("there is something called " .. name .. " already") end
				local made, why = disk.create(part)
				if not made then return fail(why) end
				out = made
				return true
			end
			if at < #content then
				local ok, why = out:write(memory.view(content:sub(at + 1, at + PIECE)))
				if not ok then return fail(why) end
				at = at + PIECE
				return true
			end
			local ok, why = out:sync()
			if not ok then return fail(why) end
			ok, why = disk.set_rights(part, before and before.rights or 420)
			if not ok then return fail(why) end
			if before then
				if not M.is_still(full, before) then return fail(name .. " was changed since") end
				ok, why = disk.rename(part, full)
			else ok, why = disk.add_name(part, full) end
			if not ok then
				if not before and disk.status(full) then why = "there is something called " .. name .. " already" end
				return fail(why)
			end
			close()
			local kept, trouble = disk.sync_dir(full:sub(1, #full - #name))
			local now = disk.status(full)
			if kept and now then told(results.done(M.file(full, name, now)))
			else told({ is = "unclear", why = trouble or name .. " was written, but isn't there" }) end
			return false
		end, function()
			close()
			told({ is = "stopped" })
		end)
	end
	--: is_function(write, { String, String, String, Optional(files.Status), results.Told(folders.File) }, { Running })

	function M.is_still(full, before)
		--: is(full, String)
		--: is(before, files.Status)
		local now = disk.status(full)
		return now ~= nil and now.kind == "file" and now.number == before.number and now.size == before.size and now.mtime == before.mtime and now.mtime_ns == before.mtime_ns
	end
	--: is_function(M.is_still, { String, files.Status }, { Boolean })

	-- does: true, or nil and why not
	local function at_once(does, told)
		--: is(does, Function({}, { Optional(Boolean), Optional(String) }))
		--: is(told, results.Told(Nothing))
		return piecewise(function()
			local ok, why = does()
			if ok then told(results.nothing) else told(results.failed(why or "it can't be done")) end
			return false
		end, function() told({ is = "stopped" }) end)
	end
	--: is_function(at_once, { Function({}, { Optional(Boolean), Optional(String) }), results.Told(Nothing) }, { Running })

	function M.file(full, name, status)
		--: is(full, String)
		--: is(name, String)
		--: is(status, files.Status)
		return { is = "file", name = name, size_bytes = status.size, changed_at_unix_seconds = status.mtime + status.mtime_ns / 1e9,
			read = function(told)
				local opened_file, parts = nil, {}
				--: is(opened_file, Optional(files.File)); is(parts, List(String))
				return piecewise(function()
					local from = opened_file
					if not from then
						local now = disk.status(full)
						-- What isn't a file any more could be a pipe, which never ends.
						if now and now.kind ~= "file" then
							told(results.failed(name .. " isn't a file any more"))
							return false
						end
						local opened, why = disk.open(full)
						if not opened then
							told(results.failed(why or "it can't be opened"))
							return false
						end
						opened_file = opened
						return true
					end
					local piece, why = from:read(PIECE)
					if piece and #piece == PIECE then
						parts[#parts + 1] = piece
						return true
					end
					from:close()
					if not piece then
						told(results.failed(why or "it can't be read"))
						return false
					end
					parts[#parts + 1] = piece
					told(results.done(table.concat(parts)))
					return false
				end, function()
					if opened_file then opened_file:close() end
					told({ is = "stopped" })
				end)
			end,
			replace = function(content, told) return write(full, name, content, status, told) end,
			remove = function(told)
				return at_once(function()
					if not M.is_still(full, status) then return nil, name .. " was changed since" end
					return disk.remove(full)
				end, told)
			end }
	end
	--: is_function(M.file, { String, String, files.Status }, { folders.File })

	function M.subfolder(full, name)
		--: is(full, String)
		--: is(name, String)
		local folder = M.at(full)
		return { is = "folder", name = name, list = folder.list, add_file = folder.add_file, add_folder = folder.add_folder, remove_if_empty = function(told)
			return at_once(function() return disk.remove_dir(full) end, told)
		end }
	end
	--: is_function(M.subfolder, { String, String }, { folders.Subfolder })

	function M.at(path)
		--: is(path, String)
		local below = path:sub(-1) == "/" and path or path .. "/"
		return {
			list = function(told)
				return piecewise(function()
					local found, why = disk.list(path)
					if not found then
						told(results.failed(why or "it can't be listed"))
						return false
					end
					local items = {}
					--: is(items, List(folders.Entry))
					for _, one in ipairs(found) do
						local full, name = below .. one.name, one.name
						-- nil: it was removed since.
						local status = disk.status(full)
						if status and status.kind == "file" then items[#items + 1] = M.file(full, name, status)
						elseif status and status.kind == "dir" then items[#items + 1] = M.subfolder(full, name)
						elseif status then
							items[#items + 1] = { is = "other", name = name, remove = function(gone) return at_once(function() return disk.remove(full) end, gone) end }
						end
					end
					told(results.part(items, nil))
					return false
				end, function() told({ is = "stopped" }) end)
			end,
			add_file = function(file, told)
				local problem = folders.problem_of_name(file.name)
				if problem then return results.later(options, told, results.failed(problem)) end
				return write(below .. file.name, file.name, file.content, nil, told)
			end,
			add_folder = function(name, told)
				local problem = folders.problem_of_name(name)
				if problem then return results.later(options, told, results.failed(problem)) end
				return piecewise(function()
					local ok, why = disk.make_dir(below .. name)
					if ok then told(results.done(M.subfolder(below .. name, name))) else told(results.failed(why or "it can't be made")) end
					return false
				end, function() told({ is = "stopped" }) end)
			end,
		}
	end
	--: is_function(M.at, { String }, { folders.Folder })

	return M.at
end
