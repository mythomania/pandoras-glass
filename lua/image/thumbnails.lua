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
local indexed_source = require("search.indexed_source")
local create_inflate = require("inflate")
local previews = require("image.previews")
local memories = require("bind.memory")
local file_system = require("files.file_system")
local pictures = require("image.image")
local png_file = require("draw.png_file")
local raster = require("draw.raster")
local results = require("results")
local permanent_drives = require("files.permanent_drives")

local M = {}

--: ThumbnailCacheOptions = { files = file_system.Files, memory = memories.Memory, event_loop = results.EventLoop, now_unix_seconds = Function({}, { Number }), get_storage_properties = indexed_source.GetStorageProperties, permanent_drives = Optional(permanent_drives.PermanentDrives), root = String, private_folder_path = String, name = String, get_max_byte_count = Function({}, { Number }), log = Function({ String }, {}) }
-- seen_at: when it was last looked at (Unix seconds), as noted once a day. disk: what it goes with, once the person takes back that this disk stays, or "-".
--: OwnThumbnail = { byte_count = Number, last_seen_unix_seconds = Number, permanent_disk_id = String }

local THUMBNAIL_SIZES = { { name = "normal", side = 128 }, { name = "large", side = 256 }, { name = "x-large", side = 512 }, { name = "xx-large", side = 1024 } }
-- One is enough with so much of what is asked for.
local MIN_SIZE_RATIO = 3 / 4
-- Raised when more kinds of files can be read, so that those that failed are tried again.
local FAILED_THUMBNAILS_VERSION = 2
-- For how long it writes until the program can do something else (ms).
local MAX_SLICE_MS = 4
-- What a file says about itself is no longer than that, unpacked as well; and it's in so much of its beginning.
local MAX_TEXT_BYTES, MAX_HEADER_BYTES = 16384, 65536
-- Below the limit by so much, so that not each new one makes another go.
local TARGET_FILL_RATIO = 0.9
-- In seconds.
local SECONDS_PER_DAY = 86400
-- What a program adds of its own begins with X- (the standard, 5.2): width, height, how many pictures, and whether it has alpha.
local IMAGE_INFO_KEYWORD = "X-Picture::Known"

local function read_uint32(bytes, position)
	--: is(bytes, String)
	--: is(position, Number)
	--: returns(Optional(Number))
	local a, b, c, d = bytes:byte(position, position + 3)
	return a and b and c and d and a * 2 ^ 24 + b * 65536 + c * 256 + d or nil
end

-- As GLib writes it: every program has to come to the same name.
function M.file_uri_from_path(path)
	--: is(path, String)
	--: returns(String)
	return "file://" .. path:gsub("[^%w!$&'()*+,%-./:=@_~]", function(byte)
		--: is(byte, String)
		return ("%%%02X"):format(byte:byte() or 0)
	end)
end

