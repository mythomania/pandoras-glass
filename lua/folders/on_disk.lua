-- Folders on the disks of this computer.
--
--   folders({ start, wake, now_ms, watch, is_low }) -> { at(path) -> a folder.Folder, copy, outline, glance, close() }. outline(path, told): what is there, with little about each, for long lists; told(Outline) or told(nil, why)
--     glance(path, most, told): how many names there are that aren't hidden, and the first of them by name.
--     measure(path, share, most_depth, hear) -> stop(): what takes up the space below the folder there, as disks.space_use's walk tells it, measured by the disk's process
-- copy(entry, place, told): of a file or folder from here to a folder from here, in a process of its own meanwhile, with all
--     metadata and links. Until it's finished, it's called NAME.part, which remains if a folder is stopped or fails. nil: it isn't from here. start: of companions.lua. watch(path, heard) -> stop, or nil and why,
--     heard: files.on_disk's Heard; or nil: then changes can't be followed. is_low: with low priority, for work that nobody waits for
--     met(path, status): called for every entry that a folder gives, with the path that it's at
--
-- `at` gives access to every file, so only pass it to the part of a program that grants access; pass Folders to all others.
-- The disk is waited for by other processes, one at a time for each `at` (files.disks). Writes go to a temporary file ".NAME.part-..." in the same folder, which remains if the program is killed. Operations
-- apply to exactly the listed item; files.disk_work lists the remaining race conditions. A change that was sent to the process can't be stopped, so on an unreachable disk its result
-- comes once the disk is back. Only starting to follow changes blocks the program itself.
-- Replaced files keep their permissions, new ones get 0644, and links are never followed.
-- Properties are extended attributes, "user.NAME" for other programs (files.named_texts), with texts of any bytes. Programs that change the file in place keep them, but some others lose
-- them.
local on_disk = require("files.on_disk")
local apart_values = require("apart.values")
local companions = require("companions")
local disk_work = require("files.disk_work")
local disks = require("files.disks")
local files = require("files.file")
local folders = require("folders.folder")
local identities_of = require("files.identities")
local named_texts = require("files.named_texts")
local property = require("finding.property")
local results = require("results")
local space_use = require("disks.space_use")

--: Options = { met = Optional(Function({ String, on_disk.Status }, {})), is_low = Optional(Boolean), start = companions.Start, wake = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), watch = Optional(Function({ String, on_disk.Heard }, { Optional(Function({}, {})), Optional(String) })) }
--: local Running = results.Running
-- By number: name, whether it's a folder, bytes and time of the last change of a file, or that of a folder. mark: another text once anything about it is different. entry(i): as list has it
--: Outline = { names = List(String), is_folder = Map(Number, Boolean), sizes = Map(Number, Number), times = Map(Number, Number), hidden = Map(Number, Boolean), marks = List(String), entry = Function({ Number }, { Optional(folders.Entry) }) }
--: Glance = { count = Number, names = List(String) }
--: Outlined = { outline = Function({ Function({ Optional(Outline), String }, {}) }, {}), glance = Function({ Number, Function({ Optional(Glance), String }, {}) }, {}) }
-- mark: of an Outline, "": whatever has the name now; "file": any file. to_name: "": its own, with a number if that is taken
--: local Nothing = results.Nothing
--: local Value = apart_values.Value
--: local Status = on_disk.Status
--: Known = { path = String, identity = String, status = Status }
--: Latest = { status = Status }
-- "outermost": a root that a user chose by path, whatever is there now
--: Where = OneOf({ is = "outermost", path = String }, { is = "listed", path = String, status = Status })
--: KnownFolder = { identity = String, status = Status }

-- Bytes per message.
local PIECE = 4 * 2 ^ 20
local LOOK_AGAIN_MS = 1000
-- How long reading a list goes on before others have their turn.
local TURN_MS = 8
-- How often a measuring says what it has so far (ms).
local USES_MS = 400
local NONE = apart_values.NONE

