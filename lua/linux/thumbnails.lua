-- picture.looks for Linux: freedesktop.org's Thumbnail Managing Standard, 0.9.0 (specifications.freedesktop.org/thumbnail/latest), which GNOME's and KDE's file managers follow. So
-- each has what the others made.
--
--   thumbnails.new({ files, memory, tools, unix_time, root, own, name, most_bytes, log }) -> a Looks
--     root: $XDG_CACHE_HOME/thumbnails; with any other folder it's only ours. own: a folder that only this program has, for the list of what it made. name: what this program is called there.
--     most_bytes(): of what this program made, above which goes what nobody has looked at for the longest
--
-- The files are small, so they're read and written at once.
local hash = require("web.hash")
local inflates = require("inflate")
local linux_files = require("linux.files")
local looks = require("picture.looks")
local memories = require("bind.memory")
local png_file = require("draw.png_file")
local raster = require("draw.raster")
local results = require("results")

local M = {}

--: Options = { files = linux_files.M, memory = memories.Memory, tools = results.Tools, unix_time = Function({}, { Number }), root = String, own = String, name = String, most_bytes = Function({}, { Number }), log = Function({ String }, {}) }
-- seen_at: when it was last looked at (Unix seconds), as noted once a day.
--: Own = { bytes = Number, seen_at = Number }
--: Mount = { path = String, source = String }

local SIZES = { { name = "normal", side = 128 }, { name = "large", side = 256 }, { name = "x-large", side = 512 }, { name = "xx-large", side = 1024 } }
-- One is enough with so much of what is asked for.
local SHARE = 3 / 4
-- Raised when more kinds of files can be read, so that those that failed are tried again.
local READS = 1
-- For how long it writes until the program can do something else (ms).
local SLICE = 4
-- What a file says about itself is no longer than that, unpacked as well; and it's in so much of its beginning.
local MOST_TEXT, MOST_BEFORE = 16384, 65536
-- Below the limit by so much, so that not each new one makes another go.
local LEFT = 0.9
-- In seconds.
local A_DAY = 86400

local function four(bytes, at)
	--: is(bytes, String)
	--: is(at, Number)
	local a, b, c, d = bytes:byte(at, at + 3)
	return a and b and c and d and a * 2 ^ 24 + b * 65536 + c * 256 + d or nil
end
--: is_function(four, { String, Number }, { Optional(Number) })

-- As GLib writes it: every program has to come to the same name.
function M.address(path)
	--: is(path, String)
	return "file://" .. path:gsub("[^%w!$&'()*+,%-./:=@_~]", function(one)
		--: is(one, String)
		return ("%%%02X"):format(one:byte() or 0)
	end)
end

