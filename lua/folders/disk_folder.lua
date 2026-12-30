-- Folders on the disks of this computer.
--
--   folders({ start, wake, now_ms, watch, is_low }) -> { at(path) -> a folder.Folder, copy, outline, glance, close() }. outline(path, told): what is there, with little about each, for long lists; told(Outline) or told(nil, why)
--     glance(path, most, told): how many names there are that aren't hidden, and the first of them by name.
--     measure(path, share, most_depth, hear) -> stop(): what takes up the space below the folder there, as disks.disk_usage's walk tells it, measured by the disk's process
-- copy(entry, place, told): of a file or folder from here to a folder from here, in a process of its own meanwhile, with all
--     metadata and links. Until it's finished, it's called NAME.part, which remains if a folder is stopped or fails. nil: it isn't from here. start: of worker_process.lua. watch(path, heard) -> stop, or nil and why,
--     heard: files.file_system's Heard; or nil: then changes can't be followed. is_low: with low priority, for work that nobody waits for
--     met(path, status): called for every entry that a folder gives, with the path that it's at
--
-- `at` gives access to every file, so only pass it to the part of a program that grants access; pass Folders to all others.
-- The disk is waited for by other processes, one at a time for each `at` (files.disks). Writes go to a temporary file ".NAME.part-..." in the same folder, which remains if the program is killed. Operations
-- apply to exactly the listed item; files.disk_worker_tasks lists the remaining race conditions. A change that was sent to the process can't be stopped, so on an unreachable disk its result
-- comes once the disk is back. Only starting to follow changes blocks the program itself.
-- Replaced files keep their permissions, new ones get 0644, and links are never followed.
-- Properties are extended attributes, "user.NAME" for other programs (files.text_properties), with texts of any bytes. Programs that change the file in place keep them, but some others lose
-- them.
local on_disk = require("files.file_system")
local apart_values = require("library_process.protocol")
local companions = require("worker_process")
local disk_work = require("files.disk_worker_tasks")
local disks = require("files.disks")
local files = require("files.file")
local folders = require("folders.folder")
local identities_of = require("files.path_identities")
local named_texts = require("files.text_properties")
local property = require("search.property")
local results = require("results")
local space_use = require("disks.disk_usage")

--: Options = { met = Optional(Function({ String, on_disk.Status }, {})), is_low = Optional(Boolean), start = companions.StartWorkerProcess, schedule = Function({ Function({}, {}), Optional(Number) }, {}), now_ms = Function({}, { Number }), watch = Optional(Function({ String, on_disk.FileSystemEventCallback }, { Optional(Function({}, {})), Optional(String) })) }
--: local Running = results.Operation
-- By number: name, whether it's a folder, bytes and time of the last change of a file, or that of a folder. mark: another text once anything about it is different. entry(i): as list has it
--: Outline = { names = List(String), is_folder = Map(Number, Boolean), sizes = Map(Number, Number), changed_at_unix_seconds_by_index = Map(Number, Number), hidden = Map(Number, Boolean), marks = List(String), entry = Function({ Number }, { Optional(folders.Entry) }) }
--: FolderSummary = { count = Number, names = List(String) }
--: Outlined = { outline = Function({ Function({ Optional(Outline), String }, {}) }, {}), glance = Function({ Number, Function({ Optional(FolderSummary), String }, {}) }, {}) }
-- mark: of an Outline, "": whatever has the name now; "file": any file. to_name: "": its own, with a number if that is taken
--: local Nothing = results.NoValue
--: local Value = apart_values.Value
--: local Status = on_disk.Status
--: Known = { path = String, identity = String, status = Status }
--: Latest = { status = Status }
-- "outermost": a root that a user chose by path, whatever is there now
--: Where = OneOf({ discriminator = "outermost", path = String }, { discriminator = "listed", path = String, status = Status })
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
--:   get_folder = Function({ String }, { folders.Folder }),
--:   copy = Function({ OneOf(folders.PlacedFile, folders.Subfolder), folders.EntryDestination, results.ResultCallback(results.WithDataLosses(results.NoValue)), Optional(Boolean) }, { Optional(results.Operation) }),
--:   move_all = Function({ String, String, List(folders.ToMove), Function({ List(folders.MovedItem), String }, {}) }, {}),
--:   outline = Function({ String, Function({ Optional(Outline), String }, {}) }, {}),
--:   read_folder_summary = Function({ String, Number, Function({ Optional(FolderSummary), String }, {}) }, {}),
--:   measure = Function({ String, Number, Number, Function({ space_use.State }, {}) }, { Function({}, {}) }),
--:   close = Function({}, {}),
--: }