function M.create_thumbnail_cache(o)
	--: is(o, ThumbnailCacheOptions)
	--: returns(previews.PreviewCache)
	local files, root, inflate, write_png = o.files, o.root, create_inflate(o.memory), png_file(o.memory)
	local failed_folder = "fail/" .. o.name .. "-" .. FAILED_THUMBNAILS_VERSION

	-- What a PNG says about itself before its pixels (PNG, 11.3.3). Qt packs what is long.
	local function read_png_texts(bytes)
		--: is(bytes, String)
		--: returns(Map(String, String))
		local texts = {} --: is(texts, Map(String, String))
		if bytes:sub(1, 8) ~= "\137PNG\r\n\26\n" then return texts end
		local position = 9
		while true do
			local byte_count, chunk_type = read_uint32(bytes, position), bytes:sub(position + 4, position + 7)
			if not byte_count or chunk_type == "IDAT" or chunk_type == "IEND" or position + 11 + byte_count > #bytes then return texts end
			if (chunk_type == "tEXt" or chunk_type == "zTXt") and byte_count <= MAX_TEXT_BYTES then
				local name, text = bytes:sub(position + 8, position + 7 + byte_count):match("^([^%z]+)%z(.*)$")
				if name and text and chunk_type == "zTXt" then
					local parts, size, decoder = {}, 0, inflate.create_decoder()
					--: is(parts, List(String)); is(size, Number)
					local ok = decoder:push(text:sub(2), function(part)
						size = size + #part
						if size <= MAX_TEXT_BYTES then parts[#parts + 1] = part end
					end)
					text = ok and size <= MAX_TEXT_BYTES and table.concat(parts) or nil
				end
				if name and text then texts[name] = text end
			end
			position = position + 12 + byte_count
		end
	end

	-- What this program made ----------------------------------------------------------------------

	-- "x-large/<name>": what is known of it. As a list of its own, since the folder has everybody's, and can have a great many. The last line about one counts.
	local own_thumbnails, total_byte_count, list_file = nil, 0, nil
	--: is(own_thumbnails, Optional(Map(String, OwnThumbnail))); is(total_byte_count, Number); is(list_file, Optional(file_system.File))
	local function create_list_line(name, own_thumbnail)
		--: is(name, String)
		--: is(own_thumbnail, OwnThumbnail)
		--: returns(String)
		return ("%s %d %d %s\n"):format(name, own_thumbnail.byte_count, own_thumbnail.last_seen_unix_seconds, own_thumbnail.permanent_disk_id)
	end
	local function get_own_thumbnails()
		--: returns(Map(String, OwnThumbnail))
		local loaded_thumbnails = own_thumbnails
		if loaded_thumbnails then return loaded_thumbnails end
		local thumbnails, lines = {}, {}
		--: is(thumbnails, Map(String, OwnThumbnail)); is(lines, List(String))
		for name, byte_count_text, seen_text, disk_id in (files.read_file(o.private_folder_path .. "/made") or ""):gmatch("(%S+) (%d+) (%d+) (%S+)\n") do
			local byte_count, last_seen = tonumber(byte_count_text), tonumber(seen_text)
			if name and byte_count and last_seen and disk_id then thumbnails[name] = byte_count > 0 and { byte_count = byte_count, last_seen_unix_seconds = last_seen, permanent_disk_id = disk_id } or nil end
		end
		for name, own_thumbnail in pairs(thumbnails) do
			total_byte_count = total_byte_count + own_thumbnail.byte_count
			lines[#lines + 1] = create_list_line(name, own_thumbnail)
		end
		own_thumbnails = thumbnails
		-- Without what is said twice. What is written later goes to the end of the same file.
		local new_list_path = o.private_folder_path .. "/made.new"
		if files.status(new_list_path) then files.remove(new_list_path) end
		local ok, error_message = files.make_private(o.private_folder_path)
		local file = nil --: is(file, Optional(file_system.File))
		if ok then file, error_message = files.create(new_list_path) end
		if file then
			ok, error_message = file:write(o.memory.view(table.concat(lines)))
			if ok then ok, error_message = files.rename(new_list_path, o.private_folder_path .. "/made") end
			if ok then list_file = file else file:close() end
		end
		if not list_file then o.log("can't save the list of our thumbnails: " .. tostring(error_message)) end
		return thumbnails
	end
	local function record_thumbnail(name, own_thumbnail)
		--: is(name, String)
		--: is(own_thumbnail, Optional(OwnThumbnail))
		--: returns()
		local thumbnails = get_own_thumbnails()
		local old_thumbnail = thumbnails[name]
		thumbnails[name], total_byte_count = own_thumbnail, total_byte_count - (old_thumbnail and old_thumbnail.byte_count or 0) + (own_thumbnail and own_thumbnail.byte_count or 0)
		if list_file then list_file:write(o.memory.view(create_list_line(name, own_thumbnail or { byte_count = 0, last_seen_unix_seconds = 0, permanent_disk_id = "-" }))) end
	end
	-- Another program may have put its own there since.
	local function is_own_file(name)
		--: is(name, String)
		--: returns(Boolean)
		local file = files.open(root .. "/" .. name)
		local header = file and file:read(MAX_HEADER_BYTES)
		if file then file:close() end
		return header ~= nil and read_png_texts(header).Software == o.name
	end
	local function remove_thumbnail(name)
		--: is(name, String)
		--: returns()
		if is_own_file(name) then files.remove(root .. "/" .. name) end
		record_thumbnail(name, nil)
	end
	local function remove_least_recently_seen(new_name)
		--: is(new_name, String)
		--: returns()
		local max_byte_count = o.get_max_byte_count()
		if total_byte_count <= max_byte_count then return end
		local names, thumbnails = {}, get_own_thumbnails() --: is(names, List(String))
		for name in pairs(thumbnails) do names[#names + 1] = name end
		table.sort(names, function(a, b)
			local first, second = thumbnails[a], thumbnails[b]
			return (first and first.last_seen_unix_seconds or 0) < (second and second.last_seen_unix_seconds or 0)
		end)
		for _, name in ipairs(names) do
			if total_byte_count <= max_byte_count * TARGET_FILL_RATIO then return end
			if name ~= new_name then remove_thumbnail(name) end
		end
	end

	-- Where nothing may be left behind ------------------------------------------------------------

	-- Nil if nothing may be. Else the disk that it's from, if the person's word about that disk may be why, or "-".
	local function get_storage_permission(path)
		--: is(path, String)
		--: returns(Optional(String))
		local directory = root
		while directory ~= "" and not files.find_file_type(directory) do directory = directory:match("^(.*)/") or "" end
		local storage_properties = o.get_storage_properties(path, directory == "" and "/" or directory, o.permanent_drives)
		if storage_properties.is_encrypted ~= false or storage_properties.is_removable ~= false or storage_properties.needs_password ~= false then return nil end
		local disk_id = storage_properties.disk_id
		local drives = o.permanent_drives
		return disk_id and drives and drives.is_permanent(disk_id) and disk_id or "-"
	end

	-- A person has taken back that a disk stays: at once, or before this program ended.
	local change_reader = nil --: is(change_reader, Optional(changes.ChangeReader))
	local function remove_thumbnails_of_impermanent_disks()
		local is_disk_permanent = {} --: is(is_disk_permanent, Map(String, Boolean))
		local current_reader = change_reader or changes.reader(function() remove_thumbnails_of_impermanent_disks() end)
		change_reader = current_reader
		changes.track_reads(current_reader, function()
			local drives = o.permanent_drives
			for _, permanent_drive in ipairs(drives and drives.list() or {}) do is_disk_permanent[permanent_drive.disk] = true end
			return true
		end)
		local names = {} --: is(names, List(String))
		for name, own_thumbnail in pairs(get_own_thumbnails()) do if own_thumbnail.permanent_disk_id ~= "-" and not is_disk_permanent[own_thumbnail.permanent_disk_id] then names[#names + 1] = name end end
		for _, name in ipairs(names) do remove_thumbnail(name) end
	end

	-- The looks -----------------------------------------------------------------------------------

	local temporary_file_count = 0
	local function save_thumbnail(folder, name, bytes, path)
		--: is(folder, String)
		--: is(name, String)
		--: is(bytes, String)
		--: is(path, String)
		--: returns()
		-- Asked again, as making it took a while.
		local disk_id = get_storage_permission(path)
		if not disk_id then return end
		temporary_file_count = temporary_file_count + 1
		-- Each of them, as the standard asks for: what make_private makes on the way there others can look into.
		local ok, error_message = files.make_private(root)
		if ok and folder == failed_folder then ok, error_message = files.make_private(root .. "/fail") end
		if ok then ok, error_message = files.make_private(root .. "/" .. folder) end
		local temporary_path, file = ("%s/%s/%s-%d-%s"):format(root, folder, o.name, temporary_file_count, name), nil
		--: is(file, Optional(file_system.File))
		if ok then
			if files.status(temporary_path) then files.remove(temporary_path) end
			file, error_message = files.create(temporary_path)
		end
		if file then
			ok, error_message = file:write(o.memory.view(bytes))
			file:close()
			if ok then ok, error_message = files.rename(temporary_path, root .. "/" .. folder .. "/" .. name) end
			if not ok then files.remove(temporary_path) end
		end
		if not file or not ok then return o.log("can't save a thumbnail: " .. tostring(error_message)) end
		record_thumbnail(folder .. "/" .. name, { byte_count = #bytes, last_seen_unix_seconds = o.now_unix_seconds(), permanent_disk_id = disk_id })
		remove_least_recently_seen(folder .. "/" .. name)
	end

	local function find_preview(path, requested_side_px, callback)
		--: is(path, String)
		--: is(requested_side_px, Number)
		--: is(callback, Function({ previews.CachedPreview }, {}))
		--: returns()
		local thumbnail_size = THUMBNAIL_SIZES[#THUMBNAIL_SIZES]
		for i = #THUMBNAIL_SIZES, 1, -1 do
			local candidate = THUMBNAIL_SIZES[i]
			if candidate and candidate.side >= requested_side_px then thumbnail_size = candidate end
		end
		local folder, thumbnail_side_px = thumbnail_size and thumbnail_size.name or "xx-large", thumbnail_size and thumbnail_size.side or 1024
		local status = files.stat(path)
		-- The standard: of what is in these folders, none are made.
		if not status or path:sub(1, #root + 1) == root .. "/" or path:sub(1, 1) ~= "/" then return callback({ bytes = nil, image_info = nil, has_failed = false, requested_side_px = thumbnail_side_px, store_preview = nil }) end
		local file_uri, changed_at, file_size = M.file_uri_from_path(path), ("%d"):format(status.mtime), ("%d"):format(status.size)
		local name = hash.hex_from_bytes(hash.md5(file_uri)) .. ".png"
		local image_info = nil --: is(image_info, Optional(pictures.ImageInfo))
		local function read_matching_thumbnail(folder_name)
			--: is(folder_name, String)
			--: returns(Optional(String))
			local bytes = files.read_file(root .. "/" .. folder_name .. "/" .. name)
			if not bytes then return nil end
			local texts = read_png_texts(bytes)
			if texts["Thumb::URI"] ~= file_uri or texts["Thumb::MTime"] ~= changed_at or (texts["Thumb::Size"] or file_size) ~= file_size then return nil end
			if texts.Software == o.name then
				local own_thumbnail = get_own_thumbnails()[folder_name .. "/" .. name]
				if not own_thumbnail or o.now_unix_seconds() - own_thumbnail.last_seen_unix_seconds >= SECONDS_PER_DAY then record_thumbnail(folder_name .. "/" .. name, { byte_count = #bytes, last_seen_unix_seconds = o.now_unix_seconds(), permanent_disk_id = own_thumbnail and own_thumbnail.permanent_disk_id or get_storage_permission(path) or "-" }) end
			end
			local width_text, height_text, frame_count_text, alpha_text = (texts[IMAGE_INFO_KEYWORD] or ""):match("^(%d+) (%d+) (%d+) ([01])$")
			local width, height, frame_count = tonumber(width_text), tonumber(height_text), tonumber(frame_count_text)
			image_info = nil
			if width and height and frame_count and width > 0 and height > 0 and frame_count > 0 then image_info = { width = width, height = height, frame_count = frame_count, has_alpha = alpha_text == "1" } end
			return bytes
		end
		local bytes = nil --: is(bytes, Optional(String))
		for _, candidate in ipairs(THUMBNAIL_SIZES) do if candidate.side >= requested_side_px * MIN_SIZE_RATIO then bytes = bytes or read_matching_thumbnail(candidate.name) end end
		if not bytes and read_matching_thumbnail(failed_folder) then return callback({ bytes = nil, image_info = nil, has_failed = true, requested_side_px = thumbnail_side_px, store_preview = nil }) end
		if not get_storage_permission(path) then return callback({ bytes = bytes, image_info = image_info, has_failed = false, requested_side_px = thumbnail_side_px, store_preview = nil }) end
		local png_texts = { "Software\0" .. o.name, "Thumb::URI\0" .. file_uri, "Thumb::MTime\0" .. changed_at, "Thumb::Size\0" .. file_size } --: is(png_texts, List(String))
		local function store_preview(image, source_image_info, stored_callback)
			--: is(image, Optional(raster.Image))
			--: is(source_image_info, Optional(pictures.ImageInfo))
			--: is(stored_callback, Function({ Optional(String) }, {}))
			if not image then
				local pixels = o.memory.UInt32s(1)
				pixels:set(0, 0)
				local empty_image = { px = pixels, w = 1, h = 1 } --: is(empty_image, raster.Image)
				save_thumbnail(failed_folder, name, write_png(empty_image, nil, png_texts), path)
				return stored_callback(nil)
			end
			if source_image_info then png_texts[#png_texts + 1] = ("%s\0%d %d %d %d"):format(IMAGE_INFO_KEYWORD, source_image_info.width, source_image_info.height, source_image_info.frame_count, source_image_info.has_alpha and 1 or 0) end
			local png_bytes = ""
			local run_next_step = create_step_function(function(pause) png_bytes = write_png(image, pause, png_texts) end)
			local function write_slice()
				local slice_end_ms = o.event_loop.now_ms() + MAX_SLICE_MS
				while not run_next_step() do
					if o.event_loop.now_ms() >= slice_end_ms then return o.event_loop.schedule(write_slice, 0) end
				end
				save_thumbnail(folder, name, png_bytes, path)
				stored_callback(png_bytes)
			end
			write_slice()
		end
		--: is(store_preview, previews.StorePreview)
		-- With bytes as well, as they may be damaged.
		callback({ bytes = bytes, image_info = image_info, has_failed = false, requested_side_px = thumbnail_side_px, store_preview = store_preview })
	end

	local function forget_previews(path)
		--: is(path, String)
		--: returns()
		local name = hash.hex_from_bytes(hash.md5(M.file_uri_from_path(path))) .. ".png"
		local folders = { failed_folder } --: is(folders, List(String))
		for _, thumbnail_size in ipairs(THUMBNAIL_SIZES) do folders[#folders + 1] = thumbnail_size.name end
		for _, folder in ipairs(folders) do
			local own = folder .. "/" .. name
			if files.status(root .. "/" .. own) then files.remove(root .. "/" .. own) end
			if get_own_thumbnails()[own] then record_thumbnail(own, nil) end
		end
	end
	remove_thumbnails_of_impermanent_disks()
	return { find_preview = find_preview, forget_previews = forget_previews }
end

return M