function M.new(o)
	--: is(o, Options)
	local files, root, unpacker, write = o.files, o.root, inflates(o.memory), png_file(o.memory)
	local failed_in = "fail/" .. o.name .. "-" .. READS

	-- What a PNG says about itself before its pixels (PNG, 11.3.3). Qt packs what is long.
	local function texts_of(bytes)
		--: is(bytes, String)
		local out = {} --: is(out, Map(String, String))
		if bytes:sub(1, 8) ~= "\137PNG\r\n\26\n" then return out end
		local at = 9
		while true do
			local count, kind = four(bytes, at), bytes:sub(at + 4, at + 7)
			if not count or kind == "IDAT" or kind == "IEND" or at + 11 + count > #bytes then return out end
			if (kind == "tEXt" or kind == "zTXt") and count <= MOST_TEXT then
				local name, text = bytes:sub(at + 8, at + 7 + count):match("^([^%z]+)%z(.*)$")
				if name and text and kind == "zTXt" then
					local parts, size, decoder = {}, 0, unpacker.decoder()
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
	--: is_function(texts_of, { String }, { Map(String, String) })

	-- What this program made ----------------------------------------------------------------------

	-- "x-large/<name>": what is known of it. As a list of its own, since the folder has everybody's, and can have a great many. The last line about one counts.
	local owned, total, list = nil, 0, nil
	--: is(owned, Optional(Map(String, Own))); is(total, Number); is(list, Optional(linux_files.File))
	local function line(name, own)
		--: is(name, String)
		--: is(own, Own)
		return ("%s %d %d\n"):format(name, own.bytes, own.seen_at)
	end
	local function all()
		local there = owned
		if there then return there end
		local out, lines = {}, {}
		--: is(out, Map(String, Own)); is(lines, List(String))
		for name, bytes, seen_at in (files.read_file(o.own .. "/made") or ""):gmatch("(%S+) (%d+) (%d+)\n") do
			local count, when = tonumber(bytes), tonumber(seen_at)
			if name and count and when then out[name] = count > 0 and { bytes = count, seen_at = when } or nil end
		end
		for name, own in pairs(out) do
			total = total + own.bytes
			lines[#lines + 1] = line(name, own)
		end
		owned = out
		-- Without what is said twice. What is written later goes to the end of the same file.
		local new = o.own .. "/made.new"
		if files.status(new) then files.remove(new) end
		local ok, why = files.make_private(o.own)
		local file = nil --: is(file, Optional(linux_files.File))
		if ok then file, why = files.create(new) end
		if file then
			ok, why = file:write(o.memory.view(table.concat(lines)))
			if ok then ok, why = files.rename(new, o.own .. "/made") end
			if ok then list = file else file:close() end
		end
		if not list then o.log("cannot note which small looks are ours: " .. tostring(why)) end
		return out
	end
	--: is_function(all, {}, { Map(String, Own) })
	local function note(name, own)
		--: is(name, String)
		--: is(own, Optional(Own))
		local known = all()
		local before = known[name]
		known[name], total = own, total - (before and before.bytes or 0) + (own and own.bytes or 0)
		if list then list:write(o.memory.view(line(name, own or { bytes = 0, seen_at = 0 }))) end
	end
	-- Another program may have put its own there since.
	local function is_ours(name)
		--: is(name, String)
		local file = files.open(root .. "/" .. name)
		local begins = file and file:read(MOST_BEFORE)
		if file then file:close() end
		return begins ~= nil and texts_of(begins).Software == o.name
	end
	local function make_room(made)
		--: is(made, String)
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
			if name ~= made then
				if is_ours(name) then files.remove(root .. "/" .. name) end
				note(name, nil)
			end
		end
	end

	-- Where nothing may be left behind ------------------------------------------------------------

	-- proc_pid_mountinfo(5): what would break the line is written in octal.
	local function plain(text)
		--: is(text, String)
		return (text:gsub("\\(%d%d%d)", function(digits) return string.char((tonumber(digits, 8) or 0) % 256) end))
	end
	local function mount_of(path)
		--: is(path, String)
		local best = nil --: is(best, Optional(Mount))
		for each in (files.read_file("/proc/self/mountinfo") or ""):gmatch("[^\n]+") do
			local at, source = each:match("^%d+ %d+ %S+ %S+ (%S+) .- %- %S+ (%S+)")
			local place = at and plain(at)
			-- The last one at a place is what is seen there.
			if place and source and (place == "/" or path == place or path:sub(1, #place + 1) == place .. "/") and (not best or #place >= #best.path) then best = { path = place, source = plain(source) } end
		end
		return best
	end
	--: is_function(mount_of, { String }, { Optional(Mount) })
	-- Whether a disk stays where it is, and isn't one that is only readable for now.
	local function is_fixed(device)
		--: is(device, String)
		local own = files.realpath("/sys/class/block/" .. device)
		if not own or (files.read_file(own .. "/dm/uuid") or ""):sub(1, 6) == "CRYPT-" then return false end
		-- LVM and the like: as what is below it.
		local below = files.list(own .. "/slaves") or {}
		for _, one in ipairs(below) do if not is_fixed(one.name) then return false end end
		if #below > 0 then return true end
		-- A partition's own disk is the folder around it. What is virtual here is a file that is mounted.
		local disk = files.kind(own .. "/partition") and own:match("^(.*)/") or own
		return files.read_file(disk .. "/removable") == "0\n" and not own:find("/usb%d") and not own:find("/devices/virtual/", 1, true) and files.read_file(disk .. "/device/type") ~= "SD\n"
	end
	--: is_function(is_fixed, { String }, { Boolean })
	-- Nothing is left behind of what is only open or plugged in for now: an encrypted folder or disk, an archive, a stick, another computer's; nor of what is in memory. If the looks are kept in
	-- the same place, it's as well protected as they are.
	local function may_keep_from(own, there)
		--: is(own, Mount)
		--: is(there, Mount)
		if own.path == there.path then return true end
		if own.source:sub(1, 5) ~= "/dev/" then return false end
		return own.source == there.source or is_fixed((files.realpath(own.source) or own.source):match("[^/]*$") or "")
	end
	--: is_function(may_keep_from, { Mount, Mount }, { Boolean })
	local function may_keep(path)
		--: is(path, String)
		local real, place = files.realpath(path), root
		while place ~= "" and not files.kind(place) do place = place:match("^(.*)/") or "" end
		local own, there = real and mount_of(real), mount_of(files.realpath(place == "" and "/" or place) or "/")
		return own ~= nil and there ~= nil and may_keep_from(own, there)
	end

	-- The looks -----------------------------------------------------------------------------------

	local count = 0
	local function put(folder, name, bytes)
		--: is(folder, String)
		--: is(name, String)
		--: is(bytes, String)
		count = count + 1
		-- Each of them, as the standard asks for: what make_private makes on the way there others can look into.
		local ok, why = files.make_private(root)
		if ok and folder == failed_in then ok, why = files.make_private(root .. "/fail") end
		if ok then ok, why = files.make_private(root .. "/" .. folder) end
		local new, file = ("%s/%s/%s-%d-%s"):format(root, folder, o.name, count, name), nil
		--: is(file, Optional(linux_files.File))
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
		if not file or not ok then return o.log("cannot keep a small look: " .. tostring(why)) end
		note(folder .. "/" .. name, { bytes = #bytes, seen_at = o.unix_time() })
		make_room(folder .. "/" .. name)
	end

	local function find(path, side, told)
		--: is(path, String)
		--: is(side, Number)
		--: is(told, Function({ looks.Found }, {}))
		local size = SIZES[#SIZES]
		for i = #SIZES, 1, -1 do
			local one = SIZES[i]
			if one and one.side >= side then size = one end
		end
		local folder, own_side = size and size.name or "xx-large", size and size.side or 1024
		local status = files.stat(path)
		-- The standard: of what is in these folders, none are made.
		if not status or path:sub(1, #root + 1) == root .. "/" or path:sub(1, 1) ~= "/" then return told({ bytes = nil, has_failed = false, side = own_side, keep = nil }) end
		local address, changed_at, bytes_count = M.address(path), ("%d"):format(status.mtime), ("%d"):format(status.size)
		local name = hash.hex(hash.md5(address)) .. ".png"
		local function at(where)
			--: is(where, String)
			local bytes = files.read_file(root .. "/" .. where .. "/" .. name)
			if not bytes then return nil end
			local says = texts_of(bytes)
			if says["Thumb::URI"] ~= address or says["Thumb::MTime"] ~= changed_at or (says["Thumb::Size"] or bytes_count) ~= bytes_count then return nil end
			if says.Software == o.name then
				local known = all()[where .. "/" .. name]
				if not known or o.unix_time() - known.seen_at >= A_DAY then note(where .. "/" .. name, { bytes = #bytes, seen_at = o.unix_time() }) end
			end
			return bytes
		end
		--: is_function(at, { String }, { Optional(String) })
		local bytes = nil --: is(bytes, Optional(String))
		for _, one in ipairs(SIZES) do if one.side >= side * SHARE then bytes = bytes or at(one.name) end end
		if not bytes and at(failed_in) then return told({ bytes = nil, has_failed = true, side = own_side, keep = nil }) end
		if not may_keep(path) then return told({ bytes = bytes, has_failed = false, side = own_side, keep = nil }) end
		local texts = { "Software\0" .. o.name, "Thumb::URI\0" .. address, "Thumb::MTime\0" .. changed_at, "Thumb::Size\0" .. bytes_count } --: is(texts, List(String))
		local function keep(image, kept)
			--: is(image, Optional(raster.Image))
			--: is(kept, Function({ Optional(String) }, {}))
			if not image then
				local pixels = o.memory.UInt32s(1)
				pixels:set(0, 0)
				local nothing = { px = pixels, w = 1, h = 1 } --: is(nothing, raster.Image)
				put(failed_in, name, write(nothing, nil, texts))
				return kept(nil)
			end
			local bytes_of = ""
			local go_on = in_pieces(function(pause) bytes_of = write(image, pause, texts) end)
			local function some()
				local until_ = o.tools.now_ms() + SLICE
				while not go_on() do
					if o.tools.now_ms() >= until_ then return o.tools.wake(some, 0) end
				end
				put(folder, name, bytes_of)
				kept(bytes_of)
			end
			some()
		end
		--: is(keep, looks.Keep)
		-- With bytes as well, as they may be damaged.
		told({ bytes = bytes, has_failed = false, side = own_side, keep = keep })
	end

	local function forget(path)
		--: is(path, String)
		local name = hash.hex(hash.md5(M.address(path))) .. ".png"
		local folders = { failed_in } --: is(folders, List(String))
		for _, one in ipairs(SIZES) do folders[#folders + 1] = one.name end
		for _, folder in ipairs(folders) do
			local own = folder .. "/" .. name
			if files.status(root .. "/" .. own) then files.remove(root .. "/" .. own) end
			if all()[own] then note(own, nil) end
		end
	end
	return { find = find, forget = forget }
end
--: is_function(M.new, { Options }, { looks.Looks })

return M