return function(options)
	--: is(options, Options)
	local start, close = disks({ start = options.start, schedule = options.schedule, now_ms = options.now_ms, is_low = options.is_low })
	local tools = { now_ms = options.now_ms, schedule = options.schedule } --: is(tools, results.EventLoop)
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
		--: returns(Boolean)
		if not one or not other then return false end
		if one.identity == other.identity then return true end
		-- Inode numbers are reused after deletion, so they only prove identity if there are several hard links.
		return (one.status.hard_link_count > 1 or other.status.hard_link_count > 1) and one.status.number == other.status.number and one.status.device == other.status.device
	end

	-- Must use the same fields as disk_work's comparison. folders.entity_tags reads it.
	local function entity_tag_from_status(status)
		--: is(status, Status)
		--: returns(String)
		local own = ("%s %.0f %.0f %s"):format(status.file_type, status.device, status.number, status.born)
		return status.file_type == "file" and ("%s %.0f %.0f.%09.0f"):format(own, status.size, status.mtime, status.mtime_ns) or own
	end

	local function on(disk, outermost)
		--: is(disk, disks.Disk)
		--: is(outermost, String)
		--: returns(folders.Folder)
		local M = {}

		local function ask(name, given, is_change, fail, next_)
			--: is(name, String)
			--: is(given, List(Value))
			--: is(is_change, Boolean)
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ List(Value) }, {}))
			--: returns()
			disk.ask(name, given, function(values, why)
				if values then return next_(values) end
				if why then return fail(results.failed(why or "")) end
				local ended = "the process for disk access ended unexpectedly"
				if is_change then fail({ discriminator = "unclear", error_message = ended }) else fail({ discriminator = "not now", error_message = ended, again_in_ms = nil }) end
			end)
		end

		-- Read-only operations can be stopped at any time, because their outcome doesn't matter.
		local function looking(begin, told)
			--: is(begin, Function({ results.ResultCallback(T) }, {}))
			--: is(told, results.ResultCallback(T))
			--: returns(Running)
			local is_over = false
			local function tell(result)
				if is_over then return end
				is_over = true
				told(result)
			end
			--: is(tell, results.ResultCallback(T))
			begin(tell)
			return { cancel = function() results.deliver_later(tools, tell, { discriminator = "stopped" }) end }
		end

		-- The arguments that identify a folder for disk_work.
		local function folder_values(where)
			--: is(where, Where)
			--: returns(String, Value)
			if where.discriminator == "outermost" then return where.path, disk_work.OUTERMOST end
			return where.path, disk_work.to_value(where.status)
		end
		local function below(where, name)
			--: is(where, Where); is(name, String)
			--: returns(String)
			return where.path .. (where.path:sub(-1) == "/" and "" or "/") .. name
		end

		-- before: the expected state of the file; nil: any, which only File.read may use
		local function read(full, before, from, count, told)
			--: is(full, String)
			--: is(before, Optional(Status))
			--: is(from, Number)
			--: is(count, Optional(Number))
			--: is(told, results.ResultCallback(String))
			--: returns(Running)
			local steps, parts, at, last = results.steps_with_progress(), {}, 0, before
			--: is(parts, List(String)); is(last, Optional(Status))
			if count and count <= 0 then return results.deliver_later(tools, told, results.success("")) end
			local running = looking(function(tell)
				local function go_on()
					--: returns()
					local size = math.min(PIECE, count and count - at or PIECE)
					if size <= 0 or steps.is_stopped() then return tell(results.success(table.concat(parts))) end
					local how, given = "read_now", { full, from + at, size } --: is(given, List(Value))
					if last then how, given = "read", { full, disk_work.to_value(last), from + at, size } end
					ask(how, given, false, tell, function(values)
						local bytes, now = values[1], disk_work.to_status(values[2])
						local piece = type(bytes) == "string" and bytes or ""
						parts[#parts + 1], at, last = piece, at + #piece, now
						local problem = files.problem_of_size(at)
						if problem then return tell(results.failed(problem)) end
						steps.report_progress({ completed_count = at, total = count or now and now.size - from or nil, unit = "bytes" })
						if #piece < size then return tell(results.success(table.concat(parts))) end
						go_on()
					end)
				end
				go_on()
			end, told)
			return { cancel = function()
				steps.operation.cancel()
				running.cancel()
			end, follow_progress = steps.operation.follow_progress }
		end

		local function change(name, given, told)
			--: is(name, String)
			--: is(given, List(Value))
			--: is(told, results.ResultCallback(Nothing))
			--: returns(Running)
			ask(name, given, true, told, function() told(results.success_without_value) end)
			return { cancel = function() end }
		end

		-- how, given: "begin" or "begin_again" of disk_work, and its arguments. make: creates the result.
		local function begin(how, given, make, fail, next_)
			--: is(how, OneOf("begin", "begin_again"))
			--: is(given, List(Value))
			--: is(fail, Function({ results.ErrorResult }, {}))
			--: is(make, Function({ Status }, { T }))
			--: is(next_, Function({ results.Writing(T) }, {}))
			--: returns()
			ask(how, given, false, fail, function(values)
				local part, is_open = values[1], true
				if type(part) ~= "string" then return fail(results.failed("it can't be written")) end
				disk.acquire()
				local function let_go()
					if is_open then disk.release() end
					is_open = false
				end
				next_({ write = function(piece, told)
					local at = 0
					local steps = results.create_operation_sequence()
					local function go_on()
						--: returns()
						if steps.is_stopped() then return told({ discriminator = "stopped" }) end
						if at >= #piece and at > 0 then return told(results.success_without_value) end
						local some = piece:sub(at + 1, at + PIECE)
						at = at + math.max(1, #some)
						ask("write", { part, some }, false, told, go_on)
					end
					go_on()
					return steps.operation
				end, finish = function(told)
					ask("finish", { part }, true, function(trouble)
						let_go()
						told(trouble)
					end, function(done)
						let_go()
						local status = disk_work.to_status(done[1])
						if status then told(results.success(make(status))) end
					end)
					return { cancel = function() end }
				end, cancel = function(told)
					ask("give_up", { part }, false, function()
						let_go()
						told(results.success_without_value)
					end, function()
						let_go()
						told(results.success_without_value)
					end)
					return { cancel = function() end }
				end })
			end)
		end

		local function beginning(how, given, make)
			--: is(how, OneOf("begin", "begin_again"))
			--: is(given, List(Value))
			--: is(make, Function({ Status }, { T }))
			--: returns(Function({ results.ResultCallback(results.Writing(T)) }, { Running }))
			return function(told)
				begin(how, given, make, told, function(writing) told(results.success(writing)) end)
				return { cancel = function() end }
			end
		end

		-- Fails for invalid names, after this function has returned.
		local function checked(name, told, next_)
			--: is(name, String)
			--: is(told, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({}, { Running }))
			--: returns(Running)
			local problem = folders.problem_of_name(name)
			if not problem then return next_() end
			local why = results.failed(problem)
			tools.schedule(function() told(why) end, tools.now_ms())
			return { cancel = function() end }
		end

		-- before: the status when it was listed
		local function rename(full, before, to_folder, to_name, told, next_)
			--: is(full, String)
			--: is(before, Status)
			--: is(to_folder, Where); is(to_name, String)
			--: is(told, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ String, Status }, {}))
			--: returns(Running)
			local to, folder_path, folder_status = below(to_folder, to_name), folder_values(to_folder)
			ask("rename", { full, disk_work.to_value(before), folder_path, folder_status, to_name }, true, told, function(values)
				local status = disk_work.to_status(values[1])
				if full ~= to then identities.renamed(full, to) end
				if status then next_(to, status) end
			end)
			return { cancel = function() end }
		end
		-- Renames within the current parent folder, whichever that is.
		local function rename_beside(full, name, before, to_name, told, next_)
			--: is(full, String); is(name, String); is(before, Status); is(to_name, String)
			--: is(told, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ String, Status }, {}))
			--: returns(Running)
			local folder_path = full:sub(1, #full - #name - 1)
			return checked(to_name, told, function() return rename(full, before, { discriminator = "outermost", path = folder_path == "" and "/" or folder_path }, to_name, told, next_) end)
		end
		local function move(full, before, place, told, next_)
			--: is(full, String)
			--: is(before, Status)
			--: is(place, folders.EntryDestination)
			--: is(told, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({ String, Status }, {}))
			--: returns(Running)
			return checked(place.name, told, function()
				local folder = places[place.folder]
				if not folder then
					tools.schedule(function() told(results.failed("that folder isn't on a local disk")) end, tools.now_ms())
					return { cancel = function() end }
				end
				return rename(full, before, folder, place.name, told, next_)
			end)
		end

		-- latest: shared with the PlacedFile, so that it learns of changes made through this file.
		function M.file(full, name, status, latest)
			--: is(full, String)
			--: is(name, String)
			--: is(status, Status)
			--: is(latest, Latest)
			--: returns(files.File)
			local function changed(now)
				--: is(now, Status)
				--: returns(files.File)
				latest.status = now
				return M.file(full, name, now, latest)
			end
			local known = { path = full, identity = identities.get_identity(full), status = status } --: is(known, Known)
			local own = { is_same_as = function(other) return is_same(known, known_files[other]) end, size_bytes = status.size, changed_at_unix_seconds = status.mtime + status.mtime_ns / 1e9, version = disk_work.version_of(status), is_program = status.rights % 128 >= 64,
				unpacks_before_bytes = nil, data_losses_on_change = {},
				read = function(told) return read(full, nil, 0, nil, told) end,
				read_part = function(range, told) return read(full, status, range.from_byte, range.count_bytes, told) end,
				set_is_program = function(whether, told)
					ask("set_is_program", { full, disk_work.to_value(status), whether }, true, told, function(values)
						local now = disk_work.to_status(values[1])
						if now then told(results.success(changed(now))) end
					end)
					return { cancel = function() end }
				end,
				set_changed_at = function(seconds, told)
					local whole = math.floor(seconds)
					ask("set_changed_at", { full, disk_work.to_value(status), whole, math.floor((seconds - whole) * 1e9) }, true, told, function(values)
						local now = disk_work.to_status(values[1])
						if now then told(results.success(changed(now))) end
					end)
					return { cancel = function() end }
				end } --: is(own, files.File)
			own.list_properties = function(told)
				return looking(function(tell)
					ask("properties", { full, disk_work.to_value(status) }, false, tell, function(values)
						local found, properties = values[1], {}
						--: is(properties, List(property.Property))
						for _, one in ipairs(type(found) == "table" and found.discriminator == "items" and found.items or {}) do
							local own_name, text = nil, nil
							--: is(own_name, Optional(Value)); is(text, Optional(Value))
							if type(one) ~= "table" then own_name = nil
							elseif one.discriminator == "fields" then own_name, text = one.fields.name, one.fields.text
							else own_name = nil end
							if type(own_name) == "string" and type(text) == "string" then properties[#properties + 1] = named_texts.read({ name = own_name, text = text }) end
						end
						tell(results.success(properties))
					end)
				end, told)
			end
			local function changing(how)
				--: is(how, String)
				--: returns(Function({ property.Property, results.ResultCallback(Nothing) }, { Running }))
				return function(this_property, told)
				local _, why = named_texts.write(this_property)
				-- A property that can't be stored doesn't exist, so removing it succeeds.
				if why or this_property.discriminator ~= "text" then return results.deliver_later(tools, told, how == "remove" and results.success_without_value or results.failed(why or "")) end
				return change("change_properties", { full, disk_work.to_value(status), how, this_property.name, this_property.text }, told)
			end end
			own.set_property, own.add_another_property, own.remove_property = changing("set"), changing("add another"), changing("remove")
			if status.hard_link_count <= 1 then
				own.delete_everywhere = function(told)
					ask("delete", { full, disk_work.to_value(status) }, true, told, function()
						identities.removed(full)
						told(results.success_without_value)
					end)
					return { cancel = function() end }
				end
				local begin_again = beginning("begin_again", { full, disk_work.to_value(status) }, changed)
				own.replace, own.replace_in_pieces = function(content, told) return files.write_whole(begin_again, content, PIECE, told) end, function(_, told) return begin_again(told) end
			end
			known_files[own] = known
			return own
		end

		function M.placed(full, name, status)
			--: is(full, String)
			--: is(name, String)
			--: is(status, Status)
			--: returns(folders.PlacedFile)
			local latest = { status = status } --: is(latest, Latest)
			local file = M.file(full, name, status, latest)
			local make_separate = nil
			--: is(make_separate, Optional(Function({ results.ResultCallback(folders.PlacedFile) }, { Running })))
			if status.hard_link_count > 1 then
				make_separate = function(told) return files.write_content(file, beginning("begin_again", { full, disk_work.to_value(status) }, function(now)
					--: is(now, Status)
					return M.placed(full, name, now)
				end), told) end
			end
			local own = { discriminator = "file", is_hidden = status.is_hidden, entity_tag = entity_tag_from_status(status), name = name, file = file, count_places = status.hard_link_count, make_separate = make_separate,
				is_same_place = function(other) return known_places[other] == full end,
				remove = function(told)
					ask("remove", { full, disk_work.to_value(latest.status) }, true, told, function()
						identities.removed(full)
						told(results.success_without_value)
					end)
					return { cancel = function() end }
				end,
				rename = function(to, told) return rename_beside(full, name, latest.status, to, told, function(there, now) told(results.success(M.placed(there, to, now))) end) end,
				move_to = function(place, told) return move(full, latest.status, place, told, function(to, now) told(results.success(M.placed(to, place.name, now))) end) end } --: is(own, folders.PlacedFile)
			known_places[own] = full
			return own
		end

		function M.subfolder(full, name, status)
			--: is(full, String)
			--: is(name, String)
			--: is(status, Status)
			--: returns(folders.Subfolder)
			local known = { identity = identities.get_identity(full), status = status } --: is(known, KnownFolder)
			local own = folders.subfolder(name, M.folder({ discriminator = "listed", path = full, status = status }), { is_hidden = status.is_hidden, changed_at_unix_seconds = status.mtime + status.mtime_ns / 1e9, entity_tag = entity_tag_from_status(status), is_same_as = function(other)
				local known_other = known_folders[other]
				return known_other ~= nil and known_other.identity == known.identity and disk_work.is_same(known_other.status, status)
			end, is_same_place = function(other)
				local place = places[other]
				return place ~= nil and place.path == full
			end,
				remove_if_empty = function(told)
					ask("remove_folder", { full, disk_work.to_value(status) }, true, told, function()
						identities.removed(full)
						told(results.success_without_value)
					end)
					return { cancel = function() end }
				end,
				rename = function(to, told) return rename_beside(full, name, status, to, told, function(there, now) told(results.success(M.subfolder(there, to, now))) end) end,
				move_to = function(place, told) return move(full, status, place, told, function(to, now) told(results.success(M.subfolder(to, place.name, now))) end) end })
			known_folders[own] = known
			places[own] = { discriminator = "listed", path = full, status = status }
			return own
		end

		-- Of what is neither a file nor a folder.
		local function removable(full, status)
			--: is(full, String)
			--: is(status, Status)
			--: returns(Function({ results.ResultCallback(Nothing) }, { Running }))
			return function(told) return change("remove", { full, disk_work.to_value(status) }, told) end
		end

		local function follow(where)
			--: is(where, Where)
			--: returns(Optional(Function({ results.Follower(String) }, { Running })))
			local path, watch = where.path, options.watch
			if not watch then return nil end
			return function(follower)
				local steady, stop, is_over, is_first = results.steady(follower), nil, false, true
				--: is(stop, Optional(Function({}, {})))
				local function begin_again()
					--: returns()
					if is_over then return end
					local own, why = watch(path, function(what, name)
						if is_over then return end
						if what == "gone" or what == "went" and name == "" then
							if stop then stop() end
							steady.interrupted("the folder no longer exists")
							return tools.schedule(begin_again, tools.now_ms() + LOOK_AGAIN_MS)
						elseif what == "lost" then
							steady.interrupted("there were too many changes at once")
							return steady.started({ can_have_missed_events = true })
						end
						-- Not what is being written, which gets another name once it's there; nor the folder itself.
						if name ~= "" and not name:find("^%..*%.part%-%x+$") then steady.on_event(name) end
					end)
					if not own then
						steady.interrupted(why or "changes can't be watched")
						return tools.schedule(begin_again, tools.now_ms() + LOOK_AGAIN_MS)
					end
					stop = own
					local function start_telling()
						if is_over or stop ~= own then return end
						steady.started({ can_have_missed_events = not is_first })
						is_first = false
					end
					if where.discriminator == "outermost" then return start_telling() end
					-- It was found by its path.
					ask("is_there", { path, disk_work.to_value(where.status) }, false, function(trouble)
						if is_over or stop ~= own then return end
						own()
						stop = nil
						steady.interrupted(results.error_message_from_result(trouble))
						tools.schedule(begin_again, tools.now_ms() + LOOK_AGAIN_MS)
					end, start_telling)
				end
				tools.schedule(begin_again, tools.now_ms())
				return { cancel = function()
					is_over = true
					tools.schedule(begin_again, nil)
					local own = stop
					if own then own() end
				end }
			end
		end

		function M.folder(where)
			--: is(where, Where)
			--: returns(folders.Folder)
			local path, was = folder_values(where)
			local function adding(name)
				--: is(name, String)
				--: returns(Function({ results.ResultCallback(folders.NewFileWriting) }, { Running }))
				return beginning("begin", { path, was, name }, function(now)
					--: is(now, Status)
					return M.placed(below(where, name), name, now)
				end)
			end
			local function entry_of(name, status, leads_to)
				--: is(name, String); is(status, Status); is(leads_to, String)
				--: returns(folders.Entry)
				local full, met = below(where, name), options.met
				if met then met(full, status) end
				if status.file_type == "file" then return M.placed(full, name, status) end
				if status.file_type == "dir" then return M.subfolder(full, name, status) end
				if status.file_type == "link" then return { discriminator = "link", is_hidden = status.is_hidden, entity_tag = entity_tag_from_status(status), name = name, link_target = leads_to, remove = removable(full, status) } end
				return { discriminator = "other", is_hidden = status.is_hidden, entity_tag = entity_tag_from_status(status), name = name, remove = removable(full, status) }
			end
			local function entry(one)
				--: is(one, Value)
				--: returns(Optional(folders.Entry))
				local status = disk_work.to_status(one)
				local name, leads_to = nil, nil
				--: is(name, Optional(Value)); is(leads_to, Optional(Value))
				if type(one) ~= "table" then name = nil
				elseif one.discriminator == "fields" then name, leads_to = one.fields.name, one.fields.leads_to
				else name = nil end
				if not status or type(name) ~= "string" then return nil end
				return entry_of(name, status, type(leads_to) == "string" and leads_to or "")
			end
			local function outline(told)
				--: is(told, Function({ Optional(Outline), String }, {}))
				--: returns()
				ask("list", { path, was }, false, function(trouble) told(nil, results.error_message_from_result(trouble)) end, function(values)
					local found = values[1]
					local packed = type(found) == "table" and found.discriminator == "items" and found.items or {} --: is(packed, List(Value))
					local names, marks, is_folder, sizes, times, hidden = {}, {}, {}, {}, {}, {}
					--: is(names, List(String)); is(marks, List(String)); is(is_folder, Map(Number, Boolean)); is(sizes, Map(Number, Number)); is(times, Map(Number, Number)); is(hidden, Map(Number, Boolean))
					local own = { names = names, marks = marks, is_folder = is_folder, sizes = sizes, changed_at_unix_seconds_by_index = times, hidden = hidden, entry = function(i)
						local name, mark = names[i], marks[i]
						if not name or not mark then return nil end
						return entry_of(name, disk_work.from_text(mark))
					end } --: is(own, Outline)
					local at = 0
					local function go_on()
						--: returns()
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
							if tools.now_ms() >= until_ms and at < #packed then return tools.schedule(function() go_on() end, tools.now_ms()) end
						end
						told(own, "")
					end
					go_on()
				end)
			end
			local function glance(most, told)
				--: is(most, Number); is(told, Function({ Optional(FolderSummary), String }, {}))
				--: returns()
				ask("glance", { path, was, most }, false, function(trouble) told(nil, results.error_message_from_result(trouble)) end, function(values)
					local count, names = values[1], {} --: is(names, List(String))
					for i, one in ipairs(values) do if i > 1 and type(one) == "string" then names[#names + 1] = one end end
					local own = { count = type(count) == "number" and count or 0, names = names } --: is(own, FolderSummary)
					told(own, "")
				end)
			end
			local own = {
				find_one = function(name, told)
					if folders.problem_of_name(name) then return results.deliver_later(tools, told, results.success(nil)) end
					return looking(function(tell)
						ask("find_one", { path, was, name }, false, tell, function(values) tell(results.success(entry(values[1] or NONE))) end)
					end, told)
				end,
				list = function(told)
					return looking(function(tell)
						ask("list", { path, was }, false, tell, function(values)
							local found = values[1]
							local packed = type(found) == "table" and found.discriminator == "items" and found.items or {} --: is(packed, List(Value))
							-- In parts, since what is kept of an entry while it can be used is about 5 KB, and making one takes some 25 µs: a part ends after TURN_MS, so that a folder
							-- with many names doesn't hold up everything else. from: where in the i-th packed text it goes on; values: that text unpacked.
							local function part(i, from, values)
								--: is(i, Number); is(from, Number); is(values, Optional(List(Value)))
								--: returns(results.Success(results.ListPage(folders.Entry)))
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
										return results.list_page_result(items, function(next_told) return results.deliver_later(tools, next_told, part(i, at + 1, all)) end)
									end
								end
								if i >= #packed then return results.list_page_result(items, nil) end
								return results.list_page_result(items, function(next_told) return results.deliver_later(tools, next_told, part(i + 1, 1, nil)) end)
							end
							tell(part(1, 1, nil))
						end)
					end, told)
				end,
				add_file = function(file, told) return checked(file.name, told, function() return files.write_whole(adding(file.name), file.content, PIECE, told) end) end,
				add_file_in_pieces = function(file, told) return checked(file.name, told, function() return adding(file.name)(told) end) end,
				add_same_file = function(placed, told)
					return checked(placed.name, told, function()
						local known, full = known_files[placed.file], below(where, placed.name)
						if not known then return results.deliver_later(tools, told, results.failed("that file isn't on a local disk")) end
						ask("add_name", { known.path, disk_work.to_value(known.status), path, was, placed.name }, true, told, function(values)
							local now = disk_work.to_status(values[1])
							if now then told(results.success(M.placed(full, placed.name, now))) end
						end)
						return { cancel = function() end }
					end)
				end,
				add_folder = function(name, told)
					return checked(name, told, function()
						ask("add_folder", { path, was, name }, true, told, function(values)
							local now = disk_work.to_status(values[1])
							if now then told(results.success(M.subfolder(below(where, name), name, now))) end
						end)
						return { cancel = function() end }
					end)
				end,
				add_link = function(link, told)
					return checked(link.name, told, function()
						ask("add_link", { path, was, link.name, link.link_target }, true, told, function(values)
							local now = disk_work.to_status(values[1])
							if not now then return end
							local made = { discriminator = "link", entity_tag = entity_tag_from_status(now), name = link.name, link_target = link.link_target, remove = removable(below(where, link.name), now) } --: is(made, folders.Link)
							told(results.success(made))
						end)
						return { cancel = function() end }
					end)
				end,
				follow_changes = follow(where),
			} --: is(own, folders.Folder)
			places[own], outlines[own] = where, { outline = outline, glance = glance }
			return own
		end

		return M.folder({ discriminator = "outermost", path = outermost })
	end

	-- losses: as in folder.copy_folder. Reports how many files are copied, and for a single one, the bytes. takes: moves it, for places that `move_to` can't reach, as disk_work's begin_copy has it
	local function copy(entry, place, told, takes)
		--: is(takes, Optional(Boolean))
		--: is(entry, OneOf(folders.PlacedFile, folders.Subfolder)); is(place, folders.EntryDestination)
		--: is(told, results.ResultCallback(results.WithDataLosses(results.NoValue)))
		--: returns(Optional(Running))
		local where, from, before = places[place.folder], nil, nil --: is(from, Optional(String)); is(before, Optional(Status))
		if entry.discriminator == "file" then
			local known = known_files[entry.file]
			if known then from, before = known.path, known.status end
		else
			local own, known = places[entry], known_folders[entry]
			if own and known then from, before = own.path, known.status end
		end
		if not from or not before or not where then return nil end
		local path, status = from, before
		local disk, steps, is_stopped = start(), results.steps_with_progress(), false
		disk.acquire()
		local function finish(result)
			--: is(result, results.Result(results.WithDataLosses(results.NoValue)))
			--: returns()
			disk.release()
			told(result)
		end
		local function fail(why)
			--: is(why, Optional(String))
			--: returns()
			finish(why and results.failed(why) or { discriminator = "unclear", error_message = "the process for disk access ended unexpectedly" })
		end
		local was = where.discriminator == "listed" and disk_work.to_value(where.status) or disk_work.OUTERMOST --: is(was, Value)
		disk.ask("begin_copy", { path, disk_work.to_value(status), where.path, was, place.name, takes == true }, function(begun, why)
			local id = begun and begun[1]
			if not id then return fail(why) end
			local is_late = false
			local function go_on()
				--: returns()
				if is_stopped and not is_late then
					return disk.ask("stop_copying", { id }, function() finish({ discriminator = "stopped" }) end)
				end
				disk.ask("go_on_copying", { id }, function(got, trouble)
					if not got then return fail(trouble) end
					local files_done, bytes, lost, losses = got[2], got[3], got[5], {} --: is(losses, List(results.DataLoss))
					if type(files_done) == "number" and type(bytes) == "number" then
						steps.report_progress(entry.discriminator == "file" and { completed_count = bytes, total = status.size, unit = "bytes" } or { completed_count = files_done, total = nil, unit = "files" })
					end
					if got[1] ~= true then
						is_late = got[4] == true
						return go_on()
					end
					if type(lost) == "table" then
						for _, one in ipairs(lost.discriminator == "items" and lost.items or {}) do
							local f = type(one) == "table" and one.discriminator == "fields" and one.fields or {} --: is(f, Map(String, Value))
							local what, cause = f.what, f.why
							if type(what) == "string" and type(cause) == "string" then losses[#losses + 1] = { lost_item_description = what, reason = cause } end
						end
					end
					finish(results.with_losses(results.success_without_value.value, losses))
				end)
			end
			go_on()
		end)
		return { cancel = function() is_stopped = true end, follow_progress = steps.operation.follow_progress }
	end

	-- As space_use.walk, in the process of the disk. With what it has so far every USES_MS, as that is all that it keeps.
	local function measure(path, share, most_depth, hear)
		--: is(path, String); is(share, Number); is(most_depth, Number); is(hear, Function({ space_use.State }, {}))
		--: returns(Function({}, {}))
		local disk, is_over, told_at = start(), false, options.now_ms()
		-- What the disk's process calls the pass while it has one.
		local measured = nil --: is(measured, Optional(Value))
		disk.acquire()
		local function finish(state)
			--: is(state, space_use.State)
			--: returns()
			if is_over then return end
			is_over = true
			disk.release()
			hear(state)
		end
		local function fail(why)
			--: is(why, Optional(String))
			--: returns()
			finish({ entries = {}, files = 0, bytes = 0, is_finished = true, error_message = why or "the process for disk access ended unexpectedly" })
		end
		disk.ask("begin_measure", { path, disk_work.OUTERMOST, share, most_depth }, function(begun, why)
			local id = begun and begun[1]
			if not id then return fail(why) end
			if is_over then return disk.ask("stop_measuring", { id }, function() end) end
			measured = id
			local function go_on()
				--: returns()
				local with_uses = options.now_ms() - told_at >= USES_MS
				disk.ask("go_on_measuring", { id, with_uses }, function(got, trouble)
					if is_over then return end
					if not got then return fail(trouble) end
					local files_seen, bytes, packed = got[2], got[3], got[4]
					if type(packed) ~= "string" or type(files_seen) ~= "number" or type(bytes) ~= "number" then return go_on() end
					local uses, all = {}, apart_values.unpacked(packed) --: is(uses, List(space_use.DiskUsageEntry))
					for i = 1, #all - 6, 7 do
						local key, is_folder, own, files_in, unknown, smaller_count, smaller_bytes = all[i], all[i + 1], all[i + 2], all[i + 3], all[i + 4], all[i + 5], all[i + 6]
						if type(key) == "string" and type(own) == "number" and type(files_in) == "number" and type(unknown) == "number" and type(smaller_count) == "number" and type(smaller_bytes) == "number" then
							uses[#uses + 1] = { key = key, is_folder = is_folder == true, bytes = own, files = files_in, unknown = unknown, smaller_count = smaller_count, smaller_bytes = smaller_bytes }
						end
					end
					local state = { entries = uses, files = files_seen, bytes = bytes, is_finished = got[1] == true, error_message = nil } --: is(state, space_use.State)
					if state.is_finished then return finish(state) end
					-- Asked before they are heard, and without them: the disk's process answers when a step's time has passed, and goes on by itself meanwhile.
					told_at = options.now_ms()
					go_on()
					hear(state)
					-- From here, so that hearing them takes at most as long as not hearing them, however many there are.
					told_at = options.now_ms()
				end)
			end
			go_on()
		end)
		return function()
			if is_over then return end
			is_over = true
			-- Before the process is let go, so that it's the one that hears it: the pass goes on by itself there.
			if measured then disk.ask("stop_measuring", { measured }, function() end) end
			disk.release()
		end
	end

	local all = { copy = copy, measure = measure, get_folder = function(path)
		--: is(path, String)
		return on(start(), path)
	end, outline = function(path, told)
		--: is(path, String); is(told, Function({ Optional(Outline), String }, {}))
		local own = outlines[on(start(), path)]
		if own then own.outline(told) end
	end, read_folder_summary = function(path, most, told)
		--: is(path, String); is(most, Number); is(told, Function({ Optional(FolderSummary), String }, {}))
		local own = outlines[on(start(), path)]
		if own then own.glance(most, told) end
	end, move_all = function(from, to, items, told)
		--: is(from, String); is(to, String); is(items, List(folders.ToMove)); is(told, Function({ List(folders.MovedItem), String }, {}))
		local asked = {} --: is(asked, List(Value))
		for _, one in ipairs(items) do asked[#asked + 1], asked[#asked + 2], asked[#asked + 3] = one.name, one.version_tag, one.to_name end
		start().ask("rename_all", { from, disk_work.OUTERMOST, to, disk_work.OUTERMOST, apart_values.packed(asked) }, function(values, why)
			local packed, ended = values and values[1], values and values[2]
			local out = {} --: is(out, List(folders.MovedItem))
			if type(packed) ~= "string" then return told(out, why or "the process for disk access ended unexpectedly") end
			local texts = apart_values.unpacked(packed)
			for i = 1, #texts, 2 do
				local name, mark = texts[i], texts[i + 1]
				if type(name) == "string" and type(mark) == "string" then out[#out + 1] = { name = name, version_tag = mark } end
			end
			told(out, type(ended) == "string" and ended or "")
		end)
	end, close = close } --: is(all, DiskFolders)
	return all
end
