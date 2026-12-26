-- Folders on the disks of this computer.
--
--   folders({ c, memory, architecture, root, socket, now_ms, watch }) -> { at(path) -> a folder.Folder, close() }. As linux.system has them; watch: file of
--     linux.watching, or nil: then nobody hears of changes
--
-- Whoever has `at` can reach every file, so it's for the part of a program that decides who may reach what; the others get a Folder.
-- A process of its own waits for the disk (linux.disks), one for each `at`. What is written goes into ".NAME.part-..." beside it first. If the program ends just
-- then, that one stays. Another change in the moment between looking and renaming isn't noticed. What was sent to the disk can't be stopped any more, so a
-- change that waits for a disk that is gone is told once that is back. Only following changes waits for the disk itself, once, at its start.
-- A File that is renamed keeps its rights, a new one gets 0644, and links are never followed.
-- Properties are extended attributes, "user.NAME" to other programs (files.named_texts): texts of any bytes. Other programs keep them if they change the file in place, but
-- some lose them.
local apart_values = require("apart.values")
local disk_work = require("linux.disk_work")
local disks = require("linux.disks")
local files = require("files.file")
local folders = require("folders.folder")
local identities_of = require("files.identities")
local libc = require("c.libc")
local linux_files = require("linux.files")
local memories = require("bind.memory")
local named_texts = require("files.named_texts")
local property = require("finding.property")
local results = require("results")
local sockets = require("linux.sockets")
local watching = require("linux.watching")

--: Options = { c = libc.Library, memory = memories.Memory, architecture = String, root = String, socket = sockets.M, now_ms = Function({}, { Number }), watch = Optional(Function({ String, watching.Heard }, { Optional(Function({}, {})), Optional(String) })) }
--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Value = apart_values.Value
--: local Status = linux_files.Status
--: Known = { path = String, identity = String, status = Status }
--: Latest = { status = Status }

-- Bytes of one message.
local PIECE = 4 * 2 ^ 20
local LOOK_AGAIN_MS = 1000
local NONE = apart_values.NONE

