-- image.previews by freedesktop.org's Thumbnail Managing Standard, 0.9.0 (specifications.freedesktop.org/thumbnail/latest), which GNOME's and KDE's file managers follow: the
-- format and the names are theirs. The app gives it a folder of its own as `root`, so nothing is shared with them; with $XDG_CACHE_HOME/thumbnails each would have what the others made.
--
--   thumbnails.new({ files, memory, tools, now_unix_seconds, place_of, staying, root, own, name, most_bytes, log }) -> a Looks
--     root: $XDG_CACHE_HOME/thumbnails; with any other folder it's only ours. own: a folder that only this program has, for the list of what it made. name: what this program is called there.
--     place_of: search.indexed_source's PlaceOf. Nothing is left behind of what is encrypted, can be taken away, or of which nobody knows that. staying: which disks stay, as the person says (files.permanent_drives); nil: nobody said it of any
--     most_bytes(): of what this program made, above which goes what nobody has looked at for the longest
--
-- The files are small, so they're read and written at once.
local changes = require("object_store.change_tracking")
local hash = require("web.hash")
local indexed = require("search.indexed_source")
local create_inflate = require("inflate")
local looks = require("image.previews")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local pictures = require("image.image")
local pixel_images = require("draw.pixel_image")
local png_chunks = require("draw.png_chunk")
local png_encoders = require("draw.png_encoder")
local results = require("results")
local staying = require("files.permanent_drives")

local M = {}

--: Options = { files = on_disk.Files, memory = memories.Memory, event_loop = results.EventLoop, now_unix_seconds = Function({}, { Number }), get_storage_properties = indexed.GetStorageProperties, staying = Optional(staying.PermanentDrives), root = String, private_folder_path = String, name = String, most_bytes = Function({}, { Number }), log = Function({ String }, {}) }
-- seen_at: when it was last looked at (Unix seconds), as noted once a day. disk: what it goes with, once the person takes back that this disk stays, or "-".
--: Own = { bytes = Number, seen_at = Number, disk = String }

local SIZES = { { name = "normal", side = 128 }, { name = "large", side = 256 }, { name = "x-large", side = 512 }, { name = "xx-large", side = 1024 } }
-- One is enough with so much of what is asked for.
local SHARE = 3 / 4
-- Raised when more kinds of files can be read, so that those that failed are tried again.
local READS = 2
-- For how long it writes until the program can do something else (ms).
local SLICE = 4
-- What a file says about itself is no longer than that, unpacked as well; and it's in so much of its beginning.
local MOST_TEXT, MOST_BEFORE = 16384, 65536
-- Below the limit by so much, so that not each new one makes another go.
local LEFT = 0.9
-- In seconds.
local A_DAY = 86400
-- What a program adds of its own begins with X- (the standard, 5.2): width, height, how many pictures, and whether it has alpha.
local OF_PICTURE = "X-Picture::Known"

local function four(bytes, at)
	--: is(bytes, String)
	--: is(at, Number)
	--: returns(Optional(Number))
	local a, b, c, d = bytes:byte(at, at + 3)
	return a and b and c and d and a * 2 ^ 24 + b * 65536 + c * 256 + d or nil
end

-- As GLib writes it: every program has to come to the same name.
function M.address(path)
	--: is(path, String)
	--: returns(String)
	return "file://" .. path:gsub("[^%w!$&'()*+,%-./:=@_~]", function(one)
		--: is(one, String)
		return ("%%%02X"):format(one:byte() or 0)
	end)
end

-- PNG, 11.3.3.2.
local function create_text_chunk(keyword, text)
	--: is(keyword, String); is(text, String)
	--: returns(png_chunks.PngChunk)
	return { chunk_type = "tEXt", data = keyword .. "\0" .. text }
end

