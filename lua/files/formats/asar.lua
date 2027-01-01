-- asar archives, as Electron apps have them: a Format of lua/files/container_formats.lua. The format is only described by Electron's own code
-- (github.com/electron/asar): the sizes of two Chromium pickles, JSON with all names, sizes and places, and then the contents one after the other.
--
--   asar(tools) -> the Format. tools: { now_ms, wake }
--
-- It has no times. What is marked as "unpacked" lies beside the archive, in a folder called like it with ".unpacked" behind, so it's there, but can't be read here.
-- If the archive has hashes of its files, new files get theirs. Electron can be built to compare the hash of the names, too, which is then in the executable (Windows) or its Info.plist (macOS):
-- nothing in the archive says so, and a changed one doesn't start there.
local archives = require("files.archive")
local files = require("files.file")
local hashes = require("web.hash")
local json = require("web.json")
local results = require("results")
local decompressed_random_access = require("files.decompressed_random_access")

--: local Running = results.Operation
-- fields: what the archive says about it, but for the files of a folder. offset: behind the names
-- names: from the top on, as a name from a stranger can have a "/" in it
--: Entry = { names = List(String), fields = Map(String, json.Json), offset = Optional(Number), size = Number, problem = Optional(String) }
--: Tree = { fields = Map(String, json.Json), files = Map(String, Tree) }
--: Directory = { content_at = Number, has_hashes = Boolean, fields = Map(String, json.Json) }

-- Names of strangers have no limit. Those of a large program have a few megabytes.
local MOST_NAMES, DEEPEST = 2 ^ 27, 1000
-- What Electron hashes at once, besides all of it.
local HASHED = 4 * 2 ^ 20

local function four(text, position)
	--: is(text, String); is(position, Number)
	--: returns(Number)
	return (text:byte(position + 1) or 0) + (text:byte(position + 2) or 0) * 256 + (text:byte(position + 3) or 0) * 65536 + (text:byte(position + 4) or 0) * 2 ^ 24
end
local function as_four(value)
	--: is(value, Number)
	--: returns(String)
	return string.char(value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256, math.floor(value / 2 ^ 24) % 256)
end
local function fields_of(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(Map(String, json.Json)))
	if type(value) == "table" and value.discriminator == "object" then return value.fields end
	return nil