return function(options)
	--: is(options, Options)
	local start = disks({ c = options.c, memory = options.memory, architecture = options.architecture, root = options.root, socket = options.socket, now_ms = options.now_ms })
	local open = {}
	--: is(open, List(disks.Disk))
	local tools = { now_ms = options.now_ms, wake = options.socket.wake } --: is(tools, results.Tools)
	-- Where each folder is that was given out, for what is moved into one.
	local places = weak_map() --: is(places, Map(folders.Folder, String))
	local known_files = weak_map() --: is(known_files, Map(files.File, Known))
	local known_places = weak_map() --: is(known_places, Map(folders.PlacedFile, String))
	local known_folders = weak_map() --: is(known_folders, Map(folders.Subfolder, String))
	local identities = identities_of.new()
	local function is_same(one, other)
		--: is(one, Optional(Known))
		--: is(other, Optional(Known))
		if not one or not other then return false end
		if one.identity == other.identity then return true end
		-- Only then the number is of use: a disk gives it to the next file once one is gone.
		return (one.status.places > 1 or other.status.places > 1) and one.status.number == other.status.number and one.status.device == other.status.device
	end
	--: is_function(is_same, { Optional(Known), Optional(Known) }, { Boolean })

	local function on(disk, outermost)
		--: is(disk, disks.Disk)
		--: is(outermost, String)
		local M = {}

		local function ask(name, given, is_change, fail, next_)
			--: is(name, String)
			--: is(given, List(Value))
			--: is(is_change, Boolean)
			--: is(fail, Function({ results.Trouble }, {}))
			--: is(next_, Function({ List(Value) }, {}))
			disk.ask(name, given, function(values, why)
				if values then return next_(values) end
				if why then return fail(results.failed(why or "")) end
				local ended = "the process that works with the disk has ended"
				if is_change then fail({ is = "unclear", why = ended }) else fail({ is = "not now", why = ended, again_in_ms = nil }) end
			end)
		end
		--: is_function(ask, { String, List(Value), Boolean, Function({ results.Trouble }, {}), Function({ List(Value) }, {}) }, {})

		-- What only looks can be stopped at any time, as nobody has to know how it ended.
		local function looking(begin, told)
			--: is(begin, Function({ results.Told(T) }, {}))
			--: is(told, results.Told(T))
			local is_over = false
			local function tell(result)
				if is_over then return end
				is_over = true
				told(result)
			end
			--: is(tell, results.Told(T))
			begin(tell)
			return { stop = function() results.later(tools, tell, { is = "stopped" }) end }
		end
		--: is_function(looking, { Function({ results.Told(T) }, {}), results.Told(T) }, { Running })

		local function status_value(status)
			--: is(status, Optional(Status))
			return status and disk_work.to_value(status) or NONE
		end
		--: is_function(status_value, { Optional(Status) }, { Value })

		-- before: what the file has to be; nil: whatever it is
		local function read(full, before, from, count, told)
			--: is(full, String)
			--: is(before, Optional(Status))
			--: is(from, Number)
			--: is(count, Optional(Number))
			--: is(told, results.Told(String))
			local steps, parts, at, last = results.steps_with_progress(), {}, 0, before
			--: is(parts, List(String)); is(last, Optional(Status))
			if count and count <= 0 then return results.later(tools, told, results.done("")) end
			local running = looking(function(tell)
				local function go_on()
					local size = math.min(PIECE, count and count - at or PIECE)
					if size <= 0 or steps.is_stopped() then return tell(results.done(table.concat(parts))) end
					ask("read", { full, status_value(last), from + at, size }, false, tell, function(values)
						local bytes, now = values[1], disk_work.to_status(values[2])
						local piece = type(bytes) == "string" and bytes or ""
						parts[#parts + 1], at, last = piece, at + #piece, now
						local problem = files.problem_of_size(at)
						if problem then return tell(results.failed(problem)) end
						steps.tell_progress({ done = at, total = count or now and now.size - from or nil, unit = "bytes" })
						if #piece < size then return tell(results.done(table.concat(parts))) end
						go_on()
					end)
				end
				--: is_function(go_on, {}, {})
				go_on()
			end, told)
			return { stop = function()
				steps.running.stop()
				running.stop()
			end, follow_progress = steps.running.follow_progress }
		end
		--: is_function(read, { String, Optional(Status), Number, Optional(Number), results.Told(String) }, { Running })

		local function change(name, given, told)
			--: is(name, String)
			--: is(given, List(Value))
			--: is(told, results.Told(Nothing))
			ask(name, given, true, told, function() told(results.nothing) end)
			return { stop = function() end }
		end
		--: is_function(change, { String, List(Value), results.Told(Nothing) }, { Running })

		-- before: what it's to replace, or nil if there has to be nothing. make: of what is there then.
		local function begin(full, name, before, make, fail, next_)
			--: is(full, String)
			--: is(name, String)
			--: is(before, Optional(Status))
			--: is(fail, Function({ results.Trouble }, {}))
			--: is(make, Function({ Status }, { T }))
			--: is(next_, Function({ results.Writing(T) }, {}))
			local function begun(now)
				--: is(now, List(Value))
				local there = disk_work.to_status(now[1])
				if before and (not there or there.kind ~= "file" or there.number ~= before.number or there.size ~= before.size or there.mtime ~= before.mtime or there.mtime_ns ~= before.mtime_ns) then return fail(results.failed(name .. " was changed since")) end
				if not before and there then return fail(results.failed("there is something called " .. name .. " already")) end
				ask("begin", { full }, false, fail, function(values)
					local part, is_open = values[1], true
					if type(part) ~= "string" then return fail(results.failed("it can't be written")) end
					disk.hold()
					local function let_go()
						if is_open then disk.let_go() end
						is_open = false
					end
					next_({ write = function(piece, told)
						local at = 0
						local steps = results.steps()
						local function go_on()
							if steps.is_stopped() then return told({ is = "stopped" }) end
							if at >= #piece and at > 0 then return told(results.nothing) end
							local some = piece:sub(at + 1, at + PIECE)
							at = at + math.max(1, #some)
							ask("write", { part, some }, false, told, go_on)
						end
						--: is_function(go_on, {}, {})
						go_on()
						return steps.running
					end, finish = function(told)
						ask("finish", { part, full, status_value(before) }, true, function(trouble)
							let_go()
							told(trouble)
						end, function(done)
							let_go()
							local status = disk_work.to_status(done[1])
							if status then told(results.done(make(status))) end
						end)
						return { stop = function() end }
					end, give_up = function(told)
						ask("give_up", { part }, false, function()
							let_go()
							told(results.nothing)
						end, function()
							let_go()
							told(results.nothing)
						end)
						return { stop = function() end }
					end })
				end)
			end
			-- So that nobody writes for hours what can't stay. What counts is looked at again at the end.
			ask("status", { full }, false, fail, begun)
		end
		--: is_function(begin, { String, String, Optional(Status), Function({ Status }, { T }), Function({ results.Trouble }, {}), Function({ results.Writing(T) }, {}) }, {})

		local function beginning(full, name, before, make)
			--: is(full, String)
			--: is(name, String)
			--: is(before, Optional(Status))
			--: is(make, Function({ Status }, { T }))
			return function(told)
				begin(full, name, before, make, told, function(writing) told(results.done(writing)) end)
				return { stop = function() end }
			end
		end
		--: is_function(beginning, { String, String, Optional(Status), Function({ Status }, { T }) }, { Function({ results.Told(results.Writing(T)) }, { Running }) })

		-- fail for what can't be a name, and later.
		local function checked(name, told, next_)
			--: is(name, String)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(next_, Function({}, { Running }))
			local problem = folders.problem_of_name(name)
			if not problem then return next_() end
			local why = results.failed(problem)
			tools.wake(function() told(why) end, tools.now_ms())
			return { stop = function() end }
		end
		--: is_function(checked, { String, Function({ results.Trouble }, {}), Function({}, { Running }) }, { Running })

		-- before: nil for a folder
		local function rename(full, before, to, told, next_)
			--: is(full, String)
			--: is(before, Optional(Status))
			--: is(to, String)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(next_, Function({ Status }, {}))
			ask("rename", { full, status_value(before), to }, true, told, function(values)
				local status = disk_work.to_status(values[1])
				if full ~= to then identities.renamed(full, to) end
				if status then next_(status) end
			end)
			return { stop = function() end }
		end
		--: is_function(rename, { String, Optional(Status), String, Function({ results.Trouble }, {}), Function({ Status }, {}) }, { Running })
		local function move(full, before, place, told, next_)
			--: is(full, String)
			--: is(before, Optional(Status))
			--: is(place, folders.NewPlace)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(next_, Function({ String, Status }, {}))
			return checked(place.name, told, function()
				local below = places[place.folder]
				if not below then
					tools.wake(function() told(results.failed("that folder isn't on a disk of this computer")) end, tools.now_ms())
					return { stop = function() end }
				end
				local to = below .. place.name
				return rename(full, before, to, told, function(status) next_(to, status) end)
			end)
		end
		--: is_function(move, { String, Optional(Status), folders.NewPlace, Function({ results.Trouble }, {}), Function({ String, Status }, {}) }, { Running })

		-- latest: what the PlacedFile goes by, which has to know what was made of its file here.
		function M.file(full, name, status, latest)
			--: is(full, String)
			--: is(name, String)
			--: is(status, Status)
			--: is(latest, Latest)
			local function changed(now)
				latest.status = now
				return M.file(full, name, now, latest)
			end
			--: is_function(changed, { Status }, { files.File })
			local known = { path = full, identity = identities.of(full), status = status } --: is(known, Known)
			local own = { is_same_as = function(other) return is_same(known, known_files[other]) end, size_bytes = status.size, changed_at_unix_seconds = status.mtime + status.mtime_ns / 1e9, version = ("%.0f %.0f.%09.0f"):format(status.number, status.ctime, status.ctime_ns), is_program = status.rights % 128 >= 64,
				unpacks_before_bytes = nil, loses_if_changed = {},
				read = function(told) return read(full, nil, 0, nil, told) end,
				read_part = function(range, told) return read(full, status, range.from_byte, range.count_bytes, told) end,
				set_is_program = function(whether, told)
					ask("set_is_program", { full, status_value(status), whether }, true, told, function(values)
						local now = disk_work.to_status(values[1])
						if now then told(results.done(changed(now))) end
					end)
					return { stop = function() end }
				end } --: is(own, files.File)
			own.list_properties = function(told)
				return looking(function(tell)
					ask("properties", { full, status_value(status) }, false, tell, function(values)
						local found, properties = values[1], {}
						--: is(properties, List(property.Property))
						for _, one in ipairs(type(found) == "table" and found.kind == "items" and found.items or {}) do
							local own_name, text = nil, nil
							--: is(own_name, Optional(Value)); is(text, Optional(Value))
							if type(one) ~= "table" then own_name = nil
							elseif one.kind == "fields" then own_name, text = one.fields.name, one.fields.text
							else own_name = nil end
							if type(own_name) == "string" and type(text) == "string" then properties[#properties + 1] = named_texts.read({ name = own_name, text = text }) end
						end
						tell(results.done(properties))
					end)
				end, told)
			end
			local function changing(how) return function(this_property, told)
				local _, why = named_texts.write(this_property)
				-- What it can't have it doesn't have.
				if why or this_property.is ~= "text" then return results.later(tools, told, how == "remove" and results.nothing or results.failed(why or "")) end
				return change("change_properties", { full, status_value(status), how, this_property.name, this_property.text }, told)
			end end
			--: is_function(changing, { String }, { Function({ property.Property, results.Told(Nothing) }, { Running }) })
			own.set_property, own.add_another_property, own.remove_property = changing("set"), changing("add another"), changing("remove")
			if status.places <= 1 then
				own.delete_everywhere = function(told)
					ask("delete", { full, status_value(status) }, true, told, function()
						identities.removed(full)
						told(results.nothing)
					end)
					return { stop = function() end }
				end
				local begin_again = beginning(full, name, status, changed)
				own.replace, own.replace_in_pieces = function(content, told) return files.write_whole(begin_again, content, PIECE, told) end, function(_, told) return begin_again(told) end
			end
			known_files[own] = known
			return own
		end
		--: is_function(M.file, { String, String, Status, Latest }, { files.File })

		function M.placed(full, name, status)
			--: is(full, String)
			--: is(name, String)
			--: is(status, Status)
			local latest = { status = status } --: is(latest, Latest)
			local beside, file = full:sub(1, #full - #name), M.file(full, name, status, latest)
			local make_separate = nil
			--: is(make_separate, Optional(Function({ results.Told(folders.PlacedFile) }, { Running })))
			if status.places > 1 then
				make_separate = function(told) return files.write_content(file, beginning(full, name, status, function(now)
					--: is(now, Status)
					return M.placed(full, name, now)
				end), told) end
			end
			local own = { is = "file", name = name, file = file, count_places = status.places, make_separate = make_separate,
				is_same_place = function(other) return known_places[other] == full end,
				remove = function(told)
					ask("remove", { full, status_value(latest.status) }, true, told, function()
						identities.removed(full)
						told(results.nothing)
					end)
					return { stop = function() end }
				end,
				rename = function(to, told)
					return checked(to, told, function() return rename(full, latest.status, beside .. to, told, function(now) told(results.done(M.placed(beside .. to, to, now))) end) end)
				end,
				move_to = function(place, told) return move(full, latest.status, place, told, function(to, now) told(results.done(M.placed(to, place.name, now))) end) end } --: is(own, folders.PlacedFile)
			known_places[own] = full
			return own
		end
		--: is_function(M.placed, { String, String, Status }, { folders.PlacedFile })

		function M.subfolder(full, name)
			--: is(full, String)
			--: is(name, String)
			local beside = full:sub(1, #full - #name)
			local identity = identities.of(full)
			local own = folders.subfolder(name, M.folder(full), { is_same_as = function(other) return known_folders[other] == identity end, is_same_place = function(other) return places[other] == full .. "/" end,
				remove_if_empty = function(told)
					ask("remove_folder", { full }, true, told, function()
						identities.removed(full)
						told(results.nothing)
					end)
					return { stop = function() end }
				end,
				rename = function(to, told)
					return checked(to, told, function() return rename(full, nil, beside .. to, told, function() told(results.done(M.subfolder(beside .. to, to))) end) end)
				end,
				move_to = function(place, told) return move(full, nil, place, told, function(to) told(results.done(M.subfolder(to, place.name))) end) end })
			known_folders[own] = identity
			places[own] = full .. "/"
			return own
		end
		--: is_function(M.subfolder, { String, String }, { folders.Subfolder })

		local function removable(full)
			--: is(full, String)
			return function(told) return change("remove", { full, NONE }, told) end
		end
		--: is_function(removable, { String }, { Function({ results.Told(Nothing) }, { Running }) })

		local function follow(path)
			--: is(path, String)
			local watch = options.watch
			if not watch then return nil end
			return function(follower)
				local steady, stop, is_over, is_first = results.steady(follower), nil, false, true
				--: is(stop, Optional(Function({}, {})))
				local function begin_again()
					if is_over then return end
					local own, why = watch(path, function(what, name)
						if is_over then return end
						if what == "gone" or what == "went" and name == "" then
							if stop then stop() end
							steady.interrupted("the folder is gone")
							return tools.wake(begin_again, tools.now_ms() + LOOK_AGAIN_MS)
						elseif what == "lost" then
							steady.interrupted("too much changed at once")
							return steady.started({ can_have_missed_some = true })
						end
						-- Not what is being written, which gets another name once it's there; nor the folder itself.
						if name ~= "" and not name:find("^%..*%.part%-%x+$") then steady.heard(name) end
					end)
					if not own then
						steady.interrupted(why or "nobody says what changes")
						return tools.wake(begin_again, tools.now_ms() + LOOK_AGAIN_MS)
					end
					stop = own
					steady.started({ can_have_missed_some = not is_first })
					is_first = false
				end
				--: is_function(begin_again, {}, {})
				tools.wake(begin_again, tools.now_ms())
				return { stop = function()
					is_over = true
					tools.wake(begin_again, nil)
					local own = stop
					if own then own() end
				end }
			end
		end
		--: is_function(follow, { String }, { Optional(Function({ results.Follower(String) }, { Running })) })

		function M.folder(path)
			--: is(path, String)
			local below = path:sub(-1) == "/" and path or path .. "/"
			local function adding(name)
				--: is(name, String)
				return beginning(below .. name, name, nil, function(now)
					--: is(now, Status)
					return M.placed(below .. name, name, now)
				end)
			end
			--: is_function(adding, { String }, { Function({ results.Told(folders.NewFileWriting) }, { Running }) })
			local function entry(one)
				--: is(one, Value)
				local status = disk_work.to_status(one)
				local name, leads_to = nil, nil
				--: is(name, Optional(Value)); is(leads_to, Optional(Value))
				if type(one) ~= "table" then name = nil
				elseif one.kind == "fields" then name, leads_to = one.fields.name, one.fields.leads_to
				else name = nil end
				if not status or type(name) ~= "string" then return nil end
				local full = below .. name
				if status.kind == "file" then return M.placed(full, name, status) end
				if status.kind == "dir" then return M.subfolder(full, name) end
				if status.kind == "link" then return { is = "link", name = name, leads_to = type(leads_to) == "string" and leads_to or "", remove = removable(full) } end
				return { is = "other", name = name, remove = removable(full) }
			end
			--: is_function(entry, { Value }, { Optional(folders.Entry) })
			local own = {
				find_one = function(name, told)
					if folders.problem_of_name(name) then return results.later(tools, told, results.done(nil)) end
					return looking(function(tell)
						ask("find_one", { path, name }, false, tell, function(values) tell(results.done(entry(values[1] or NONE))) end)
					end, told)
				end,
				list = function(told)
					return looking(function(tell)
						ask("list", { path }, false, tell, function(values)
							local found, items = values[1], {}
							--: is(items, List(folders.Entry))
							for _, one in ipairs(type(found) == "table" and found.kind == "items" and found.items or {}) do
								local read = entry(one)
								if read then items[#items + 1] = read end
							end
							tell(results.part(items, nil))
						end)
					end, told)
				end,
				add_file = function(file, told) return checked(file.name, told, function() return files.write_whole(adding(file.name), file.content, PIECE, told) end) end,
				add_file_in_pieces = function(file, told) return checked(file.name, told, function() return adding(file.name)(told) end) end,
				add_same_file = function(placed, told)
					return checked(placed.name, told, function()
						local known, full = known_files[placed.file], below .. placed.name
						if not known then return results.later(tools, told, results.failed("that file isn't on a disk of this computer")) end
						ask("add_name", { known.path, status_value(known.status), full }, true, told, function(values)
							local now = disk_work.to_status(values[1])
							if now then told(results.done(M.placed(full, placed.name, now))) end
						end)
						return { stop = function() end }
					end)
				end,
				add_folder = function(name, told)
					return checked(name, told, function()
						ask("add_folder", { below .. name }, true, told, function() told(results.done(M.subfolder(below .. name, name))) end)
						return { stop = function() end }
					end)
				end,
				add_link = function(link, told)
					return checked(link.name, told, function()
						ask("add_link", { link.leads_to, below .. link.name }, true, told, function()
							local made = { is = "link", name = link.name, leads_to = link.leads_to, remove = removable(below .. link.name) } --: is(made, folders.Link)
							told(results.done(made))
						end)
						return { stop = function() end }
					end)
				end,
				follow_changes = follow(path),
			} --: is(own, folders.Folder)
			places[own] = below
			return own
		end
		--: is_function(M.folder, { String }, { folders.Folder })

		return M.folder(outermost)
	end
	--: is_function(on, { disks.Disk, String }, { folders.Folder })

	return { at = function(path)
		--: is(path, String)
		local disk = start()
		open[#open + 1] = disk
		return on(disk, path)
	end, close = function() for _, one in ipairs(open) do one.close() end end }
end
