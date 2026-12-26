-- What all archives have in common, whatever their format: a Folder of what is in a File, and that each change writes the File anew. For formats that hold files with paths.
--
--   archive({ tools, codec }) -> a Format of lua/files/inside.lua. codec: what is different in each format:
--     name, recognize: as in the Format
--     list(steps, file, fail, next_): next_(listing), all at once. Item: path: as it's written there; what leads out isn't shown. file_id: the same for those that are one file.
--       items: in the order in which somebody who unpacks it would find them
--     content(file, item) -> read_part as in a File, and unpacks_before_bytes
--     write(steps, job, fail, next_): nil for formats that can't be written. next_(writer): how the job is done. kept: the items that stay, with a new path or is_program, if they get one;
--       new: what is added, with its content if that's there as a whole. Else writer.piece(text) gets it piece by piece, and gives what is to be written
--       before: all until the new content; after(): all behind it. A Segment is a part of the file as it was, or a text. size_bytes: of all, if that's known before
--     needs_size: whether the size of what is added has to be known first. takes_pieces: false if all of it has to be known before anything is written. has_links, has_programs, has_same_files: what can be added
--
-- A File that others replace fails as it does by itself. What was told stays valid through changes that are made here.
-- A Writing into an archive doesn't make others wait. If something else was changed until it's finished, that fails, as it would undo the other.
local files = require("files.file")
local folders = require("folders.folder")
local insides = require("files.inside")
local places_of = require("folders.places")
local results = require("results")
local unpacked = require("files.unpacked")

local M = {}

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Item = { path = String, is = OneOf("file", "folder", "link", "other"), size_bytes = Optional(Number), changed_at_unix_seconds = Optional(Number), is_program = Optional(Boolean), leads_to = Optional(String), file_id = Optional(String) }
--: Listing = { items = List(Item), problems = List(String), loses_if_changed = List(results.Loss) }
--: Content = { read_part = Function({ files.Range, results.Told(String) }, { Running }), unpacks_before_bytes = Optional(Number) }
--: Kept = { item = Item, path = Optional(String), is_program = Optional(Boolean) }
--: New = { path = String, is = OneOf("file", "folder", "link"), leads_to = Optional(String), same_as = Optional(Item), is_program = Boolean, size_bytes = Optional(Number), content = Optional(String) }
--: Job = { file = files.File, listing = Listing, kept = List(Kept), new = Optional(New) }
--: Segment = { from_byte = Number, count_bytes = Number, text = Optional(String) }
--: Writer = { before = List(Segment), piece = Function({ String }, { String }), after = Function({}, { List(Segment) }), size_bytes = Optional(Number) }
--: Codec = { name = String, needs_size = Boolean, takes_pieces = Boolean, has_links = Boolean, has_programs = Boolean, has_same_files = Boolean, recognize = Function({ files.File, results.Told(Boolean) }, { Running }), list = Function({ results.Steps, files.File, Function({ results.Trouble }, {}), Function({ Listing }, {}) }, {}), content = Function({ files.File, Item }, { Content }), write = Optional(Function({ results.ProgressingSteps, Job, Function({ results.Trouble }, {}), Function({ Writer }, {}) }, {})) }
--: Options = { tools = results.Tools, codec = Codec }
-- A Writing before it's known what it tells at the end
--: Raw = { write = Function({ String, results.Told(Nothing) }, { Running }), finish = Function({ Function({ results.Trouble }, {}), Function({}, {}) }, { Running }), give_up = Function({ results.Told(Nothing) }, { Running }) }
-- What is there by its clean path. places: how many items are the file with this id
--: Latest = { version = Number }
--: State = { file = files.File, listing = Listing, found = Map(String, Item), is_folder = Set(String), names = Map(String, List(String)), places = Map(String, List(String)), problems = List(String) }

-- Bytes that are read or written at once.
local PIECE = 4 * 2 ^ 20
M.MOST_ITEMS = 2 ^ 20

