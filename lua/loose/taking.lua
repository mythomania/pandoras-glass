-- What another program gives, by the clipboard or by dragging, as things of their own: files, bytes of some type, or a text.
--
--   taking.type_of(types) -> the best of them that is any use here, or nil
--   taking.take(given, is_file, done): reads it. is_file(path) -> whether it's a file that can be read. done(came, why): a list of what came, which is
--     empty if it was nothing, and why, for people
-- Taken for granted: that a program offers its best types first or at least honestly, and that who offers a file next to its bytes means
-- the file, which has a name and all there is to know about it.
local selections = require("window.selections")

local M = {}

-- One of path, bytes and text. type, name: of bytes, as the other program says.
--: Came = { path = Optional(String), name = Optional(String), bytes = Optional(String), type = Optional(String), text = Optional(String) }
--: Done = Function({ List(Came), Optional(String) }, {})

-- What moves is there before what doesn't, and what is exact before what isn't: a program that converts offers many.
local BYTES = { "image/gif", "image/apng", "image/png", "image/webp", "image/avif", "image/jpeg", "image/tiff", "image/bmp", "audio/flac", "audio/ogg", "audio/mpeg",
	"audio/wav", "audio/x-wav" }
-- What Chromium gives of a picture that is dragged, whatever it is, with ;name="hills.png" behind it.
local ANY = "^application/octet%-stream%f[;%z]"
-- GTK's file managers before GTK 4 give the first line only to each other: whether the files are to be copied or moved.
local FILES = { "text/uri-list", "x-special/gnome-copied-files" }

-- Of all types that fit, in the order in which they are tried.
local function candidates(types)
	--: is(types, Map(String, Boolean))
	local out, text = {}, selections.text_type(types)
	--: is(out, List(String))
	for _, one in ipairs(FILES) do if types[one] then out[#out + 1] = one end end
	local bytes = {}
	--: is(bytes, List(String))
	for _, one in ipairs(BYTES) do if types[one] then bytes[#bytes + 1] = one end end
	if #bytes == 0 then
		for one in pairs(types) do if one:find("^image/%w") or one:find("^audio/%w") then bytes[#bytes + 1] = one end end
		table.sort(bytes)
	end
	-- Cells and words of an office program are offered as pictures of them, too; an address beside a picture says where that is from.
	local is_office = text ~= nil and (types["text/rtf"] or types["application/rtf"] or types["text/richtext"]) ~= nil
	if is_office and text then out[#out + 1] = text end
	for _, one in ipairs(bytes) do out[#out + 1] = one end
	for one in pairs(types) do if one:find(ANY) then out[#out + 1] = one end end
	if text and not is_office then out[#out + 1] = text end
	return out
end
--: is_function(candidates, { Map(String, Boolean) }, { List(String) })

function M.type_of(types)
	--: is(types, Map(String, Boolean))
	return candidates(types)[1]
end
--: is_function(M.type_of, { Map(String, Boolean) }, { Optional(String) })

-- The paths in a list of addresses (RFC 2483), and the first other address.
function M.addresses(list)
	--: is(list, String)
	local paths, other = {}, nil
	--: is(paths, List(String))
	--: is(other, Optional(String))
	for line in list:gmatch("[^\r\n%z]+") do
		-- file:///x, file://localhost/x and file:/x (RFC 8089). Any other host is another machine's.
		local path = line:match("^file://localhost(/.*)$") or line:match("^file://(/.*)$") or line:match("^file:(/[^/].*)$")
		if path then
			paths[#paths + 1] = (path:gsub("%%(%x%x)", function(code) return string.char(tonumber(code, 16) or 0) end))
		elseif line:sub(1, 1) ~= "#" and line:find("^%a[%w+.-]*:") then
			other = other or line
		end
	end
	return paths, other
end
--: is_function(M.addresses, { String }, { List(String), Optional(String) })

function M.take(given, is_file, done)
	--: is(given, selections.Given)
	--: is(is_file, Function({ String }, { Boolean }))
	--: is(done, Done)
	local tried, address, why = candidates(given.types), nil, nil
	--: is(address, Optional(String))
	--: is(why, Optional(String))
	local function finish(came)
		--: is(came, List(Came))
		given.done()
		done(came, why)
	end
	local function go_on(at)
		--: is(at, Number)
		local mime = tried[at]
		if not mime then
			return finish(address and { { text = address } } or {})
		end
		local is_text = mime == selections.text_type(given.types)
		local function came_in(data)
			--: is(data, Optional(String))
			local came = {}
			--: is(came, List(Came))
			if not data or data == "" then return go_on(at + 1) end
			if mime == FILES[1] or mime == FILES[2] then
				local paths, other = M.addresses(data)
				address = address or other
				for _, path in ipairs(paths) do
					if is_file(path) then came[#came + 1] = { path = path } else why = path .. " isn't a file that can be read" end
				end
			elseif mime:find("^image/") or mime:find("^audio/") or mime:find(ANY) then
				came[1] = { bytes = data, name = mime:match(';name="([^"]+)"'), type = not mime:find(ANY) and mime or nil }
			else
				came[1] = { text = data }
			end
			if #came > 0 then finish(came) else go_on(at + 1) end
		end
		--: is_function(came_in, { Optional(String) }, {})
		if is_text then selections.read_text(given, came_in) else given.read(mime, came_in) end
	end
	go_on(1)
end

return M