end
-- The four numbers before the names (chromium's base/pickle.h), or nil if it isn't one.
local function names_bytes(head)
	--: is(head, String)
	--: returns(Optional(Number))
	local count = four(head, 12)
	if #head < 16 or four(head, 0) ~= 4 or four(head, 8) ~= 4 + count + -count % 4 or four(head, 4) ~= four(head, 8) + 4 then return nil end
	return count
end

return function(tools)
	--: is(tools, results.EventLoop)
	local directories = weak_map() --: is(directories, Map(archives.ArchiveListing, Directory))
	local known = weak_map() --: is(known, Map(archives.ArchiveItem, Entry))

	local function list(steps, file, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(file, files.File)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ archives.ArchiveListing }, {}))
		--: returns()
		steps.set_current_operation(file.read_part({ from_byte = 0, byte_count = 16 }, function(head)
			if head.discriminator ~= "done" then return fail(head) end
			local listing = { items = {}, problems = {}, data_losses_on_archive_change = {} } --: is(listing, archives.ArchiveListing)
			if head.value == "" then
				directories[listing] = { content_at = 0, has_hashes = false, fields = {} }
				return next_(listing)
			end
			local count = names_bytes(head.value)
			if not count or count > MOST_NAMES then return fail(results.failed("it isn't an asar archive")) end
			steps.set_current_operation(file.read_part({ from_byte = 16, byte_count = count }, function(got)
				if got.discriminator ~= "done" then return fail(got) end
				local value, why = nil, nil
				--: is(value, Optional(json.Json)); is(why, Optional(String))
				if #got.value == count and json.is_utf8(got.value) then value, why = json.parse(got.value, DEEPEST) end
				local top = fields_of(value)
				if not top then return fail(results.failed("this asar archive is damaged: " .. (why or "its list of files can't be read"))) end
				local directory = { content_at = 8 + four(head.value, 4), has_hashes = false, fields = top } --: is(directory, Directory)
				directories[listing] = directory
				local items = listing.items
				local function add(above, all)
					--: is(above, List(String))
					--: is(all, Map(String, json.Json))
					--: returns()
					local names = {}
					--: is(names, List(String))
					for name in pairs(all) do names[#names + 1] = name end
					table.sort(names)
					for _, name in ipairs(names) do
						local fields, own = fields_of(all[name]), {}
						--: is(own, List(String))
						for i, one in ipairs(above) do own[i] = one end
						own[#own + 1] = name
						local path = table.concat(own, "/")
						if fields then
							local inner, link, size, offset = fields_of(fields.files), fields.link, fields.size, tonumber(type(fields.offset) == "string" and fields.offset or "")
							local item = { path = path, discriminator = "other", size_bytes = nil, changed_at_unix_seconds = nil, is_program = nil, link_target = nil, file_id = nil } --: is(item, archives.ArchiveItem)
							local entry = { names = own, fields = fields, offset = offset, size = type(size) == "number" and size or 0, problem = nil } --: is(entry, Entry)
							if inner then item.discriminator = "folder"
							elseif type(link) == "string" then
								-- From the top of the archive on, and not from where the link is.
								item.discriminator, item.link_target = "link", ("../"):rep(#above) .. link
							elseif type(size) == "number" and size >= 0 and size == math.floor(size) then
								item.discriminator, item.size_bytes, item.is_program = "file", size, fields.executable == true
								if fields.unpacked == true then entry.problem = "it's stored outside the archive, in the .unpacked folder"
								elseif not offset or offset < 0 or offset ~= math.floor(offset) then entry.problem = "the archive has no offset for it"
								elseif file.size_bytes and directory.content_at + offset + size > file.size_bytes then entry.problem = "it's truncated" end
								directory.has_hashes = directory.has_hashes or fields.integrity ~= nil
							end
							known[item], items[#items + 1] = entry, item
							if inner then add(own, inner) end
						else listing.problems[#listing.problems + 1] = path .. " can't be read" end
					end
				end
				add({}, fields_of(top.files) or {})
				next_(listing)
			end))
		end))
	end

	local function content(file, item)
		--: is(file, files.File)
		--: is(item, archives.ArchiveItem)
		--: returns(archives.ArchiveItemContent)
		local entry = assert(known[item])
		return { unpacked_bytes_before_item = file.unpacked_bytes_before_start, read_part = function(range, callback)
			if entry.problem then return results.deliver_later(tools, callback, results.failed(entry.problem)) end
			local steps, count = results.create_operation_sequence(), math.max(0, math.min(range.byte_count, entry.size - range.from_byte))
			steps.set_current_operation(file.read_part({ from_byte = 0, byte_count = 8 }, function(head)
				if head.discriminator ~= "done" then return callback(head) end
				if count == 0 then return callback(results.success("")) end
				steps.set_current_operation(file.read_part({ from_byte = 8 + four(head.value, 4) + (entry.offset or 0) + range.from_byte, byte_count = count }, function(got)
					if got.discriminator == "done" and #got.value ~= count then callback(results.failed("the archive is incomplete")) else callback(got) end
				end))
			end))
			return steps.operation
		end }
	end

	-- next_ gets what the archive says of the hashes of a content.
	local function hash(steps, whole, fail, next_)
		--: is(steps, results.OperationSequence)
		--: is(whole, String)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ json.Json }, {}))
		--: returns()
		local all, one, in_one, blocks = hashes.create_sha256_digest(), hashes.create_sha256_digest(), 0, {}
		--: is(blocks, List(json.Json))
		decompressed_random_access.process_in_steps(tools, steps, whole, function(piece)
			all.add_bytes(piece)
			one.add_bytes(piece)
			in_one = in_one + #piece
			-- Pieces are a part of that, so each block ends with one.
			if in_one == HASHED then blocks[#blocks + 1], one, in_one = hashes.hex_from_bytes(one.finish()), hashes.create_sha256_digest(), 0 end
			return nil
		end, function()
			if steps.is_canceled() then return fail({ discriminator = "stopped" }) end
			if in_one > 0 or #blocks == 0 then blocks[#blocks + 1] = hashes.hex_from_bytes(one.finish()) end
			next_({ discriminator = "object", fields = { algorithm = "SHA256", hash = hashes.hex_from_bytes(all.finish()), blockSize = HASHED, blocks = { discriminator = "list", items = blocks } } })
		end)
	end

	local function write(steps, job, fail, next_)
		--: is(steps, results.OperationSequenceWithProgress)
		--: is(job, archives.ArchiveChange)
		--: is(fail, Function({ results.ErrorResult }, {}))
		--: is(next_, Function({ archives.ArchiveChangeWriter }, {}))
		--: returns()
		local directory, segments, at, new = assert(directories[job.listing]), {}, 0, job.added_item
		--: is(segments, List(archives.ArchiveSegment))
		local top, places = { fields = {}, files = {} }, {} --: is(top, Tree); is(places, Map(String, Number))
		-- Where the fields of a path go, with the folders above it.
		local function put(names, fields)
			--: is(names, List(String))
			--: is(fields, Map(String, json.Json))
			--: returns()
			local tree = top
			for _, name in ipairs(names) do
				local files = tree.files
				local inner = files[name]
				if not inner then
					local new = { fields = { files = { discriminator = "object", fields = {} } }, files = {} } --: is(new, Tree)
					files[name] = new
					inner = files[name]
				end
				tree = inner
			end
			tree.fields = fields
		end
		local function split(path)
			--: is(path, String)
			--: returns(List(String))
			local names = {}
			--: is(names, List(String))
			for name in path:gmatch("[^/]+") do names[#names + 1] = name end
			return names
		end
		for _, kept in ipairs(job.kept_items) do
			local entry = assert(known[kept.item])
			local names = kept.new_path and split(kept.new_path) or entry.names
			local fields = {}
			--: is(fields, Map(String, json.Json))
			for name, value in pairs(entry.fields) do fields[name] = value end
			local offset = entry.offset
			if offset and not entry.problem then
				-- Several can have the same bytes, and then they still do. Else a small archive could become a huge one.
				local place = ("%.0f %.0f"):format(offset, entry.size)
				local there = places[place]
				if not there then
					there = at
					places[place], at = at, at + entry.size
					segments[#segments + 1] = archives.create_range_segment(directory.content_at + offset, entry.size)
				end
				fields.offset = ("%.0f"):format(there)
			end
			if kept.new_is_program ~= nil then fields.executable = kept.new_is_program or nil end
			put(names, fields)
		end
		local function as_json(tree)
			--: is(tree, Tree)
			--: returns(json.Json)
			if not fields_of(tree.fields.files) then return { discriminator = "object", fields = tree.fields } end
			local fields, inner = {}, {}
			--: is(fields, Map(String, json.Json)); is(inner, Map(String, json.Json))
			for name, value in pairs(tree.fields) do fields[name] = value end
			for name, file in pairs(tree.files) do inner[name] = as_json(file) end
			fields.files = { discriminator = "object", fields = inner }
			return { discriminator = "object", fields = fields }
		end
		local function finish()
			top.fields = { files = { discriminator = "object", fields = {} } }
			for name, value in pairs(directory.fields) do if name ~= "files" then top.fields[name] = value end end
			local names = json.serialize(as_json(top))
			local padded = names .. ("\0"):rep(-#names % 4)
			table.insert(segments, 1, archives.segment_from_bytes(as_four(4) .. as_four(#padded + 8) .. as_four(#padded + 4) .. as_four(#names) .. padded))
			next_({ segments_before_content = segments, encode_content_chunk = function(piece) return piece end, get_segments_after_content = function() return {} end, archive_size_bytes = nil })
		end
		if not new then return finish() end
		if not json.is_utf8(new.path) then return fail(results.failed("names in an asar archive must be valid UTF-8")) end
		if new.discriminator == "folder" then
			put(split(new.path), { files = { discriminator = "object", fields = {} } })
			return finish()
		end
		local whole = new.content or ""
		local fields = { size = #whole, offset = ("%.0f"):format(at) } --: is(fields, Map(String, json.Json))
		if new.is_program then fields.executable = true end
		segments[#segments + 1] = archives.segment_from_bytes(whole)
		put(split(new.path), fields)
		if not directory.has_hashes then return finish() end
		hash(steps, whole, fail, function(hashed)
			fields.integrity = hashed
			finish()
		end)
	end

	return archives.create_archive_format({ event_loop = tools, codec = { name = "asar", needs_size_in_advance = false, can_write_in_chunks = false, can_store_links = false, can_store_is_program = true, can_store_hard_links = false, list_items = list, open_item_content = content, encode_change = write, is_recognized = function(file, callback)
		return file.read_part({ from_byte = 0, byte_count = 17 }, function(got) if got.discriminator == "done" then callback(results.success(names_bytes(got.value) ~= nil and got.value:sub(17) == "{")) else callback(got) end end)
	end } })
end
