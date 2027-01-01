-- The part that all archive formats share: presents a File as a Folder. Every change writes a new File. For formats that store files with paths.
--
--   archive({ tools, codec }) -> a Format of lua/files/container_formats.lua. The codec implements one format:
--     name, recognize: as in the Format
--     list(steps, file, fail, next_): next_(listing), with everything at once. Item: path: as stored; items that lead outside aren't shown. file_id: equal for entries that are the
--       same file. items: in the order of unpacking
--     content(file, item) -> read_part as in a File, and unpacks_before_bytes
--     write(steps, job, fail, next_): nil if the format can't be written. next_(writer). job.kept: the items that stay, with a new path or is_program if those change. job.new: the added
--       item, with its content if that's available as a whole. Otherwise the content goes through writer.piece(text), which returns what to write
--       before: everything up to the new content; after(): everything behind it. A Segment is a range of the old file, or a text. size_bytes: the total size, if known in advance
--     needs_size: the size of new content must be known first. takes_pieces: false if the whole content must be known before anything is written. has_links, has_programs, has_same_files:
--       what can be added
--
-- Everything fails if others have replaced the File. Returned objects stay valid through changes made here.
-- A Writing into an archive doesn't block other changes. It fails at the end if there were any, because it would undo them.
local files = require("files.file")
local folders = require("folders.folder")
local container_formats = require("files.container_formats")
local path_locations = require("folders.path_locations")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Item = { path = String, discriminator = OneOf("file", "folder", "link", "other"), size_bytes = Optional(Number), changed_at_unix_seconds = Optional(Number), is_program = Optional(Boolean), leads_to = Optional(String), file_id = Optional(String) }
--: Listing = { items = List(Item), problems = List(String), loses_if_changed = List(results.DataLoss) }
--: Content = { read_part = Function({ files.Range, results.ResultCallback(String) }, { Running }), unpacks_before_bytes = Optional(Number) }
--: Kept = { item = Item, path = Optional(String), is_program = Optional(Boolean) }
--: New = { path = String, discriminator = OneOf("file", "folder", "link"), leads_to = Optional(String), same_as = Optional(Item), is_program = Boolean, size_bytes = Optional(Number), content = Optional(String) }
--: Job = { file = files.File, listing = Listing, kept = List(Kept), new = Optional(New) }
--: Segment = { from_byte = Number, count_bytes = Number, text = Optional(String) }
--: Writer = { before = List(Segment), piece = Function({ String }, { String }), after = Function({}, { List(Segment) }), size_bytes = Optional(Number) }
--: Codec = { name = String, needs_size = Boolean, takes_pieces = Boolean, has_links = Boolean, has_programs = Boolean, has_same_files = Boolean, recognize = Function({ files.File, results.ResultCallback(Boolean) }, { Running }), list = Function({ results.OperationSequence, files.File, Function({ results.ErrorResult }, {}), Function({ Listing }, {}) }, {}), content = Function({ files.File, Item }, { Content }), write = Optional(Function({ results.OperationSequenceWithProgress, Job, Function({ results.ErrorResult }, {}), Function({ Writer }, {}) }, {})) }
--: Options = { tools = results.EventLoop, codec = Codec }
-- A Writing whose result type isn't fixed yet
--: Raw = { write = Function({ String, results.ResultCallback(Nothing) }, { Running }), finish = Function({ Function({ results.ErrorResult }, {}), Function({}, {}) }, { Running }), give_up = Function({ results.ResultCallback(Nothing) }, { Running }) }
-- The current content by clean path. places: the paths of each file_id
--: Latest = { version = Number }
--: State = { file = files.File, listing = Listing, found = Map(String, Item), is_folder = Set(String), names = Map(String, List(String)), places = Map(String, List(String)), problems = List(String) }

-- Bytes per read or write.
local PIECE = 4 * 2 ^ 20
M.MOST_ITEMS = 2 ^ 20