function M.text(text)
	--: is(text, String)
	return { from_byte = 0, count_bytes = #text, text = text }
end
--: is_function(M.text, { String }, { Segment })
function M.part(from_byte, count_bytes)
	--: is(from_byte, Number); is(count_bytes, Number)
	return { from_byte = from_byte, count_bytes = count_bytes, text = nil }
end
--: is_function(M.part, { Number, Number }, { Segment })

-- A path without what makes no difference: "" for the archive itself, or nil and why nothing here can be there.
function M.clean(path)
	--: is(path, String)
	if path:sub(1, 1) == "/" then return nil, "leads out of the archive" end
	if path:find("%z") then return nil, "has a name that no folder can have" end
	local parts = {}
	--: is(parts, List(String))
	for part in path:gmatch("[^/]+") do
		if part == ".." then return nil, "leads out of the archive" end
		if part ~= "." then parts[#parts + 1] = part end
	end
	return table.concat(parts, "/"), nil
end
--: is_function(M.clean, { String }, { Optional(String), Optional(String) })

local function above(path)
	--: is(path, String)
	return path:match("^(.*)/") or ""
end
local function name_of(path)
	--: is(path, String)
	return path:match("[^/]*$") or path
end

local function state_of(file, listing)
	--: is(file, files.File)
	--: is(listing, Listing)
	local found, is_folder, names, places, problems = {}, {}, {}, {}, {}
	--: is(found, Map(String, Item)); is(is_folder, Set(String)); is(names, Map(String, List(String))); is(places, Map(String, List(String))); is(problems, List(String))
	for _, problem in ipairs(listing.problems) do problems[#problems + 1] = problem end
	local paths, is_there = {}, {}
	--: is(paths, List(String)); is(is_there, Set(String))
	local function add(path)
		--: is(path, String)
		if is_there[path] then return end
		is_there[path] = true
		local beside = names[above(path)] or {}
		beside[#beside + 1] = name_of(path)
		names[above(path)] = beside
	end
	local function add_folder(path)
		--: is(path, String)
		while path ~= "" and not is_folder[path] do
			is_folder[path] = true
			add(path)
			path = above(path)
		end
	end
	for _, item in ipairs(listing.items) do
		local path, why = M.clean(item.path)
		if not path then problems[#problems + 1] = ("%q "):format(item.path) .. (why or "can't be shown")
		elseif item.is == "folder" then add_folder(path)
		elseif path == "" then problems[#problems + 1] = "something in it has no name"
		else
			-- The last is what is there after unpacking one after the other.
			if found[path] then problems[#problems + 1] = path .. " is there more than once; this is the last" end
			found[path] = item
			add_folder(above(path))
			add(path)
			paths[#paths + 1] = path
		end
	end
	for _, path in ipairs(paths) do
		if is_folder[path] and found[path] then
			problems[#problems + 1] = path .. " is a folder and something else, too; this is the folder"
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
--: is_function(state_of, { files.File, Listing }, { State })

-- Hands over all of it, a piece at a time.
local function pour(steps, file, segments, total, take, fail, next_)
	--: is(steps, results.ProgressingSteps)
	--: is(file, files.File)
	--: is(segments, List(Segment))
	--: is(total, Optional(Number))
	--: is(take, Function({ String, results.Told(Nothing) }, { Running }))
	--: is(fail, Function({ results.Trouble }, {}))
	--: is(next_, Function({}, {}))
	-- Those that follow each other are read at once, and short ones go together.
	local merged = {}
	--: is(merged, List(Segment))
	for _, one in ipairs(segments) do
		local last, text = merged[#merged], one.text
		if last and not last.text and not text and last.from_byte + last.count_bytes == one.from_byte then last.count_bytes = last.count_bytes + one.count_bytes
		elseif one.count_bytes > 0 then merged[#merged + 1] = { from_byte = one.from_byte, count_bytes = one.count_bytes, text = text } end
	end
	local index, done, waiting, waiting_bytes = 1, 0, {}, 0
	--: is(waiting, List(String))
	local go_on
	local function hand_over(after)
		--: is(after, Function({}, {}))
		local piece = table.concat(waiting)
		waiting, waiting_bytes = {}, 0
		steps.now(take(piece, function(taken)
			if taken.is ~= "done" then return fail(taken) end
			done = done + #piece
			steps.tell_progress({ done = done, total = total, unit = "bytes" })
			after()
		end))
	end
	function go_on()
		if steps.is_stopped() then return fail({ is = "stopped" }) end
		while true do
			if waiting_bytes >= PIECE then return hand_over(go_on) end
			local one = merged[index]
			if not one then
				if waiting_bytes > 0 then return hand_over(next_) end
				return next_()
			end
			local text = one.text
			if text then
				waiting[#waiting + 1], waiting_bytes, index = text, waiting_bytes + #text, index + 1
			else
				local count = math.min(PIECE, one.count_bytes)
				return steps.now(file.read_part({ from_byte = one.from_byte, count_bytes = count }, function(part)
					if part.is ~= "done" then return fail(part) end
					if #part.value ~= count then return fail(results.failed("the archive ended too early")) end
					waiting[#waiting + 1], waiting_bytes = part.value, waiting_bytes + count
					one.from_byte, one.count_bytes = one.from_byte + count, one.count_bytes - count
					if one.count_bytes == 0 then index = index + 1 end
					go_on()
				end))
			end
		end
	end
	go_on()
end
--: is_function(pour, { results.ProgressingSteps, files.File, List(Segment), Optional(Number), Function({ String, results.Told(Nothing) }, { Running }), Function({ results.Trouble }, {}), Function({}, {}) }, {})

local function writing_of(raw, make)
	--: is(raw, Raw)
	--: is(make, Function({}, { T }))
	return { write = raw.write, finish = function(told)
		return raw.finish(told, function() told(results.done(make())) end)
	end, give_up = raw.give_up }
end
--: is_function(writing_of, { Raw, Function({}, { T }) }, { results.Writing(T) })

local function look_inside(options, archive_file, listing)
	--: is(options, Options)
	--: is(archive_file, files.File)
	--: is(listing, Listing)
	local tools, codec, places = options.tools, options.codec, places_of.new()
	local own = {}
	local now = state_of(archive_file, listing)
	for _, all in pairs(now.places) do for _, path in ipairs(all) do if all[1] and path ~= all[1] then places.joined(path, all[1]) end end end
	local write = codec.write
	local can_change = write ~= nil and (archive_file.replace ~= nil or archive_file.replace_in_pieces ~= nil)
	local can_write_pieces = write ~= nil and codec.takes_pieces and archive_file.replace_in_pieces ~= nil and (codec.needs_size or not archive_file.is_size_needed_first)

	local loses = {}
	--: is(loses, List(results.Loss))
	for _, one in ipairs(archive_file.loses_if_changed) do loses[#loses + 1] = one end
	for _, one in ipairs(listing.loses_if_changed) do loses[#loses + 1] = one end

	-- One change after the other: they all replace the same file.
	local queue, is_busy = {}, false
	--: is(queue, List(Function({ Function({}, {}) }, {})))
	local function work()
		local first = queue[1]
		if is_busy or not first then return end
		is_busy = true
		table.remove(queue, 1)
		first(function()
			is_busy = false
			tools.wake(work, tools.now_ms())
		end)
	end

	-- When something new came to a path: the how manieth change that was. The archive itself says nothing by which two files of the same size could be told apart.
	local came_at, changes = {}, 0
	--: is(came_at, Map(String, Number))
	local function came(path)
		--: is(path, String)
		changes = changes + 1
		came_at[path] = changes
	end
	-- The archive as it was at first is part of it, as the counting begins anew when somebody looks into it again.
	local at_first = archive_file.version or ("%.0f %.9f"):format(archive_file.size_bytes or 0, archive_file.changed_at_unix_seconds or 0)
	local function told_by(version)
		--: is(version, Number)
		return ("%s %.0f"):format(at_first, version)
	end
	-- What has this path, if it's still what was told.
	local function still(path, version)
		--: is(path, String)
		--: is(version, Number)
		local there = now.found[path]
		if there and (came_at[path] or 0) == version then return there, nil end
		return nil, name_of(path) .. " was changed since"
	end
	--: is_function(still, { String, Number }, { Optional(Item), Optional(String) })
	-- Why it isn't the folder that was told. version: nil for the outermost, which there is always
	local function problem_of_folder(path, version)
		--: is(path, String)
		--: is(version, Optional(Number))
		if not version then return nil end
		if not now.is_folder[path] then return name_of(path) .. " isn't there any more" end
		if (came_at[path] or 0) ~= version then return name_of(path) .. " was changed since" end
		return nil
	end
	--: is_function(problem_of_folder, { String, Optional(Number) }, { Optional(String) })
	-- By which each that was given out is known again. None for the outermost.
	local folder_versions = weak_map() --: is(folder_versions, Map(folders.Folder, Number))
	local file_versions = weak_map() --: is(file_versions, Map(files.File, Number))

	-- After the file was replaced by `new`.
	local function take_over(steps, new, fail, next_)
		--: is(steps, results.Steps)
		--: is(new, files.File)
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		codec.list(steps, new, function(trouble) fail({ is = "unclear", why = "it was written, but can't be read again: " .. results.why(trouble) }) end, function(listed)
			now = state_of(new, listed)
			next_()
		end)
	end
	local function replace(steps, segments, fail, next_)
		--: is(steps, results.ProgressingSteps)
		--: is(segments, List(Segment))
		--: is(fail, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		local file, total = now.file, 0
		for _, one in ipairs(segments) do total = total + one.count_bytes end
		local in_pieces, whole = file.replace_in_pieces, file.replace
		if whole and (total <= PIECE or not in_pieces) then
			local problem = files.problem_of_size(total)
			if problem then return fail(results.failed("the archive can only be written at once: " .. problem)) end
			local parts = {}
			--: is(parts, List(String))
			return pour(steps, file, segments, total, function(piece, told)
				parts[#parts + 1] = piece
				return results.later(tools, told, results.nothing)
			end, fail, function()
				steps.now(whole(table.concat(parts), function(result) if result.is == "done" then take_over(steps, result.value, fail, next_) else fail(result) end end))
			end)
		end
		if not in_pieces then return fail(results.failed("the archive can't be changed")) end
		steps.now(in_pieces({ size_bytes = total }, function(begun)
			if begun.is ~= "done" then return fail(begun) end
			local writing = begun.value
			local function give_up(trouble)
				--: is(trouble, results.Trouble)
				writing.give_up(function() fail(trouble) end)
			end
			pour(steps, file, segments, total, writing.write, give_up, function()
				steps.now(writing.finish(function(result) if result.is == "done" then take_over(steps, result.value, fail, next_) else give_up(result) end end))
			end)
		end))
	end
	--: is_function(replace, { results.ProgressingSteps, List(Segment), Function({ results.Trouble }, {}), Function({}, {}) }, {})

	local function joined(all, more)
		--: is(all, List(Segment)); is(more, List(Segment))
		for _, one in ipairs(more) do all[#all + 1] = one end
		return all
	end
	-- edit() -> the items that stay and what is new, or nil and why it can't be done. next_: once the archive has it
	local function change(edit, told, next_)
		--: is(edit, Function({}, { Optional(List(Kept)), Optional(New), Optional(String) }))
		--: is(told, Function({ results.Trouble }, {}))
		--: is(next_, Function({}, {}))
		local steps = results.steps_with_progress()
		queue[#queue + 1] = function(done)
			local function fail(trouble)
				--: is(trouble, results.Trouble)
				done()
				told(trouble)
			end
			if steps.is_stopped() then return fail({ is = "stopped" }) end
			local kept, new, why = edit()
			if not kept or not write then return fail(results.failed(why or "it can't be done")) end
			write(steps, { file = now.file, listing = now.listing, kept = kept, new = new }, fail, function(writer)
				replace(steps, joined(writer.before, writer.after()), fail, function()
					if new then came(new.path) end
					done()
					next_()
				end)
			end)
		end
		tools.wake(work, tools.now_ms())
		return steps.running
	end
	--: is_function(change, { Function({}, { Optional(List(Kept)), Optional(New), Optional(String) }), Function({ results.Trouble }, {}), Function({}, {}) }, { Running })

	local function all_kept(but)
		--: is(but, Optional(String))
		local kept = {}
		--: is(kept, List(Kept))
		for _, item in ipairs(now.listing.items) do if not but or M.clean(item.path) ~= but then kept[#kept + 1] = { item = item, path = nil, is_program = nil } end end
		return kept
	end
	--: is_function(all_kept, { Optional(String) }, { List(Kept) })
	local function is_there(path)
		--: is(path, String)
		return now.found[path] ~= nil or now.is_folder[path] ~= nil
	end
	-- Why nothing can be put there, or nil. path, version: of a folder
	local function problem_of(path, version, name)
		--: is(path, String); is(version, Optional(Number)); is(name, String)
		local full = path == "" and name or path .. "/" .. name
		local problem = problem_of_folder(path, version)
		if problem then return problem end
		if is_there(full) then return "there is something called " .. name .. " already" end
		return nil
	end
	--: is_function(problem_of, { String, Optional(Number), String }, { Optional(String) })

	-- begin() -> the items that stay, or nil and why not
	local function writing_into(begin, new, fail_told, next_)
		--: is(begin, Function({}, { Optional(List(Kept)), Optional(String) }))
		--: is(new, New)
		--: is(fail_told, Function({ results.Trouble }, {}))
		--: is(next_, Function({ Raw }, {}))
		local steps, before, in_pieces = results.steps_with_progress(), now, now.file.replace_in_pieces
		local kept, why = begin()
		if codec.needs_size and not new.size_bytes then why = "how large it will be has to be known first in this kind of archive" end
		-- Nothing that is told may come before this has returned, and a codec may be done at once.
		tools.wake(function()
			if why or not kept or not write or not in_pieces then return fail_told(results.failed(why or "it can't be written in pieces")) end
			write(steps, { file = before.file, listing = before.listing, kept = kept, new = new }, fail_told, function(writer)
				steps.now(in_pieces({ size_bytes = writer.size_bytes }, function(begun)
					if begun.is ~= "done" then return fail_told(begun) end
					local outer, waiting, waiting_bytes, length = begun.value, {}, 0, 0
					--: is(waiting, List(String))
					local function flush(own_steps, fail, after)
						--: is(own_steps, results.Steps)
						--: is(fail, Function({ results.Trouble }, {}))
						--: is(after, Function({}, {}))
						if waiting_bytes == 0 then return after() end
						local piece = table.concat(waiting)
						waiting, waiting_bytes = {}, 0
						own_steps.now(outer.write(piece, function(written) if written.is == "done" then after() else fail(written) end end))
					end
					--: is_function(flush, { results.Steps, Function({ results.Trouble }, {}), Function({}, {}) }, {})
					local writing = { write = function(piece, wrote)
						local own_steps = results.steps()
						length = length + #piece
						tools.wake(function()
							unpacked.slowly(tools, own_steps, piece, function(slice)
								local some = writer.piece(slice)
								waiting[#waiting + 1], waiting_bytes = some, waiting_bytes + #some
								return nil
							end, function()
								if own_steps.is_stopped() then return wrote({ is = "stopped" }) end
								if waiting_bytes < PIECE then return wrote(results.nothing) end
								flush(own_steps, wrote, function() wrote(results.nothing) end)
							end)
						end, tools.now_ms())
						return own_steps.running
					end, finish = function(finish_failed, finished)
						local own_steps = results.steps_with_progress()
						queue[#queue + 1] = function(done)
							local function fail(trouble)
								--: is(trouble, results.Trouble)
								done()
								finish_failed(trouble)
							end
							if now ~= before then return fail(results.failed("something else in the archive was changed since")) end
							if new.size_bytes and length ~= new.size_bytes then return fail(results.failed(("%.0f bytes came, and not %.0f"):format(length, new.size_bytes))) end
							flush(own_steps, fail, function()
								pour(own_steps, before.file, writer.after(), nil, outer.write, fail, function()
									own_steps.now(outer.finish(function(result)
										if result.is ~= "done" then return fail(result) end
										take_over(own_steps, result.value, fail, function()
											came(new.path)
											done()
											finished()
										end)
									end))
								end)
							end)
						end
						tools.wake(work, tools.now_ms())
						return own_steps.running
					end, give_up = function(gone) return outer.give_up(gone) end } --: is(writing, Raw)
					pour(steps, before.file, writer.before, nil, outer.write, function(trouble) outer.give_up(function() fail_told(trouble) end) end, function() next_(writing) end)
				end))
			end)
		end, tools.now_ms())
		return steps.running
	end
	--: is_function(writing_into, { Function({}, { Optional(List(Kept)), Optional(String) }), New, Function({ results.Trouble }, {}), Function({ Raw }, {}) }, { Running })

	-- What is there by now, of which a moment ago it was known that it is.
	local function placed_there(path)
		--: is(path, String)
		return own.placed(path, assert((now.found[path])))
	end
	--: is_function(placed_there, { String }, { folders.PlacedFile })
	local function count_places(item)
		--: is(item, Item)
		local all = item.file_id and now.places[item.file_id]
		return all and #all or 1
	end
	--: is_function(count_places, { Item }, { Number })
	local function new_file(path, item, content, size_bytes)
		--: is(path, String)
		--: is(item, Optional(Item))
		--: is(content, Optional(String))
		--: is(size_bytes, Optional(Number))
		return { path = path, is = "file", leads_to = nil, same_as = nil, is_program = item ~= nil and item.is_program == true, size_bytes = content and #content or size_bytes, content = content }
	end
	--: is_function(new_file, { String, Optional(Item), Optional(String), Optional(Number) }, { New })
	local function without(path, latest)
		--: is(path, String)
		--: is(latest, Latest)
		return function()
			local there, why = still(path, latest.version)
			if not there then return nil, why end
			return all_kept(path), nil
		end
	end
	--: is_function(without, { String, Latest }, { Function({}, { Optional(List(Kept)), Optional(String) }) })

	-- latest: what the PlacedFile goes by, which has to know what was made of its file here.
	function own.file(path, item, latest)
		--: is(path, String)
		--: is(item, Item)
		--: is(latest, Latest)
		-- What it's read with belongs to the file as it was then.
		local state, content, version = now, codec.content(now.file, item), latest.version
		local kept_without = without(path, { version = version })
		local function read_part(range, told)
			--: is(range, files.Range)
			--: is(told, results.Told(String))
			if state ~= now then
				local there, why = still(path, version)
				if not there then return results.later(tools, told, results.failed(why or "it's gone")) end
				state, content = now, codec.content(now.file, there)
			end
			return content.read_part(range, told)
		end
		--: is_function(read_part, { files.Range, results.Told(String) }, { Running })
		local count = count_places(item)
		local function changed()
			latest.version = came_at[path] or 0
			return own.file(path, assert((now.found[path])), latest)
		end
		local file = { is_same_as = places_of.never, size_bytes = item.size_bytes, changed_at_unix_seconds = item.changed_at_unix_seconds, is_program = item.is_program, unpacks_before_bytes = content.unpacks_before_bytes,
			loses_if_changed = loses, read_part = read_part, read = function() error("it's set below") end } --: is(file, files.File)
		file.read = function(told)
			local problem = item.size_bytes and files.problem_of_size(item.size_bytes)
			if problem then return results.later(tools, told, results.failed(problem)) end
			return files.read_whole(file, told)
		end
		if can_change and count == 1 then
			file.replace = function(text, told)
				return change(function()
					local kept, why = kept_without()
					return kept, new_file(path, item, text, nil), why
				end, told, function() told(results.done(changed())) end)
			end
			if can_write_pieces then
				file.is_size_needed_first = codec.needs_size
				file.replace_in_pieces = function(coming, told) return writing_into(kept_without, new_file(path, item, nil, coming.size_bytes), told, function(raw) told(results.done(writing_of(raw, changed))) end) end
			end
		end
		if can_change and codec.has_programs and item.is_program ~= nil then
			file.set_is_program = function(whether, told)
				return change(function()
					local there, why = still(path, version)
					if not there then return nil, nil, why end
					local kept = all_kept(nil)
					for _, one in ipairs(kept) do if one.item == there or one.item.file_id and one.item.file_id == there.file_id then one.is_program = whether end end
					return kept, nil, nil
				end, told, function() told(results.done(changed())) end)
			end
		end
		file_versions[file] = version
		return places.file(path, file)
	end
	--: is_function(own.file, { String, Item, Latest }, { files.File })

	local function removing(path, latest)
		--: is(path, String)
		--: is(latest, Latest)
		if not can_change then return nil end
		local kept_without = without(path, latest)
		return function(told)
			return change(function()
				local kept, why = kept_without()
				return kept, nil, why
			end, told, function()
				places.removed(path)
				told(results.nothing)
			end)
		end
	end
	--: is_function(removing, { String, Latest }, { Optional(Function({ results.Told(Nothing) }, { Running })) })

	-- is_folder: it goes with all that is in it. version: of what was told. to_version: of the folder that it's put into, or nil if that's the outermost or whichever it's in
	local function rename(path, is_folder, version, to_folder, to_version, to_name, told, next_)
		--: is(path, String)
		--: is(is_folder, Boolean)
		--: is(version, Number)
		--: is(to_folder, Optional(String))
		--: is(to_version, Optional(Number))
		--: is(to_name, String)
		--: is(told, Function({ results.Trouble }, {}))
		--: is(next_, Function({ String }, {}))
		local to = to_folder == "" and to_name or (to_folder or "") .. "/" .. to_name
		return change(function()
			local problem = folders.problem_of_name(to_name) or not to_folder and "that folder isn't in this archive" or problem_of(to_folder or "", to_version, to_name)
			if problem then return nil, nil, problem end
			local there, why = nil, problem_of_folder(path, version)
			--: is(there, Optional(Item)); is(why, Optional(String))
			if not is_folder then there, why = still(path, version) end
			if why then return nil, nil, why end
			if is_folder and to:sub(1, #path + 1) == path .. "/" then return nil, nil, name_of(path) .. " can't be put into itself" end
			local kept = all_kept(nil)
			for _, one in ipairs(kept) do
				local clean = M.clean(one.item.path)
				if clean == path then one.path = to elseif clean and is_folder and clean:sub(1, #path + 1) == path .. "/" then one.path = to .. clean:sub(#path + 1) end
			end
			return kept, nil, nil
		end, told, function()
			places.renamed(path, to)
			for _, all in ipairs({ now.found, now.is_folder }) do for there in pairs(all) do if there == to or there:sub(1, #to + 1) == to .. "/" then came(there) end end end
			next_(to)
		end)
	end
	--: is_function(rename, { String, Boolean, Number, Optional(String), Optional(Number), String, Function({ results.Trouble }, {}), Function({ String }, {}) }, { Running })

	function own.placed(path, item)
		--: is(path, String)
		--: is(item, Item)
		local latest = { version = came_at[path] or 0 } --: is(latest, Latest)
		local file, count, kept_without = own.file(path, item, latest), count_places(item), without(path, latest)
		local placed = { is = "file", told_by = told_by(latest.version), name = name_of(path), file = file, is_same_place = places_of.never, count_places = count, remove = removing(path, latest) } --: is(placed, folders.PlacedFile)
		if can_change then
			placed.rename = function(to, told) return rename(path, false, latest.version, above(path), nil, to, told, function(there) told(results.done(placed_there(there))) end) end
			placed.move_to = function(place, told) return rename(path, false, latest.version, places.path_of(place.folder), folder_versions[place.folder], place.name, told, function(there) told(results.done(placed_there(there))) end) end
			if count > 1 then
				placed.make_separate = function(told)
					local steps = results.steps_with_progress()
					steps.now(file.read(function(content)
						if content.is ~= "done" then return told(content) end
						steps.now(change(function()
							local kept, why = kept_without()
							return kept, new_file(path, item, content.value, nil), why
						end, told, function()
							places.removed(path)
							told(results.done(placed_there(path)))
						end))
					end))
					return steps.running
				end
			end
		end
		return places.placed(path, placed)
	end
	--: is_function(own.placed, { String, Item }, { folders.PlacedFile })

	function own.subfolder(path)
		--: is(path, String)
		local name, version = name_of(path), came_at[path] or 0
		local more = { told_by = told_by(version), is_same_as = places_of.never, is_same_place = places_of.never } --: is(more, folders.InAnother)
		if can_change then
			more.remove_if_empty = function(told)
				return change(function()
					local problem = problem_of_folder(path, version)
					if problem then return nil, nil, problem end
					if now.names[path] then return nil, nil, name .. " isn't empty" end
					return all_kept(path), nil, nil
				end, told, function()
					places.removed(path)
					told(results.nothing)
				end)
			end
			more.rename = function(to, told) return rename(path, true, version, above(path), nil, to, told, function(there) told(results.done(own.subfolder(there))) end) end
			more.move_to = function(place, told) return rename(path, true, version, places.path_of(place.folder), folder_versions[place.folder], place.name, told, function(there) told(results.done(own.subfolder(there))) end) end
		end
		local subfolder = folders.subfolder(name, own.folder(path, version), more)
		folder_versions[subfolder] = version
		return places.subfolder(path, subfolder)
	end
	--: is_function(own.subfolder, { String }, { folders.Subfolder })

	local function link(path, item)
		--: is(path, String)
		--: is(item, Item)
		return { is = "link", told_by = told_by(came_at[path] or 0), name = name_of(path), leads_to = item.leads_to or "", remove = removing(path, { version = came_at[path] or 0 }) }
	end
	--: is_function(link, { String, Item }, { folders.Link })

	-- version: nil for the outermost
	function own.folder(path, version)
		--: is(path, String)
		--: is(version, Optional(Number))
		local function full(name)
			--: is(name, String)
			return path == "" and name or path .. "/" .. name
		end
		local function entry(name)
			--: is(name, String)
			local one = full(name)
			local item = now.found[one]
			if not item then return own.subfolder(one) end
			if item.is == "file" then return own.placed(one, item) end
			if item.is == "link" then return link(one, item) end
			return { is = "other", told_by = told_by(came_at[one] or 0), name = name, remove = removing(one, { version = came_at[one] or 0 }) }
		end
		--: is_function(entry, { String }, { folders.Entry })
		-- next_: once it's sure that the archive is as it was read.
		local function looking(told, next_)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(next_, Function({}, {}))
			local steps = results.steps()
			tools.wake(function()
				if steps.is_stopped() then return told({ is = "stopped" }) end
				local problem = problem_of_folder(path, version)
				if problem then return told(results.failed(problem)) end
				-- Somebody else can have changed it. Whoever reads would hear of that.
				steps.now(now.file.read_part({ from_byte = 0, count_bytes = 1 }, function(first)
					if first.is ~= "done" then return told(first) end
					next_()
				end))
			end, tools.now_ms())
			return steps.running
		end
		--: is_function(looking, { Function({ results.Trouble }, {}), Function({}, {}) }, { Running })
		local folder = { list = function(told)
			return looking(told, function()
				local entries = {}
				--: is(entries, List(folders.Entry))
				for i, name in ipairs(now.names[path] or {}) do entries[i] = entry(name) end
				told(results.part(entries, nil))
			end)
		end, find_one = function(name, told)
			return looking(told, function()
				local is_there = not folders.problem_of_name(name) and (now.found[full(name)] ~= nil or now.is_folder[full(name)] ~= nil)
				told(results.done(is_there and entry(name) or nil))
			end)
		end } --: is(folder, folders.Folder)
		-- Nothing is put where something is, or into a folder that is gone.
		local function free(name)
			--: is(name, String)
			local problem = folders.problem_of_name(name) or problem_of(path, version, name)
			if problem then return nil, problem end
			return all_kept(nil), nil
		end
		--: is_function(free, { String }, { Optional(List(Kept)), Optional(String) })
		local function add(new, told, next_)
			--: is(new, New)
			--: is(told, Function({ results.Trouble }, {}))
			--: is(next_, Function({}, {}))
			return change(function()
				local kept, why = free(name_of(new.path))
				return kept, new, why
			end, told, next_)
		end
		--: is_function(add, { New, Function({ results.Trouble }, {}), Function({}, {}) }, { Running })
		-- A name with "/" in it would be another path.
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
		if can_change then
			folder.add_file = function(file, told)
				return checked(file.name, told, function() return add(new_file(full(file.name), nil, file.content, nil), told, function() told(results.done(placed_there(full(file.name)))) end) end)
			end
			folder.add_folder = function(name, told)
				return checked(name, told, function()
					return add({ path = full(name), is = "folder", leads_to = nil, same_as = nil, is_program = false, size_bytes = 0, content = "" }, told, function() told(results.done(own.subfolder(full(name)))) end)
				end)
			end
			if codec.has_links then
				folder.add_link = function(new, told)
					if new.leads_to == "" or new.leads_to:find("%z") then return results.later(tools, told, results.failed("a link can't lead to that")) end
					return checked(new.name, told, function()
						return add({ path = full(new.name), is = "link", leads_to = new.leads_to, same_as = nil, is_program = false, size_bytes = nil, content = nil }, told, function()
							told(results.done(link(full(new.name), assert((now.found[full(new.name)])))))
						end)
					end)
				end
			end
			if codec.has_same_files then
				folder.add_same_file = function(new, told)
					return checked(new.name, told, function()
						local from = places.path_of_file(new.file) or ""
						return change(function()
							local kept, why = free(new.name)
							local there = now.found[from]
							if not there then return nil, nil, "that file isn't in this archive" end
							if (came_at[from] or 0) ~= file_versions[new.file] then return nil, nil, name_of(from) .. " was changed since" end
							return kept, { path = full(new.name), is = "file", leads_to = nil, same_as = there, is_program = there.is_program == true, size_bytes = nil, content = nil }, why
						end, told, function()
							places.joined(full(new.name), from)
							told(results.done(placed_there(full(new.name)))) end)
					end)
				end
			end
		end
		if can_write_pieces then
			folder.add_file_in_pieces = function(file, told)
				return checked(file.name, told, function()
					return writing_into(function() return free(file.name) end, new_file(full(file.name), nil, nil, file.size_bytes), told, function(raw)
						told(results.done(writing_of(raw, function() return placed_there(full(file.name)) end)))
					end)
				end)
			end
		end
		return places.folder(path, folder)
	end
	--: is_function(own.folder, { String, Optional(Number) }, { folders.Folder })

	return { is = "folder", folder = own.folder("", nil), problems = now.problems, loses_if_changed = loses }
end
--: is_function(look_inside, { Options, files.File, Listing }, { insides.FolderInside })

function M.format(options)
	--: is(options, Options)
	local codec = options.codec
	return { name = codec.name, recognize = codec.recognize, look_inside = function(file, told)
		local steps = results.steps()
		codec.list(steps, file, told, function(listing)
			if #listing.items > M.MOST_ITEMS then return told(results.failed(("there are more than %.0f files in it"):format(M.MOST_ITEMS))) end
			told(results.done(look_inside(options, file, listing)))
		end)
		return steps.running
	end }
end
--: is_function(M.format, { Options }, { insides.Format })

return M