function M.new(o)
	--: is(o, Options)
	--: returns(looks.PreviewCache)
	local files, root, unpacker, png_encoder = o.files, o.root, create_inflate(o.memory), png_encoders(o.memory)
	local failed_in = "fail/" .. o.name .. "-" .. READS

	-- What a PNG says about itself before its pixels (PNG, 11.3.3). Qt packs what is long.
	local function texts_of(bytes)
		--: is(bytes, String)
		--: returns(Map(String, String))
		local out = {} --: is(out, Map(String, String))
		if bytes:sub(1, 8) ~= "\137PNG\r\n\26\n" then return out end
		local at = 9
		while true do
			local count, kind = four(bytes, at), bytes:sub(at + 4, at + 7)
			if not count or kind == "IDAT" or kind == "IEND" or at + 11 + count > #bytes then return out end
			if (kind == "tEXt" or kind == "zTXt") and count <= MOST_TEXT then
				local name, text = bytes:sub(at + 8, at + 7 + count):match("^([^%z]+)%z(.*)$")
				if name and text and kind == "zTXt" then
					local parts, size, decoder = {}, 0, unpacker.create_decoder()
					--: is(parts, List(String)); is(size, Number)
					local ok = decoder:push(text:sub(2), function(part)
						size = size + #part
						if size <= MOST_TEXT then parts[#parts + 1] = part end
					end)
					text = ok and size <= MOST_TEXT and table.concat(parts) or nil
				end
				if name and text then out[name] = text end
			end
			at = at + 12 + count
		end
	end

	-- What this program made ----------------------------------------------------------------------

	-- "x-large/<name>": what is known of it. As a list of its own, since the folder has everybody's, and can have a great many. The last line about one counts.
	local owned, total, list = nil, 0, nil
	--: is(owned, Optional(Map(String, Own))); is(total, Number); is(list, Optional(on_disk.File))
	local function line(name, own)
		--: is(name, String)
		--: is(own, Own)
		--: returns(String)
		return ("%s %d %d %s\n"):format(name, own.bytes, own.seen_at, own.disk)
	end
	local function all()
		--: returns(Map(String, Own))
		local there = owned
		if there then return there end
		local out, lines = {}, {}
		--: is(out, Map(String, Own)); is(lines, List(String))
		for name, bytes, seen_at, disk in (files.read_file(o.private_folder_path .. "/made") or ""):gmatch("(%S+) (%d+) (%d+) (%S+)\n") do
			local count, when = tonumber(bytes), tonumber(seen_at)
			if name and count and when and disk then out[name] = count > 0 and { bytes = count, seen_at = when, disk = disk } or nil end
		end
		for name, own in pairs(out) do
			total = total + own.bytes
			lines[#lines + 1] = line(name, own)
		end
		owned = out
		-- Without what is said twice. What is written later goes to the end of the same file.
		local new = o.private_folder_path .. "/made.new"
		if files.status(new) then files.remove(new) end
		local ok, why = files.make_private(o.private_folder_path)
		local file = nil --: is(file, Optional(on_disk.File))
		if ok then file, why = files.create(new) end
		if file then
			ok, why = file:write(o.memory.view(table.concat(lines)))
			if ok then ok, why = files.rename(new, o.private_folder_path .. "/made") end
			if ok then list = file else file:close() end
		end
		if not list then o.log("can't save the list of our thumbnails: " .. tostring(why)) end
		return out
	end
	local function note(name, own)
		--: is(name, String)
		--: is(own, Optional(Own))
		--: returns()
		local known = all()
		local before = known[name]
		known[name], total = own, total - (before and before.bytes or 0) + (own and own.bytes or 0)
		if list then list:write(o.memory.view(line(name, own or { bytes = 0, seen_at = 0, disk = "-" }))) end
	end
	-- Another program may have put its own there since.
	local function is_ours(name)
		--: is(name, String)
		--: returns(Boolean)
		local file = files.open(root .. "/" .. name)
		local begins = file and file:read(MOST_BEFORE)
		if file then file:close() end
		return begins ~= nil and texts_of(begins).Software == o.name
	end
	local function remove(name)
		--: is(name, String)
		--: returns()
		if is_ours(name) then files.remove(root .. "/" .. name) end
		note(name, nil)
	end
	local function make_room(made)
		--: is(made, String)
		--: returns()
		local most = o.most_bytes()
		if total <= most then return end
		local names, known = {}, all() --: is(names, List(String))
		for name in pairs(known) do names[#names + 1] = name end
		table.sort(names, function(a, b)
			local one, other = known[a], known[b]
			return (one and one.seen_at or 0) < (other and other.seen_at or 0)
		end)
		for _, name in ipairs(names) do
			if total <= most * LEFT then return end
			if name ~= made then remove(name) end
		end
	end

	-- Where nothing may be left behind ------------------------------------------------------------

	-- Nil if nothing may be. Else the disk that it's from, if the person's word about that disk may be why, or "-".
	local function kept_from(path)
		--: is(path, String)
		--: returns(Optional(String))
		local directory = root
		while directory ~= "" and not files.find_file_type(directory) do directory = directory:match("^(.*)/") or "" end
		local place = o.get_storage_properties(path, directory == "" and "/" or directory, o.staying)
		if place.is_encrypted ~= false or place.is_removable ~= false or place.needs_password ~= false then return nil end
		local disk = place.disk_id
		local stays = o.staying
		return disk and stays and stays.is_permanent(disk) and disk or "-"
	end

	-- A person has taken back that a disk stays: at once, or before this program ended.
	local reader = nil --: is(reader, Optional(changes.ChangeReader))
	local function look_at_disks()
		local stays = {} --: is(stays, Map(String, Boolean))
		local now = reader or changes.reader(function() look_at_disks() end)
		reader = now
		changes.track_reads(now, function()
			local said = o.staying
			for _, one in ipairs(said and said.list() or {}) do stays[one.disk] = true end
			return true
		end)
		local names = {} --: is(names, List(String))
		for name, own in pairs(all()) do if own.disk ~= "-" and not stays[own.disk] then names[#names + 1] = name end end
		for _, name in ipairs(names) do remove(name) end
	end

	-- The looks -----------------------------------------------------------------------------------

	local count = 0
	local function put(folder, name, bytes, path)
		--: is(folder, String)
		--: is(name, String)
		--: is(bytes, String)
		--: is(path, String)
		--: returns()
		-- Asked again, as making it took a while.
		local disk = kept_from(path)
		if not disk then return end
		count = count + 1
		-- Each of them, as the standard asks for: what make_private makes on the way there others can look into.
		local ok, why = files.make_private(root)
		if ok and folder == failed_in then ok, why = files.make_private(root .. "/fail") end
		if ok then ok, why = files.make_private(root .. "/" .. folder) end
		local new, file = ("%s/%s/%s-%d-%s"):format(root, folder, o.name, count, name), nil
		--: is(file, Optional(on_disk.File))
		if ok then
			if files.status(new) then files.remove(new) end
			file, why = files.create(new)
		end
		if file then
			ok, why = file:write(o.memory.view(bytes))
			file:close()
			if ok then ok, why = files.rename(new, root .. "/" .. folder .. "/" .. name) end
			if not ok then files.remove(new) end
		end
		if not file or not ok then return o.log("can't save a thumbnail: " .. tostring(why)) end
		note(folder .. "/" .. name, { bytes = #bytes, seen_at = o.now_unix_seconds(), disk = disk })
		make_room(folder .. "/" .. name)
	end

	local function find(path, side, told)
		--: is(path, String)
		--: is(side, Number)
		--: is(told, Function({ looks.Found }, {}))
		--: returns()
		local size = SIZES[#SIZES]
		for i = #SIZES, 1, -1 do
			local one = SIZES[i]
			if one and one.side >= side then size = one end
		end
		local folder, own_side = size and size.name or "xx-large", size and size.side or 1024
		local status = files.stat(path)
		-- The standard: of what is in these folders, none are made.
		if not status or path:sub(1, #root + 1) == root .. "/" or path:sub(1, 1) ~= "/" then return told({ bytes = nil, known = nil, has_failed = false, side = own_side, keep = nil }) end
		local address, changed_at, bytes_count = M.address(path), ("%d"):format(status.mtime), ("%d"):format(status.size)
		local name = hash.hex_from_bytes(hash.md5(address)) .. ".png"
		local known_of = nil --: is(known_of, Optional(pictures.ImageInfo))
		local function at(where)
			--: is(where, String)
			--: returns(Optional(String))
			local bytes = files.read_file(root .. "/" .. where .. "/" .. name)
			if not bytes then return nil end
			local says = texts_of(bytes)
			if says["Thumb::URI"] ~= address or says["Thumb::MTime"] ~= changed_at or (says["Thumb::Size"] or bytes_count) ~= bytes_count then return nil end
			if says.Software == o.name then
				local known = all()[where .. "/" .. name]
				if not known or o.now_unix_seconds() - known.seen_at >= A_DAY then note(where .. "/" .. name, { bytes = #bytes, seen_at = o.now_unix_seconds(), disk = known and known.disk or kept_from(path) or "-" }) end
			end
			local w, h, count, alpha = (says[OF_PICTURE] or ""):match("^(%d+) (%d+) (%d+) ([01])$")
			local width, height, pictures_count = tonumber(w), tonumber(h), tonumber(count)
			known_of = nil
			if width and height and pictures_count and width > 0 and height > 0 and pictures_count > 0 then known_of = { width = width, height = height, count = pictures_count, has_alpha = alpha == "1" } end
			return bytes
		end
		local bytes = nil --: is(bytes, Optional(String))
		for _, one in ipairs(SIZES) do if one.side >= side * SHARE then bytes = bytes or at(one.name) end end
		if not bytes and at(failed_in) then return told({ bytes = nil, known = nil, has_failed = true, side = own_side, keep = nil }) end
		if not kept_from(path) then return told({ bytes = bytes, known = known_of, has_failed = false, side = own_side, keep = nil }) end
		local chunks = { create_text_chunk("Software", o.name), create_text_chunk("Thumb::URI", address), create_text_chunk("Thumb::MTime", changed_at),
			create_text_chunk("Thumb::Size", bytes_count) }
		local function keep(image, known, kept)
			--: is(image, Optional(pixel_images.PixelImage))
			--: is(known, Optional(pictures.ImageInfo))
			--: is(kept, Function({ Optional(String) }, {}))
			if not image then
				local pixels = o.memory.UInt32s(1)
				pixels:set(0, 0)
				local nothing = { pixels = pixels, width = 1, height = 1 } --: is(nothing, pixel_images.PixelImage)
				put(failed_in, name, png_encoder.encode_image(nothing, { chunks = chunks }), path)
				return kept(nil)
			end
			if known then chunks[#chunks + 1] = create_text_chunk(OF_PICTURE, ("%d %d %d %d"):format(known.width, known.height, known.count, known.has_alpha and 1 or 0)) end
			local bytes_of = ""
			local go_on = create_step_function(function(pause) bytes_of = png_encoder.encode_image(image, { pause = pause, chunks = chunks }) end)
			local function some()
				local until_ = o.event_loop.now_ms() + SLICE
				while not go_on() do
					if o.event_loop.now_ms() >= until_ then return o.event_loop.schedule(some, 0) end
				end
				put(folder, name, bytes_of, path)
				kept(bytes_of)
			end
			some()
		end
		--: is(keep, looks.Keep)
		-- With bytes as well, as they may be damaged.
		told({ bytes = bytes, known = known_of, has_failed = false, side = own_side, keep = keep })
	end

	local function forget(path)
		--: is(path, String)
		--: returns()
		local name = hash.hex_from_bytes(hash.md5(M.address(path))) .. ".png"
		local folders = { failed_in } --: is(folders, List(String))
		for _, one in ipairs(SIZES) do folders[#folders + 1] = one.name end
		for _, folder in ipairs(folders) do
			local own = folder .. "/" .. name
			if files.status(root .. "/" .. own) then files.remove(root .. "/" .. own) end
			if all()[own] then note(own, nil) end
		end
	end
	look_at_disks()
	return { find = find, forget = forget }
end

return M