function M.text(text)
	--: is(text, String)
	--: returns(Segment)
	return { from_byte = 0, count_bytes = #text, text = text }
end
function M.create_range_segment(from_byte, count_bytes)
	--: is(from_byte, Number); is(count_bytes, Number)
	--: returns(Segment)
	return { from_byte = from_byte, count_bytes = count_bytes, text = nil }
end

-- Normalizes a path: "" for the archive itself, or nil and why it can't be represented.
function M.clean(path)
	--: is(path, String)
	--: returns(Optional(String), Optional(String))
	if path:sub(1, 1) == "/" then return nil, "is outside of the archive" end
	if path:find("%z") then return nil, "has an invalid name" end
	local parts = {}
	--: is(parts, List(String))
	for part in path:gmatch("[^/]+") do
		if part == ".." then return nil, "is outside of the archive" end
		if part ~= "." then parts[#parts + 1] = part end
	end
	return table.concat(parts, "/"), nil
end

local function above(path)
	--: is(path, String)
	--: returns(String)
	return path:match("^(.*)/") or ""
end
local function name_of(path)
	--: is(path, String)
	--: returns(String)
	return path:match("[^/]*$") or path
end

local function state_of(file, listing)
	--: is(file, files.File)
	--: is(listing, Listing)
	--: returns(State)
	local found, is_folder, names, places, problems = {}, {}, {}, {}, {}
	--: is(found, Map(String, Item)); is(is_folder, Set(String)); is(names, Map(String, List(String))); is(places, Map(String, List(String))); is(problems, List(String))
	for _, problem in ipairs(listing.problems) do problems[#problems + 1] = problem end
	local paths, is_there = {}, {}
	--: is(paths, List(String)); is(is_there, Set(String))
	local function add(path)
		--: is(path, String)
		--: returns()
		if is_there[path] then return end
		is_there[path] = true
		local beside = names[above(path)] or {}
		beside[#beside + 1] = name_of(path)
		names[above(path)] = beside
	end
	local function add_folder(path)
		--: is(path, String)
		--: returns()
		while path ~= "" and not is_folder[path] do
			is_folder[path] = true
			add(path)
			path = above(path)
		end
	end
	for _, item in ipairs(listing.items) do
		local path, error_message = M.clean(item.path)
		if not path then problems[#problems + 1] = ("%q "):format(item.path) .. (error_message or "can't be shown")
		elseif item.discriminator == "folder" then add_folder(path)
		elseif path == "" then problems[#problems + 1] = "an entry has no name"
		else
			-- The last one counts, as when unpacking in order.
			if found[path] then problems[#problems + 1] = path .. " occurs more than once; only the last one is shown" end
			found[path] = item
			add_folder(above(path))
			add(path)
			paths[#paths + 1] = path
		end
	end
	for _, path in ipairs(paths) do
		if is_folder[path] and found[path] then
			problems[#problems + 1] = path .. " exists both as a folder and as something else; only the folder is shown"
			found[path] = nil
		end
	end
	for path, item in pairs(found) do
		local id = item.file_id
		if id then
			local all = places[id] or {}
			all[#all + 1] = path
			places[id] = all
		end
	end
	for _, all in pairs(places) do table.sort(all) end
	return { file = file, listing = listing, found = found, is_folder = is_folder, names = names, places = places, problems = problems }
end

-- Passes on all segments, one piece at a time.
local function pour(steps, file, segments, total, take, fail, next_)
	--: is(steps, results.OperationSequenceWithProgress)
	--: is(file, files.File)
	--: is(segments, List(Segment))
	--: is(total, Optional(Number))
	--: is(take, Function({ String, results.ResultCallback(Nothing) }, { Running }))
	--: is(fail, Function({ results.ErrorResult }, {}))
	--: is(next_, Function({}, {}))
	--: returns()
	-- Adjacent segments are read together, and short ones are combined.
	local merged = {}
	--: is(merged, List(Segment))
	for _, segment in ipairs(segments) do
		local last, text = merged[#merged], segment.text
		if last and not last.text and not text and last.from_byte + last.count_bytes == segment.from_byte then last.count_bytes = last.count_bytes + segment.count_bytes
		elseif segment.count_bytes > 0 then merged[#merged + 1] = { from_byte = segment.from_byte, count_bytes = segment.count_bytes, text = text } end
	end
	local index, done, waiting, waiting_bytes = 1, 0, {}, 0
	--: is(waiting, List(String))
	local go_on
	local function hand_over(after)
		--: is(after, Function({}, {}))
		--: returns()
		local piece = table.concat(waiting)
		waiting, waiting_bytes = {}, 0
		steps.set_current_operation(take(piece, function(taken)
			if taken.discriminator ~= "done" then return fail(taken) end
			done = done + #piece
			steps.report_progress({ completed_count = done, total_count = total, unit = "bytes" })
			after()
		end))
	end
	function go_on()
		if steps.is_canceled() then return fail({ discriminator = "stopped" }) end
		while true do
			if waiting_bytes >= PIECE then return hand_over(go_on) end
			local segment = merged[index]
			if not segment then
				if waiting_bytes > 0 then return hand_over(next_) end
				return next_()
			end
			local text = segment.text
			if text then
				waiting[#waiting + 1], waiting_bytes, index = text, waiting_bytes + #text, index + 1
			else
				local count = math.min(PIECE, segment.count_bytes)
				return steps.set_current_operation(file.read_part({ from_byte = segment.from_byte, byte_count = count }, function(part)
					if part.discriminator ~= "done" then return fail(part) end
					if #part.value ~= count then return fail(results.failed("the archive is incomplete")) end
					waiting[#waiting + 1], waiting_bytes = part.value, waiting_bytes + count
					segment.from_byte, segment.count_bytes = segment.from_byte + count, segment.count_bytes - count
					if segment.count_bytes == 0 then index = index + 1 end
					go_on()
				end))
			end
		end
	end
	go_on()
end

local function writing_of(raw, make)
	--: is(raw, Raw)
	--: is(make, Function({}, { T }))
	--: returns(results.ContentWriter(T))
	return { write = raw.write, finish = function(callback)
		return raw.finish(callback, function() callback(results.success(make())) end)
	end, cancel = raw.give_up }
end

local function look_inside(options, archive_file, listing)
	--: is(options, Options)
	--: is(archive_file, files.File)
	--: is(listing, Listing)
	--: returns(container_formats.FolderContent)
	local tools, codec, places = options.tools, options.codec, path_locations.create_path_locations()
	local own = {}
	local now = state_of(archive_file, listing)
	for _, all in pairs(now.places) do for _, path in ipairs(all) do if all[1] and path ~= all[1] then places.record_hard_link(path, all[1]) end end end
	local write = codec.write
	local can_change = write ~= nil and (archive_file.replace ~= nil or archive_file.replace_in_chunks ~= nil)
	local can_write_pieces = write ~= nil and codec.takes_pieces and archive_file.replace_in_chunks ~= nil and (codec.needs_size or not archive_file.is_size_needed_first)

	local loses = {}
	--: is(loses, List(results.DataLoss))
	for _, data_loss in ipairs(archive_file.data_losses_on_change) do loses[#loses + 1] = data_loss end
	for _, data_loss in ipairs(listing.loses_if_changed) do loses[#loses + 1] = data_loss end

	-- Changes run one at a time, because they all replace the same file.
	local queue, is_busy = {}, false
	--: is(queue, List(Function({ Function({}, {}) }, {})))
	local function work()
		local first = queue[1]
		if is_busy or not first then return end
		is_busy = true
		table.remove(queue, 1)
		first(function()
			is_busy = false
			tools.schedule(work, tools.now_ms())
		end)
	end

	-- The number of the change that last put something at a path. The archive itself has nothing that distinguishes two files of the same size.
	local came_at, changes = {}, 0
	--: is(came_at, Map(String, Number))
	local function came(path)
		--: is(path, String)
		--: returns()
		changes = changes + 1
		came_at[path] = changes
	end
	-- Includes the original version of the archive, because the numbers start again whenever the archive is opened.
	local at_first = archive_file.version or ("%.0f %.9f"):format(archive_file.size_bytes or 0, archive_file.changed_at_unix_seconds or 0)
	local function entity_tag_from_version(version)
		--: is(version, Number)
		--: returns(String)
		return ("%s %.0f"):format(at_first, version)
	end
	-- The item at this path, if it's still the one that was returned.
	local function still(path, version)
		--: is(path, String)
		--: is(version, Number)
		--: returns(Optional(Item), Optional(String))
		local item = now.found[path]
		if item and (came_at[path] or 0) == version then return item, nil end
		return nil, name_of(path) .. " has changed since it was loaded"
	end
	-- Why this isn't the folder that was returned, or nil. version: nil for the outermost, which always exists
	local function problem_of_folder(path, version)
		--: is(path, String)
		--: is(version, Optional(Number))
		--: returns(Optional(String))
		if not version then return nil end
		if not now.is_folder[path] then return name_of(path) .. " no longer exists" end
		if (came_at[path] or 0) ~= version then return name_of(path) .. " has changed since it was loaded" end
		return nil
	end
	-- The versions of all returned objects, to recognize them. The outermost folder has none.
	local folder_versions = weak_map() --: is(folder_versions, Map(folders.Folder, Number))
	local file_versions = weak_map() --: is(file_versions, Map(files.File, Number))

	local function take_over(steps, new, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(new, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		codec.list(steps, new, function(trouble) fail({ discriminator = "unclear", error_message = "it was written, but can't be read back: " .. results.error_message_from_result(trouble) }) end, function(listed)
			now = state_of(new, listed)
			next_()
		end)
	end
	local function replace(steps, segments, fail, next_)
		--: is(steps, results.OperationSequenceWithProgress)
		--: is(segments, List(Segment))
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns()
		local file, total = now.file, 0
		for _, segment in ipairs(segments) do total = total + segment.count_bytes end
		local in_pieces, whole = file.replace_in_chunks, file.replace
		if whole and (total <= PIECE or not in_pieces) then
			local problem = files.find_size_error(total)
			if problem then return fail(results.failed("the archive can't be written in parts here: " .. problem)) end
			local parts = {}
			--: is(parts, List(String))
			return pour(steps, file, segments, total, function(piece, callback)
				parts[#parts + 1] = piece
				return results.deliver_later(tools, callback, results.success_without_value)
			end, fail, function()
				steps.set_current_operation(whole(table.concat(parts), function(result) if result.discriminator == "done" then take_over(steps, result.value, fail, next_) else fail(result) end end))
			end)
		end
		if not in_pieces then return fail(results.failed("the archive is read-only")) end
		steps.set_current_operation(in_pieces({ size_bytes = total }, function(begun)
			if begun.discriminator ~= "done" then return fail(begun) end
			local writing = begun.value
			local function give_up(trouble)
				--: is(trouble, results.ErrorResult)
				--: returns()
				writing.cancel(function() fail(trouble) end)
			end
			pour(steps, file, segments, total, writing.write, give_up, function()
				steps.set_current_operation(writing.finish(function(result) if result.discriminator == "done" then take_over(steps, result.value, fail, next_) else give_up(result) end end))
			end)
		end))
	end

	local function joined(all, more)
		--: is(all, List(Segment)); is(more, List(Segment))
		--: returns(List(Segment))
		for _, segment in ipairs(more) do all[#all + 1] = segment end
		return all
	end
	-- edit() -> the items that stay and the new one, or nil and why it isn't possible. next_: called once the archive is replaced
	local function change(edit, callback, next_)
		--: is(edit, Function({}, { Optional(List(Kept)), Optional(New), Optional(String) }))
		--: is(callback, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({}, {}))
		--: returns(Running)
		local steps = results.create_operation_sequence_with_progress()
		queue[#queue + 1] = function(done)
			local function fail(trouble)
				--: is(trouble, results.ErrorResult)
				--: returns()
				done()
				callback(trouble)
			end
			if steps.is_canceled() then return fail({ discriminator = "stopped" }) end
			local kept, new, error_message = edit()
			if not kept or not write then return fail(results.failed(error_message or "this archive can't be changed")) end
			write(steps, { file = now.file, listing = now.listing, kept = kept, new = new }, fail, function(writer)
				replace(steps, joined(writer.before, writer.after()), fail, function()
					if new then came(new.path) end
					done()
					next_()
				end)
			end)
		end
		tools.schedule(work, tools.now_ms())
		return steps.operation
	end

	local function all_kept(but)
		--: is(but, Optional(String))
		--: returns(List(Kept))
		local kept = {}
		--: is(kept, List(Kept))
		for _, item in ipairs(now.listing.items) do if not but or M.clean(item.path) ~= but then kept[#kept + 1] = { item = item, path = nil, is_program = nil } end end
		return kept
	end
	local function is_there(path)
		--: is(path, String)
		--: returns(Boolean)
		return now.found[path] ~= nil or now.is_folder[path] ~= nil
	end
	-- Why nothing can be added there, or nil. path, version: of a folder
	local function problem_of(path, version, name)
		--: is(path, String); is(version, Optional(Number)); is(name, String)
		--: returns(Optional(String))
		local full = path == "" and name or path .. "/" .. name
		local problem = problem_of_folder(path, version)
		if problem then return problem end
		if is_there(full) then return name .. " already exists" end
		return nil
	end

	-- begin() -> the items that stay, or nil and why not
	local function writing_into(begin, new, fail_told, next_)
		--: is(begin, Function({}, { Optional(List(Kept)), Optional(String) }))
		--: is(new, New)
		--: is(fail_told, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ Raw }, {}))
		--: returns(Running)
		local steps, before, in_pieces = results.create_operation_sequence_with_progress(), now, now.file.replace_in_chunks
		local kept, why = begin()
		if codec.needs_size and not new.size_bytes then why = "this archive format needs the file's size in advance" end
		-- Results must come after this function has returned, but a codec may call back immediately.
		tools.schedule(function()
			if why or not kept or not write or not in_pieces then return fail_told(results.failed(why or "this archive can't be written in parts")) end
			write(steps, { file = before.file, listing = before.listing, kept = kept, new = new }, fail_told, function(writer)
				steps.set_current_operation(in_pieces({ size_bytes = writer.size_bytes }, function(begun)
					if begun.discriminator ~= "done" then return fail_told(begun) end
					local outer, waiting, waiting_bytes, length = begun.value, {}, 0, 0
					--: is(waiting, List(String))
					local function flush(own_steps, fail, after)
						--: is(own_steps, results.OperationSequence)
						--: is(fail, Function({ results.ErrorResult }, {}))
						--: is(after, Function({}, {}))
						--: returns()
						if waiting_bytes == 0 then return after() end
						local piece = table.concat(waiting)
						waiting, waiting_bytes = {}, 0
						own_steps.set_current_operation(outer.write(piece, function(written) if written.discriminator == "done" then after() else fail(written) end end))
					end
					local writing = { write = function(piece, wrote)
						local own_steps = results.create_operation_sequence()
						length = length + #piece
						tools.schedule(function()
							decompressed_random_access.process_in_steps(tools, own_steps, piece, function(slice)
								local some = writer.piece(slice)
								waiting[#waiting + 1], waiting_bytes = some, waiting_bytes + #some
								return nil
							end, function()
								if own_steps.is_canceled() then return wrote({ discriminator = "stopped" }) end
								if waiting_bytes < PIECE then return wrote(results.success_without_value) end
								flush(own_steps, wrote, function() wrote(results.success_without_value) end)
							end)
						end, tools.now_ms())
						return own_steps.operation
					end, finish = function(finish_failed, finished)
						local own_steps = results.create_operation_sequence_with_progress()
						queue[#queue + 1] = function(done)
							local function fail(trouble)
								--: is(trouble, results.ErrorResult)
								--: returns()
								done()
								finish_failed(trouble)
							end
							if now ~= before then return fail(results.failed("the archive changed while the file was being written")) end
							if new.size_bytes and length ~= new.size_bytes then return fail(results.failed(("received %.0f bytes instead of %.0f"):format(length, new.size_bytes))) end
							flush(own_steps, fail, function()
								pour(own_steps, before.file, writer.after(), nil, outer.write, fail, function()
									own_steps.set_current_operation(outer.finish(function(result)
										if result.discriminator ~= "done" then return fail(result) end
										take_over(own_steps, result.value, fail, function()
											came(new.path)
											done()
											finished()
										end)
									end))
								end)
							end)
						end
						tools.schedule(work, tools.now_ms())
						return own_steps.operation
					end, give_up = function(gone) return outer.cancel(gone) end } --: is(writing, Raw)
					pour(steps, before.file, writer.before, nil, outer.write, function(trouble) outer.cancel(function() fail_told(trouble) end) end, function() next_(writing) end)
				end))
			end)
		end, tools.now_ms())
		return steps.operation
	end

	-- Only for paths that were just checked to be files.
	local function placed_there(path)
		--: is(path, String)
		--: returns(folders.FileEntry)
		return own.placed(path, assert((now.found[path])))
	end
	local function count_hard_links(item)
		--: is(item, Item)
		--: returns(Number)
		local all = item.file_id and now.places[item.file_id]
		return all and #all or 1
	end
	local function new_file(path, item, content, size_bytes)
		--: is(path, String)
		--: is(item, Optional(Item))
		--: is(content, Optional(String))
		--: is(size_bytes, Optional(Number))
		--: returns(New)
		return { path = path, discriminator = "file", leads_to = nil, same_as = nil, is_program = item ~= nil and item.is_program == true, size_bytes = content and #content or size_bytes, content = content }
	end
	local function without(path, latest)
		--: is(path, String)
		--: is(latest, Latest)
		--: returns(Function({}, { Optional(List(Kept)), Optional(String) }))
		return function()
			local item, error_message = still(path, latest.version)
			if not item then return nil, error_message end
			return all_kept(path), nil
		end
	end

	-- latest: shared with the FileEntry, so that it learns of changes made through this file.
	function own.file(path, item, latest)
		--: is(path, String)
		--: is(item, Item)
		--: is(latest, Latest)
		--: returns(files.File)
		-- Reading uses the archive as it was at this time.
		local state, content, version = now, codec.content(now.file, item), latest.version
		local kept_without = without(path, { version = version })
		local function read_part(range, callback)
			--: is(range, files.Range)
			--: is(callback, results.ResultCallback(String))
			--: returns(Running)
			if state ~= now then
				local there, error_message = still(path, version)
				if not there then return results.deliver_later(tools, callback, results.failed(error_message or "it no longer exists")) end
				state, content = now, codec.content(now.file, there)
			end
			return content.read_part(range, callback)
		end
		local count = count_hard_links(item)
		local function changed()
			latest.version = came_at[path] or 0
			return own.file(path, assert((now.found[path])), latest)
		end
		local file = { is_same_as = path_locations.never_same, size_bytes = item.size_bytes, changed_at_unix_seconds = item.changed_at_unix_seconds, is_program = item.is_program, unpacked_bytes_before_start = content.unpacks_before_bytes,
			data_losses_on_change = loses, read_part = read_part, read = function() error("it's set below") end } --: is(file, files.File)
		file.read = function(callback)
			local problem = item.size_bytes and files.find_size_error(item.size_bytes)
			if problem then return results.deliver_later(tools, callback, results.failed(problem)) end
			return files.read_whole_file(file, callback)
		end
		if can_change and count == 1 then
			file.replace = function(text, callback)
				return change(function()
					local kept, error_message = kept_without()
					return kept, new_file(path, item, text, nil), error_message
				end, callback, function() callback(results.success(changed())) end)
			end
			if can_write_pieces then
				file.is_size_needed_first = codec.needs_size
				file.replace_in_chunks = function(coming, callback) return writing_into(kept_without, new_file(path, item, nil, coming.size_bytes), callback, function(raw) callback(results.success(writing_of(raw, changed))) end) end
			end
		end
		if can_change and codec.has_programs and item.is_program ~= nil then
			file.set_is_program = function(whether, callback)
				return change(function()
					local there, error_message = still(path, version)
					if not there then return nil, nil, error_message end
					local kept = all_kept(nil)
					for _, one in ipairs(kept) do if one.item == there or one.item.file_id and one.item.file_id == there.file_id then one.is_program = whether end end
					return kept, nil, nil
				end, callback, function() callback(results.success(changed())) end)
			end
		end
		file_versions[file] = version
		return places.register_file(path, file)
	end

	local function removing(path, latest)
		--: is(path, String)
		--: is(latest, Latest)
		--: returns(Optional(Function({ results.ResultCallback(Nothing) }, { Running })))
		if not can_change then return nil end
		local kept_without = without(path, latest)
		return function(callback)
			return change(function()
				local kept, error_message = kept_without()
				return kept, nil, error_message
			end, callback, function()
				places.record_removal(path)
				callback(results.success_without_value)
			end)
		end
	end

	-- is_folder: includes its content. version: of the returned object. to_version: of the target folder; nil if that's the outermost, or for renaming in place
	local function rename(path, is_folder, version, to_folder, to_version, to_name, callback, next_)
		--: is(path, String)
		--: is(is_folder, Boolean)
		--: is(version, Number)
		--: is(to_folder, Optional(String))
		--: is(to_version, Optional(Number))
		--: is(to_name, String)
		--: is(callback, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ String }, {}))
		--: returns(Running)
		local to = to_folder == "" and to_name or (to_folder or "") .. "/" .. to_name
		return change(function()
			local problem = folders.find_name_error(to_name) or not to_folder and "the target folder isn't in this archive" or problem_of(to_folder or "", to_version, to_name)
			if problem then return nil, nil, problem end
			local item, why = nil, problem_of_folder(path, version)
			--: is(item, Optional(Item)); is(why, Optional(String))
			if not is_folder then item, why = still(path, version) end
			if why then return nil, nil, why end
			if is_folder and to:sub(1, #path + 1) == path .. "/" then return nil, nil, name_of(path) .. " can't be moved into itself" end
			local kept = all_kept(nil)
			for _, one in ipairs(kept) do
				local clean = M.clean(one.item.path)
				if clean == path then one.path = to elseif clean and is_folder and clean:sub(1, #path + 1) == path .. "/" then one.path = to .. clean:sub(#path + 1) end
			end
			return kept, nil, nil
		end, callback, function()
			places.record_rename(path, to)
			for _, all in ipairs({ now.found, now.is_folder }) do for there in pairs(all) do if there == to or there:sub(1, #to + 1) == to .. "/" then came(there) end end end
			next_(to)
		end)
	end

	function own.placed(path, item)
		--: is(path, String)
		--: is(item, Item)
		--: returns(folders.FileEntry)
		local latest = { version = came_at[path] or 0 } --: is(latest, Latest)
		local file, count, kept_without = own.file(path, item, latest), count_hard_links(item), without(path, latest)
		local placed = { discriminator = "file", entity_tag = entity_tag_from_version(latest.version), name = name_of(path), file = file, has_same_path = path_locations.never_same, known_hard_link_count = count, remove = removing(path, latest) } --: is(placed, folders.FileEntry)
		if can_change then
			placed.rename = function(to, callback) return rename(path, false, latest.version, above(path), nil, to, callback, function(there) callback(results.success(placed_there(there))) end) end
			placed.move_to = function(place, callback) return rename(path, false, latest.version, places.find_folder_path(place.folder), folder_versions[place.folder], place.name, callback, function(there) callback(results.success(placed_there(there))) end) end
			if count > 1 then
				placed.break_hard_link = function(callback)
					local steps = results.create_operation_sequence_with_progress()
					steps.set_current_operation(file.read(function(content)
						if content.discriminator ~= "done" then return callback(content) end
						steps.set_current_operation(change(function()
							local kept, error_message = kept_without()
							return kept, new_file(path, item, content.value, nil), error_message
						end, callback, function()
							places.record_removal(path)
							callback(results.success(placed_there(path)))
						end))
					end))
					return steps.operation
				end
			end
		end
		return places.register_file_entry(path, placed)
	end

	function own.subfolder(path)
		--: is(path, String)
		--: returns(folders.Subfolder)
		local name, version = name_of(path), came_at[path] or 0
		local more = { entity_tag = entity_tag_from_version(version), is_same_as = path_locations.never_same, has_same_path = path_locations.never_same } --: is(more, folders.SubfolderOnlyFields)
		if can_change then
			more.remove_if_empty = function(callback)
				return change(function()
					local problem = problem_of_folder(path, version)
					if problem then return nil, nil, problem end
					if now.names[path] then return nil, nil, name .. " isn't empty" end
					return all_kept(path), nil, nil
				end, callback, function()
					places.record_removal(path)
					callback(results.success_without_value)
				end)
			end
			more.rename = function(to, callback) return rename(path, true, version, above(path), nil, to, callback, function(there) callback(results.success(own.subfolder(there))) end) end
			more.move_to = function(place, callback) return rename(path, true, version, places.find_folder_path(place.folder), folder_versions[place.folder], place.name, callback, function(there) callback(results.success(own.subfolder(there))) end) end
		end
		local subfolder = folders.subfolder_from_folder(name, own.folder(path, version), more)
		folder_versions[subfolder] = version
		return places.register_subfolder(path, subfolder)
	end

	local function link(path, item)
		--: is(path, String)
		--: is(item, Item)
		--: returns(folders.Link)
		return { discriminator = "link", entity_tag = entity_tag_from_version(came_at[path] or 0), name = name_of(path), link_target = item.leads_to or "", remove = removing(path, { version = came_at[path] or 0 }) }
	end

	-- version: nil for the outermost
	function own.folder(path, version)
		--: is(path, String)
		--: is(version, Optional(Number))
		--: returns(folders.Folder)
		local function full(name)
			--: is(name, String)
			--: returns(String)
			return path == "" and name or path .. "/" .. name
		end
		local function entry(name)
			--: is(name, String)
			--: returns(folders.Entry)
			local one = full(name)
			local item = now.found[one]
			if not item then return own.subfolder(one) end
			if item.discriminator == "file" then return own.placed(one, item) end
			if item.discriminator == "link" then return link(one, item) end
			return { discriminator = "other", entity_tag = entity_tag_from_version(came_at[one] or 0), name = name, remove = removing(one, { version = came_at[one] or 0 }) }
		end
		-- next_: called once it's certain that the archive is unchanged.
		local function looking(callback, next_)
			--: is(callback, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({}, {}))
			--: returns(Running)
			local steps = results.create_operation_sequence()
			tools.schedule(function()
				if steps.is_canceled() then return callback({ discriminator = "stopped" }) end
				local problem = problem_of_folder(path, version)
				if problem then return callback(results.failed(problem)) end
				-- Reading a byte fails if others have changed the file.
				steps.set_current_operation(now.file.read_part({ from_byte = 0, byte_count = 1 }, function(first)
					if first.discriminator ~= "done" then return callback(first) end
					next_()
				end))
			end, tools.now_ms())
			return steps.operation
		end
		local folder = { list = function(callback)
			return looking(callback, function()
				local entries = {}
				--: is(entries, List(folders.Entry))
				for i, name in ipairs(now.names[path] or {}) do entries[i] = entry(name) end
				callback(results.success_with_list_page(entries, nil))
			end)
		end, find_entry_by_name = function(name, callback)
			return looking(callback, function()
				local is_there = not folders.find_name_error(name) and (now.found[full(name)] ~= nil or now.is_folder[full(name)] ~= nil)
				callback(results.success(is_there and entry(name) or nil))
			end)
		end } --: is(folder, folders.Folder)
		-- Checks that the name is free and the folder still exists.
		local function free(name)
			--: is(name, String)
			--: returns(Optional(List(Kept)), Optional(String))
			local problem = folders.find_name_error(name) or problem_of(path, version, name)
			if problem then return nil, problem end
			return all_kept(nil), nil
		end
		local function add(new, callback, next_)
			--: is(new, New)
			--: is(callback, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({}, {}))
			--: returns(Running)
			return change(function()
				local kept, error_message = free(name_of(new.path))
				return kept, new, error_message
			end, callback, next_)
		end
		-- A name containing "/" would be a different path.
		local function checked(name, callback, next_)
			--: is(name, String)
			--: is(callback, Function({ results.ErrorResult }, {}))
			--: is(next_, Function({}, { Running }))
			--: returns(Running)
			local problem = folders.find_name_error(name)
			if not problem then return next_() end
			local why = results.failed(problem)
			tools.schedule(function() callback(why) end, tools.now_ms())
			return { cancel = function() end }
		end
		if can_change then
			folder.add_file = function(file, callback)
				return checked(file.name, callback, function() return add(new_file(full(file.name), nil, file.content, nil), callback, function() callback(results.success(placed_there(full(file.name)))) end) end)
			end
			folder.add_folder = function(name, callback)
				return checked(name, callback, function()
					return add({ path = full(name), discriminator = "folder", leads_to = nil, same_as = nil, is_program = false, size_bytes = 0, content = "" }, callback, function() callback(results.success(own.subfolder(full(name)))) end)
				end)
			end
			if codec.has_links then
				folder.add_link = function(new, callback)
					if new.link_target == "" or new.link_target:find("%z") then return results.deliver_later(tools, callback, results.failed("the target of the link is invalid")) end
					return checked(new.name, callback, function()
						return add({ path = full(new.name), discriminator = "link", leads_to = new.link_target, same_as = nil, is_program = false, size_bytes = nil, content = nil }, callback, function()
							callback(results.success(link(full(new.name), assert((now.found[full(new.name)])))))
						end)
					end)
				end
			end
			if codec.has_same_files then
				folder.add_hard_link = function(new, callback)
					return checked(new.name, callback, function()
						local from = places.find_file_path(new.file) or ""
						return change(function()
							local kept, error_message = free(new.name)
							local item = now.found[from]
							if not item then return nil, nil, "that file isn't in this archive" end
							if (came_at[from] or 0) ~= file_versions[new.file] then return nil, nil, name_of(from) .. " has changed since it was loaded" end
							return kept, { path = full(new.name), discriminator = "file", leads_to = nil, same_as = item, is_program = item.is_program == true, size_bytes = nil, content = nil }, error_message
						end, callback, function()
							places.record_hard_link(full(new.name), from)
							callback(results.success(placed_there(full(new.name)))) end)
					end)
				end
			end
		end
		if can_write_pieces then
			folder.add_file_in_chunks = function(file, callback)
				return checked(file.name, callback, function()
					return writing_into(function() return free(file.name) end, new_file(full(file.name), nil, nil, file.size_bytes), callback, function(raw)
						callback(results.success(writing_of(raw, function() return placed_there(full(file.name)) end)))
					end)
				end)
			end
		end
		return places.register_folder(path, folder)
	end

	return { discriminator = "folder", folder = own.folder("", nil), problems = now.problems, data_losses_on_inner_change = loses }
end

function M.format(options)
	--: is(options, Options)
	--: returns(container_formats.ContainerFormat)
	local codec = options.codec
	return { name = codec.name, is_recognized = codec.recognize, read_inner_content = function(file, callback)
		local steps = results.create_operation_sequence()
		codec.list(steps, file, callback, function(listing)
			if #listing.items > M.MOST_ITEMS then return callback(results.failed(("it contains more than %.0f files"):format(M.MOST_ITEMS))) end
			callback(results.success(look_inside(options, file, listing)))
		end)
		return steps.operation
	end }
end

return M