--: DiskFolders = {
--:   at = Function({ String }, { folders.Folder }),
--:   copy = Function({ OneOf(folders.PlacedFile, folders.Subfolder), folders.NewPlace, results.Told(results.WithLosses(results.Nothing)), Optional(Boolean) }, { Optional(results.Running) }),
--:   move_all = Function({ String, String, List(folders.ToMove), Function({ List(folders.MovedItem), String }, {}) }, {}),
--:   outline = Function({ String, Function({ Optional(Outline), String }, {}) }, {}),
--:   glance = Function({ String, Number, Function({ Optional(Glance), String }, {}) }, {}),
--:   measure = Function({ String, Number, Number, Function({ space_use.State }, {}) }, { Function({}, {}) }),
--:   close = Function({}, {}),
--: }

return function(options)
	--: is(options, Options)
	local start, close = disks({ start = options.start, wake = options.wake, now_ms = options.now_ms, is_low = options.is_low })
	local tools = { now_ms = options.now_ms, wake = options.wake } --: is(tools, results.Tools)
	-- The locations of all returned folders, for moving items into them.
	local places = weak_map() --: is(places, Map(folders.Folder, Where))
	local known_files = weak_map() --: is(known_files, Map(files.File, Known))
	local known_places = weak_map() --: is(known_places, Map(folders.PlacedFile, String))
	local known_folders = weak_map() --: is(known_folders, Map(folders.Subfolder, KnownFolder))
	local outlines = weak_map() --: is(outlines, Map(folders.Folder, Outlined))
	local identities = identities_of.new()
	local function is_same(one, other)
		--: is(one, Optional(Known))
		--: is(other, Optional(Known))
		if not one or not other then return false end
		if one.identity == other.identity then return true end
		-- Inode numbers are reused after deletion, so they only prove identity if there are several hard links.
		return (one.status.places > 1 or other.status.places > 1) and one.status.number == other.status.number and one.status.device == other.status.device
	end
	--: is_function(is_same, { Optional(Known), Optional(Known) }, { Boolean })

	-- Must use the same fields as disk_work's comparison. folders.told_by reads it.
	local function told_by(status)
		--: is(status, Status)
		local own = ("%s %.0f %.0f %s"):format(status.kind, status.device, status.number, status.born)
		return status.kind == "file" and ("%s %.0f %.0f.%09.0f"):format(own, status.size, status.mtime, status.mtime_ns) or own
	end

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
				local ended = "the process for disk access ended unexpectedly"
				if is_change then fail({ is = "unclear", why = ended }) else fail({ is = "not now", why = ended, again_in_ms = nil }) end
			end)
		end
		--: is_function(ask, { String, List(Value), Boolean, Function({ results.Trouble }, {}), Function({ List(Value) }, {}) }, {})

		-- Read-only operations can be stopped at any time, because their outcome doesn't matter.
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

		-- The arguments that identify a folder for disk_work.
		local function folder_values(where)
			--: is(where, Where)
			if where.is == "outermost" then return where.path, disk_work.OUTERMOST end
			return where.path, disk_work.to_value(where.status)
		end
		--: is_function(folder_values, { Where }, { String, Value })
		local function below(where, name)
			--: is(where, Where); is(name, String)
			return where.path .. (where.path:sub(-1) == "/" and "" or "/") .. name
		end

		-- before: the expected state of the file; nil: any, which only File.read may use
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
					local how, given = "read_now", { full, from + at, size } --: is(given, List(Value))
					if last then how, given = "read", { full, disk_work.to_value(last), from + at, size } end
					ask(how, given, false, tell, function(values)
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

		-- how, given: "begin" or "begin_again" of disk_work, and its arguments. make: creates the result.
		local function begin(how, given, make, fail, next_)
			--: is(how, OneOf("begin", "begin_again"))
			--: is(given, List(Value))
			--: is(fail, Function({ results.Trouble }, {}))
			--: is(make, Function({ Status }, { T }))
			--: is(next_, Function({ results.Writing(T) }, {}))
			ask(how, given, false, fail, function(values)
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
					ask("finish", { part }, true, function(trouble)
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
		--: is_function(begin, { OneOf("begin", "begin_again"), List(Value), Function({ Status }, { T }), Function({ results.Trouble }, {}), Function({ results.Writing(T) }, {}) }, {})

		local function beginning(how, given, make)
			--: is(how, OneOf("begin", "begin_again"))
			--: is(given, List(Value))
			--: is(make, Function({ Status }, { T }))
			return function(told)
				begin(how, given, make, told, function(writing) told(results.done(writing)) end)
				return { stop = function() end }
			end
		end
		--: is_function(beginning, { OneOf("begin", "begin_again"), List(Value), Function({ Status }, { T }) }, { Function({ results.Told(results.Writing(T)) }, { Running }) })

		-- Fails for invalid names, after this function has returned.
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

		-- before: the status when it was listed
		local function rename(full, before, to_folder, to_name, told, next_)
			--: is(full, String)
			--: is(before, Status)
			--: is(to_folder, Where); is(to_name, String)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(next_, Function({ String, Status }, {}))
			local to, folder_path, folder_status = below(to_folder, to_name), folder_values(to_folder)
			ask("rename", { full, disk_work.to_value(before), folder_path, folder_status, to_name }, true, told, function(values)
				local status = disk_work.to_status(values[1])
				if full ~= to then identities.renamed(full, to) end
				if status then next_(to, status) end
			end)
			return { stop = function() end }
		end
		--: is_function(rename, { String, Status, Where, String, Function({ results.Trouble }, {}), Function({ String, Status }, {}) }, { Running })
		-- Renames within the current parent folder, whichever that is.
		local function rename_beside(full, name, before, to_name, told, next_)
			--: is(full, String); is(name, String); is(before, Status); is(to_name, String)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(next_, Function({ String, Status }, {}))
			local folder_path = full:sub(1, #full - #name - 1)
			return checked(to_name, told, function() return rename(full, before, { is = "outermost", path = folder_path == "" and "/" or folder_path }, to_name, told, next_) end)
		end
		--: is_function(rename_beside, { String, String, Status, String, Function({ results.Trouble }, {}), Function({ String, Status }, {}) }, { Running })
		local function move(full, before, place, told, next_)
			--: is(full, String)
			--: is(before, Status)
			--: is(place, folders.NewPlace)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(next_, Function({ String, Status }, {}))
			return checked(place.name, told, function()
				local folder = places[place.folder]
				if not folder then
					tools.wake(function() told(results.failed("that folder isn't on a local disk")) end, tools.now_ms())
					return { stop = function() end }
				end
				return rename(full, before, folder, place.name, told, next_)
			end)
		end
		--: is_function(move, { String, Status, folders.NewPlace, Function({ results.Trouble }, {}), Function({ String, Status }, {}) }, { Running })

		-- latest: shared with the PlacedFile, so that it learns of changes made through this file.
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
			local own = { is_same_as = function(other) return is_same(known, known_files[other]) end, size_bytes = status.size, changed_at_unix_seconds = status.mtime + status.mtime_ns / 1e9, version = disk_work.version_of(status), is_program = status.rights % 128 >= 64,
				unpacks_before_bytes = nil, loses_if_changed = {},
				read = function(told) return read(full, nil, 0, nil, told) end,
				read_part = function(range, told) return read(full, status, range.from_byte, range.count_bytes, told) end,
				set_is_program = function(whether, told)
					ask("set_is_program", { full, disk_work.to_value(status), whether }, true, told, function(values)
						local now = disk_work.to_status(values[1])
						if now then told(results.done(changed(now))) end
					end)
					return { stop = function() end }
				end,
				set_changed_at = function(seconds, told)
					local whole = math.floor(seconds)
					ask("set_changed_at", { full, disk_work.to_value(status), whole, math.floor((seconds - whole) * 1e9) }, true, told, function(values)
						local now = disk_work.to_status(values[1])
						if now then told(results.done(changed(now))) end
					end)
					return { stop = function() end }
				end } --: is(own, files.File)
			own.list_properties = function(told)
				return looking(function(tell)
					ask("properties", { full, disk_work.to_value(status) }, false, tell, function(values)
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
				-- A property that can't be stored doesn't exist, so removing it succeeds.
				if why or this_property.is ~= "text" then return results.later(tools, told, how == "remove" and results.nothing or results.failed(why or "")) end
				return change("change_properties", { full, disk_work.to_value(status), how, this_property.name, this_property.text }, told)
			end end
			--: is_function(changing, { String }, { Function({ property.Property, results.Told(Nothing) }, { Running }) })
			own.set_property, own.add_another_property, own.remove_property = changing("set"), changing("add another"), changing("remove")
			if status.places <= 1 then
				own.delete_everywhere = function(told)
					ask("delete", { full, disk_work.to_value(status) }, true, told, function()
						identities.removed(full)
						told(results.nothing)
					end)
					return { stop = function() end }
				end
				local begin_again = beginning("begin_again", { full, disk_work.to_value(status) }, changed)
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
			local file = M.file(full, name, status, latest)
			local make_separate = nil
			--: is(make_separate, Optional(Function({ results.Told(folders.PlacedFile) }, { Running })))
			if status.places > 1 then
				make_separate = function(told) return files.write_content(file, beginning("begin_again", { full, disk_work.to_value(status) }, function(now)
					--: is(now, Status)
					return M.placed(full, name, now)
				end), told) end
			end
			local own = { is = "file", is_hidden = status.is_hidden, told_by = told_by(status), name = name, file = file, count_places = status.places, make_separate = make_separate,
				is_same_place = function(other) return known_places[other] == full end,
				remove = function(told)
					ask("remove", { full, disk_work.to_value(latest.status) }, true, told, function()
						identities.removed(full)
						told(results.nothing)
					end)
					return { stop = function() end }
				end,
				rename = function(to, told) return rename_beside(full, name, latest.status, to, told, function(there, now) told(results.done(M.placed(there, to, now))) end) end,
				move_to = function(place, told) return move(full, latest.status, place, told, function(to, now) told(results.done(M.placed(to, place.name, now))) end) end } --: is(own, folders.PlacedFile)
			known_places[own] = full
			return own
		end
		--: is_function(M.placed, { String, String, Status }, { folders.PlacedFile })

		function M.subfolder(full, name, status)
			--: is(full, String)
			--: is(name, String)
			--: is(status, Status)
			local known = { identity = identities.of(full), status = status } --: is(known, KnownFolder)
			local own = folders.subfolder(name, M.folder({ is = "listed", path = full, status = status }), { is_hidden = status.is_hidden, changed_at_unix_seconds = status.mtime + status.mtime_ns / 1e9, told_by = told_by(status), is_same_as = function(other)
				local known_other = known_folders[other]
				return known_other ~= nil and known_other.identity == known.identity and disk_work.is_same(known_other.status, status)
			end, is_same_place = function(other)
				local place = places[other]
				return place ~= nil and place.path == full
			end,
				remove_if_empty = function(told)
					ask("remove_folder", { full, disk_work.to_value(status) }, true, told, function()
						identities.removed(full)
						told(results.nothing)
					end)
					return { stop = function() end }
				end,
				rename = function(to, told) return rename_beside(full, name, status, to, told, function(there, now) told(results.done(M.subfolder(there, to, now))) end) end,
				move_to = function(place, told) return move(full, status, place, told, function(to, now) told(results.done(M.subfolder(to, place.name, now))) end) end })
			known_folders[own] = known
			places[own] = { is = "listed", path = full, status = status }
			return own
		end
		--: is_function(M.subfolder, { String, String, Status }, { folders.Subfolder })

		-- Of what is neither a file nor a folder.
		local function removable(full, status)
			--: is(full, String)
			--: is(status, Status)
			return function(told) return change("remove", { full, disk_work.to_value(status) }, told) end
		end
		--: is_function(removable, { String, Status }, { Function({ results.Told(Nothing) }, { Running }) })

		local function follow(where)
			--: is(where, Where)
			local path, watch = where.path, options.watch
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
							steady.interrupted("the folder no longer exists")
							return tools.wake(begin_again, tools.now_ms() + LOOK_AGAIN_MS)
						elseif what == "lost" then
							steady.interrupted("there were too many changes at once")
							return steady.started({ can_have_missed_some = true })
						end
						-- Not what is being written, which gets another name once it's there; nor the folder itself.
						if name ~= "" and not name:find("^%..*%.part%-%x+$") then steady.heard(name) end
					end)
					if not own then
						steady.interrupted(why or "changes can't be watched")
						return tools.wake(begin_again, tools.now_ms() + LOOK_AGAIN_MS)
					end
					stop = own
					local function start_telling()
						if is_over or stop ~= own then return end
						steady.started({ can_have_missed_some = not is_first })
						is_first = false
					end
					if where.is == "outermost" then return start_telling() end
					-- It was found by its path.
					ask("is_there", { path, disk_work.to_value(where.status) }, false, function(trouble)
						if is_over or stop ~= own then return end
						own()
						stop = nil
						steady.interrupted(results.why(trouble))
						tools.wake(begin_again, tools.now_ms() + LOOK_AGAIN_MS)
					end, start_telling)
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
		--: is_function(follow, { Where }, { Optional(Function({ results.Follower(String) }, { Running })) })

		function M.folder(where)
			--: is(where, Where)
			local path, was = folder_values(where)
			local function adding(name)
				--: is(name, String)
				return beginning("begin", { path, was, name }, function(now)
					--: is(now, Status)
					return M.placed(below(where, name), name, now)
				end)
			end
			--: is_function(adding, { String }, { Function({ results.Told(folders.NewFileWriting) }, { Running }) })
			local function entry_of(name, status, leads_to)
				--: is(name, String); is(status, Status); is(leads_to, String)
				local full, met = below(where, name), options.met
				if met then met(full, status) end
				if status.kind == "file" then return M.placed(full, name, status) end
				if status.kind == "dir" then return M.subfolder(full, name, status) end
				if status.kind == "link" then return { is = "link", is_hidden = status.is_hidden, told_by = told_by(status), name = name, leads_to = leads_to, remove = removable(full, status) } end
				return { is = "other", is_hidden = status.is_hidden, told_by = told_by(status), name = name, remove = removable(full, status) }
			end
			--: is_function(entry_of, { String, Status, String }, { folders.Entry })
			local function entry(one)
				--: is(one, Value)
				local status = disk_work.to_status(one)
				local name, leads_to = nil, nil
				--: is(name, Optional(Value)); is(leads_to, Optional(Value))
				if type(one) ~= "table" then name = nil
				elseif one.kind == "fields" then name, leads_to = one.fields.name, one.fields.leads_to
				else name = nil end
				if not status or type(name) ~= "string" then return nil end
				return entry_of(name, status, type(leads_to) == "string" and leads_to or "")
			end
			--: is_function(entry, { Value }, { Optional(folders.Entry) })
			local function outline(told)
				--: is(told, Function({ Optional(Outline), String }, {}))
				ask("list", { path, was }, false, function(trouble) told(nil, results.why(trouble)) end, function(values)
					local found = values[1]
					local packed = type(found) == "table" and found.kind == "items" and found.items or {} --: is(packed, List(Value))
					local names, marks, is_folder, sizes, times, hidden = {}, {}, {}, {}, {}, {}
					--: is(names, List(String)); is(marks, List(String)); is(is_folder, Map(Number, Boolean)); is(sizes, Map(Number, Number)); is(times, Map(Number, Number)); is(hidden, Map(Number, Boolean))
					local own = { names = names, marks = marks, is_folder = is_folder, sizes = sizes, times = times, hidden = hidden, entry = function(i)
						local name, mark = names[i], marks[i]
						if not name or not mark then return nil end
						return entry_of(name, disk_work.from_text(mark))
					end } --: is(own, Outline)
					local at = 0
					local function go_on()
						-- For a few ms, then others have their turn.
						local until_ms = tools.now_ms() + TURN_MS
						while at < #packed do
							at = at + 1
							local text, name = packed[at], nil --: is(name, Optional(String))
							for _, one in ipairs(type(text) == "string" and apart_values.unpacked(text) or {}) do
								if type(one) ~= "string" then continue end
								if not name then name = one continue end
								local i = #names + 1
								local kind, size, time, is_hidden = disk_work.glance_at(one)
								names[i], marks[i], name = name, one, nil
								if kind == "dir" then is_folder[i], times[i] = true, time elseif kind == "file" then sizes[i], times[i] = size, time end
								if is_hidden then hidden[i] = true end
							end
							if tools.now_ms() >= until_ms and at < #packed then return tools.wake(function() go_on() end, tools.now_ms()) end
						end
						told(own, "")
					end
					--: is_function(go_on, {}, {})
					go_on()
				end)
			end
			local function glance(most, told)
				--: is(most, Number); is(told, Function({ Optional(Glance), String }, {}))
				ask("glance", { path, was, most }, false, function(trouble) told(nil, results.why(trouble)) end, function(values)
					local count, names = values[1], {} --: is(names, List(String))
					for i, one in ipairs(values) do if i > 1 and type(one) == "string" then names[#names + 1] = one end end
					local own = { count = type(count) == "number" and count or 0, names = names } --: is(own, Glance)
					told(own, "")
				end)
			end
			local own = {
				find_one = function(name, told)
					if folders.problem_of_name(name) then return results.later(tools, told, results.done(nil)) end
					return looking(function(tell)
						ask("find_one", { path, was, name }, false, tell, function(values) tell(results.done(entry(values[1] or NONE))) end)
					end, told)
				end,
				list = function(told)
					return looking(function(tell)
						ask("list", { path, was }, false, tell, function(values)
							local found = values[1]
							local packed = type(found) == "table" and found.kind == "items" and found.items or {} --: is(packed, List(Value))
							-- In parts, since what is kept of an entry while it can be used is about 5 KB, and making one takes some 25 µs: a part ends after TURN_MS, so that a folder
							-- with many names doesn't hold up everything else. from: where in the i-th packed text it goes on; values: that text unpacked.
							local function part(i, from, values)
								--: is(i, Number); is(from, Number); is(values, Optional(List(Value)))
								local text, items, until_ms = packed[i], {}, tools.now_ms() + TURN_MS
								--: is(items, List(folders.Entry))
								local all = values or type(text) == "string" and apart_values.unpacked(text) or {}
								local name = nil --: is(name, Optional(String))
								for at = from, #all do
									local one = all[at]
									if type(one) ~= "string" then continue end
									if not name then name = one continue end
									items[#items + 1], name = entry_of(name, disk_work.from_text(one)), nil
									if at < #all and #items % 32 == 0 and tools.now_ms() >= until_ms then
										return results.part(items, function(next_told) return results.later(tools, next_told, part(i, at + 1, all)) end)
									end
								end
								if i >= #packed then return results.part(items, nil) end
								return results.part(items, function(next_told) return results.later(tools, next_told, part(i + 1, 1, nil)) end)
							end
							--: is_function(part, { Number, Number, Optional(List(Value)) }, { results.Done(results.Part(folders.Entry)) })
							tell(part(1, 1, nil))
						end)
					end, told)
				end,
				add_file = function(file, told) return checked(file.name, told, function() return files.write_whole(adding(file.name), file.content, PIECE, told) end) end,
				add_file_in_pieces = function(file, told) return checked(file.name, told, function() return adding(file.name)(told) end) end,
				add_same_file = function(placed, told)
					return checked(placed.name, told, function()
						local known, full = known_files[placed.file], below(where, placed.name)
						if not known then return results.later(tools, told, results.failed("that file isn't on a local disk")) end
						ask("add_name", { known.path, disk_work.to_value(known.status), path, was, placed.name }, true, told, function(values)
							local now = disk_work.to_status(values[1])
							if now then told(results.done(M.placed(full, placed.name, now))) end
						end)
						return { stop = function() end }
					end)
				end,
				add_folder = function(name, told)
					return checked(name, told, function()
						ask("add_folder", { path, was, name }, true, told, function(values)
							local now = disk_work.to_status(values[1])
							if now then told(results.done(M.subfolder(below(where, name), name, now))) end
						end)
						return { stop = function() end }
					end)
				end,
				add_link = function(link, told)
					return checked(link.name, told, function()
						ask("add_link", { path, was, link.name, link.leads_to }, true, told, function(values)
							local now = disk_work.to_status(values[1])
							if not now then return end
							local made = { is = "link", told_by = told_by(now), name = link.name, leads_to = link.leads_to, remove = removable(below(where, link.name), now) } --: is(made, folders.Link)
							told(results.done(made))
						end)
						return { stop = function() end }
					end)
				end,
				follow_changes = follow(where),
			} --: is(own, folders.Folder)
			places[own], outlines[own] = where, { outline = outline, glance = glance }
			return own
		end
		--: is_function(M.folder, { Where }, { folders.Folder })

		return M.folder({ is = "outermost", path = outermost })
	end
	--: is_function(on, { disks.Disk, String }, { folders.Folder })

	-- losses: as in folder.copy_folder. Reports how many files are copied, and for a single one, the bytes. takes: moves it, for places that `move_to` can't reach, as disk_work's begin_copy has it
	local function copy(entry, place, told, takes)
		--: is(takes, Optional(Boolean))
		--: is(entry, OneOf(folders.PlacedFile, folders.Subfolder)); is(place, folders.NewPlace)
		--: is(told, results.Told(results.WithLosses(results.Nothing)))
		local where, from, before = places[place.folder], nil, nil --: is(from, Optional(String)); is(before, Optional(Status))
		if entry.is == "file" then
			local known = known_files[entry.file]
			if known then from, before = known.path, known.status end
		else
			local own, known = places[entry], known_folders[entry]
			if own and known then from, before = own.path, known.status end
		end
		if not from or not before or not where then return nil end
		local path, status = from, before
		local disk, steps, is_stopped = start(), results.steps_with_progress(), false
		disk.hold()
		local function finish(result)
			--: is(result, results.Result(results.WithLosses(results.Nothing)))
			disk.let_go()
			told(result)
		end
		local function fail(why)
			--: is(why, Optional(String))
			finish(why and results.failed(why) or { is = "unclear", why = "the process for disk access ended unexpectedly" })
		end
		local was = where.is == "listed" and disk_work.to_value(where.status) or disk_work.OUTERMOST --: is(was, Value)
		disk.ask("begin_copy", { path, disk_work.to_value(status), where.path, was, place.name, takes == true }, function(begun, why)
			local id = begun and begun[1]
			if not id then return fail(why) end
			local is_late = false
			local function go_on()
				if is_stopped and not is_late then
					return disk.ask("stop_copying", { id }, function() finish({ is = "stopped" }) end)
				end
				disk.ask("go_on_copying", { id }, function(got, trouble)
					if not got then return fail(trouble) end
					local files_done, bytes, lost, losses = got[2], got[3], got[5], {} --: is(losses, List(results.Loss))
					if type(files_done) == "number" and type(bytes) == "number" then
						steps.tell_progress(entry.is == "file" and { done = bytes, total = status.size, unit = "bytes" } or { done = files_done, total = nil, unit = "files" })
					end
					if got[1] ~= true then
						is_late = got[4] == true
						return go_on()
					end
					if type(lost) == "table" then
						for _, one in ipairs(lost.kind == "items" and lost.items or {}) do
							local f = type(one) == "table" and one.kind == "fields" and one.fields or {} --: is(f, Map(String, Value))
							local what, cause = f.what, f.why
							if type(what) == "string" and type(cause) == "string" then losses[#losses + 1] = { what = what, why = cause } end
						end
					end
					finish(results.with_losses(results.nothing.value, losses))
				end)
			end
			--: is_function(go_on, {}, {})
			go_on()
		end)
		return { stop = function() is_stopped = true end, follow_progress = steps.running.follow_progress }
	end
	--: is_function(copy, { OneOf(folders.PlacedFile, folders.Subfolder), folders.NewPlace, results.Told(results.WithLosses(results.Nothing)), Optional(Boolean) }, { Optional(Running) })

	-- As space_use.walk, in the process of the disk. With what it has so far every USES_MS, as that is all that it keeps.
	local function measure(path, share, most_depth, hear)
		--: is(path, String); is(share, Number); is(most_depth, Number); is(hear, Function({ space_use.State }, {}))
		local disk, is_over, told_at = start(), false, options.now_ms()
		-- What the disk's process calls the pass while it has one.
		local measured = nil --: is(measured, Optional(Value))
		disk.hold()
		local function finish(state)
			--: is(state, space_use.State)
			if is_over then return end
			is_over = true
			disk.let_go()
			hear(state)
		end
		--: is_function(finish, { space_use.State }, {})
		local function fail(why)
			--: is(why, Optional(String))
			finish({ uses = {}, files = 0, bytes = 0, is_done = true, why = why or "the process for disk access ended unexpectedly" })
		end
		--: is_function(fail, { Optional(String) }, {})
		disk.ask("begin_measure", { path, disk_work.OUTERMOST, share, most_depth }, function(begun, why)
			local id = begun and begun[1]
			if not id then return fail(why) end
			if is_over then return disk.ask("stop_measuring", { id }, function() end) end
			measured = id
			local function go_on()
				local with_uses = options.now_ms() - told_at >= USES_MS
				disk.ask("go_on_measuring", { id, with_uses }, function(got, trouble)
					if is_over then return end
					if not got then return fail(trouble) end
					local files_seen, bytes, packed = got[2], got[3], got[4]
					if type(packed) ~= "string" or type(files_seen) ~= "number" or type(bytes) ~= "number" then return go_on() end
					local uses, all = {}, apart_values.unpacked(packed) --: is(uses, List(space_use.Use))
					for i = 1, #all - 6, 7 do
						local key, is_folder, own, files_in, unknown, smaller_count, smaller_bytes = all[i], all[i + 1], all[i + 2], all[i + 3], all[i + 4], all[i + 5], all[i + 6]
						if type(key) == "string" and type(own) == "number" and type(files_in) == "number" and type(unknown) == "number" and type(smaller_count) == "number" and type(smaller_bytes) == "number" then
							uses[#uses + 1] = { key = key, is_folder = is_folder == true, bytes = own, files = files_in, unknown = unknown, smaller_count = smaller_count, smaller_bytes = smaller_bytes }
						end
					end
					local state = { uses = uses, files = files_seen, bytes = bytes, is_done = got[1] == true, why = nil } --: is(state, space_use.State)
					if state.is_done then return finish(state) end
					-- Asked before they are heard, and without them: the disk's process answers when a step's time has passed, and goes on by itself meanwhile.
					told_at = options.now_ms()
					go_on()
					hear(state)
					-- From here, so that hearing them takes at most as long as not hearing them, however many there are.
					told_at = options.now_ms()
				end)
			end
			--: is_function(go_on, {}, {})
			go_on()
		end)
		return function()
			if is_over then return end
			is_over = true
			-- Before the process is let go, so that it's the one that hears it: the pass goes on by itself there.
			if measured then disk.ask("stop_measuring", { measured }, function() end) end
			disk.let_go()
		end
	end
	--: is_function(measure, { String, Number, Number, Function({ space_use.State }, {}) }, { Function({}, {}) })

	local all = { copy = copy, measure = measure, at = function(path)
		--: is(path, String)
		return on(start(), path)
	end, outline = function(path, told)
		--: is(path, String); is(told, Function({ Optional(Outline), String }, {}))
		local own = outlines[on(start(), path)]
		if own then own.outline(told) end
	end, glance = function(path, most, told)
		--: is(path, String); is(most, Number); is(told, Function({ Optional(Glance), String }, {}))
		local own = outlines[on(start(), path)]
		if own then own.glance(most, told) end
	end, move_all = function(from, to, items, told)
		--: is(from, String); is(to, String); is(items, List(folders.ToMove)); is(told, Function({ List(folders.MovedItem), String }, {}))
		local asked = {} --: is(asked, List(Value))
		for _, one in ipairs(items) do asked[#asked + 1], asked[#asked + 2], asked[#asked + 3] = one.name, one.mark, one.to_name end
		start().ask("rename_all", { from, disk_work.OUTERMOST, to, disk_work.OUTERMOST, apart_values.packed(asked) }, function(values, why)
			local packed, ended = values and values[1], values and values[2]
			local out = {} --: is(out, List(folders.MovedItem))
			if type(packed) ~= "string" then return told(out, why or "the process for disk access ended unexpectedly") end
			local texts = apart_values.unpacked(packed)
			for i = 1, #texts, 2 do
				local name, mark = texts[i], texts[i + 1]
				if type(name) == "string" and type(mark) == "string" then out[#out + 1] = { name = name, mark = mark } end
			end
			told(out, type(ended) == "string" and ended or "")
		end)
	end, close = close } --: is(all, DiskFolders)
	return all
end
