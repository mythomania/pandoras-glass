-- What another program gives, by the clipboard or by dragging, as things of their own: files, bytes of some type, or a text.
--
--   taking.type_of(types) -> the best of them that is any use here, or nil
--   taking.take(given, tools, done): reads it. done(came, why): a list of what came, which is empty if it was nothing, and why, for people. tools:
--     is_there(path) -> whether it's a file or a folder that can be read. later(fn): calls it when nobody waits for an answer any more
--   taking.picture_types(types) -> the types of a picture among them, best first. Firefox offers some that turn out to be empty. taking.name_type(types) -> the type that tells its name, or nil; plain(data) -> the text of that
--   taking.about(types) -> the types of them that only tell what is known about the rest, such as its address
-- Taken for granted: that a program offers its best types first or at least honestly, and that who offers a file next to its bytes means
-- the file, which has a name and all there is to know about it.
local encodings = require("unicode.encodings")
local link_files = require("files.link_files")
local selections = require("window.selections")

local M = {}

-- One of path, bytes, text and link. type, name: of bytes, as the other program says; type of a text: "text/html" if it's that, otherwise nil. link: an address, of which nothing else came.
-- is_converted: the other program made the bytes from a file that it doesn't give. from: the address of the bytes themselves. title: what the other program calls it.
--: Came = { is_converted = Optional(Boolean), path = Optional(String), name = Optional(String), bytes = Optional(String), type = Optional(String), text = Optional(String), link = Optional(String), from = Optional(String), title = Optional(String) }
--: Done = Function({ List(Came), Optional(String) }, {})
--: Tools = { is_there = Function({ String }, { Boolean }), later = Function({ Function({}, {}) }, {}) }
-- picture: where the picture that is dragged is from. link: where what is dragged leads to.
--: About = { picture = Optional(String), link = Optional(String), title = Optional(String), name = Optional(String) }

-- What moves is there before what doesn't, and what is exact before what isn't: a program that converts offers many.
local BYTES = { "image/gif", "image/apng", "image/png", "image/webp", "image/avif", "image/jpeg", "image/tiff", "image/bmp", "audio/flac", "audio/ogg", "audio/mpeg",
	"audio/wav", "audio/x-wav" }
-- What Chromium gives of a picture that is dragged, whatever it is, with ;name="hills.png" behind it.
local ANY = "^application/octet%-stream%f[;%z]"
-- GTK's file managers before GTK 4 give the first line only to each other: whether the files are to be copied or moved.
local FILES = { "text/uri-list", "x-special/gnome-copied-files" }
-- Browsers say in these where something is from. Firefox gives the first two only with a picture, in UTF-16 like the third; Chromium has the third in UTF-8, and none of the first two. Read in this order, so that a later one only adds
-- what is missing.
-- Not read: "DELETE", which Firefox also offers. It never answers that, and nothing after it.
local PROMISED, PROMISED_NAME, MOZ_URL, HTML = "application/x-moz-file-promise-url", "application/x-moz-file-promise-dest-filename", "text/x-moz-url", "text/html"
local ABOUT = { PROMISED, PROMISED_NAME, HTML, MOZ_URL }

-- Of all types that fit, in the order in which they are tried.
local function candidates(types)
	--: is(types, Map(String, Boolean))
	local out, text = {}, selections.text_type(types)
	--: is(out, List(String))
	for _, one in ipairs(FILES) do if types[one] then out[#out + 1] = one end end
	local bytes = {}
	--: is(bytes, List(String))
	-- That is the file as it was, and the others would be made from it.
	for one in pairs(types) do if one:find(ANY) then out[#out + 1] = one end end
	for _, one in ipairs(BYTES) do if types[one] then bytes[#bytes + 1] = one end end
	if #bytes == 0 then
		for one in pairs(types) do if one:find("^image/%w") or one:find("^audio/%w") then bytes[#bytes + 1] = one end end
		table.sort(bytes)
	end
	-- Cells and words of an office program are offered as pictures of them, too; an address beside a picture says where that is from.
	local is_office = text ~= nil and (types["text/rtf"] or types["application/rtf"] or types["text/richtext"]) ~= nil
	if is_office and text then out[#out + 1] = text end
	for _, one in ipairs(bytes) do out[#out + 1] = one end
	if text and not is_office then out[#out + 1] = text end
	if #out == 0 and types[HTML] then out[1] = HTML end
	return out
end
--: is_function(candidates, { Map(String, Boolean) }, { List(String) })

function M.type_of(types)
	--: is(types, Map(String, Boolean))
	return candidates(types)[1]
end
--: is_function(M.type_of, { Map(String, Boolean) }, { Optional(String) })

function M.picture_types(types)
	--: is(types, Map(String, Boolean))
	local out = {} --: is(out, List(String))
	for _, one in ipairs(candidates(types)) do if one:find("^image/") or one:find(ANY) then out[#out + 1] = one end end
	return out
end
--: is_function(M.picture_types, { Map(String, Boolean) }, { List(String) })

function M.name_type(types)
	--: is(types, Map(String, Boolean))
	return types[PROMISED_NAME] and PROMISED_NAME or nil
end
--: is_function(M.name_type, { Map(String, Boolean) }, { Optional(String) })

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

-- Firefox writes UTF-16, without a mark.
local function plain(data)
	--: is(data, String)
	if data:find("%z") then data = encodings.decoded(data, "utf-16le") end
	return (data:gsub("%z", ""))
end
--: is_function(plain, { String }, { String })
M.plain = plain

local function is_address(text)
	--: is(text, String)
	return text:find("^%a[%w+.-]*:%S+$") ~= nil and not text:find("^[Dd][Aa][Tt][Aa]:") and not text:find("^[Bb][Ll][Oo][Bb]:") and #text < 8192
end
--: is_function(is_address, { String }, { Boolean })

local NAMED = { amp = "&", lt = "<", gt = ">", quot = '"', apos = "'", nbsp = " " } --: is(NAMED, Map(String, String))
-- An attribute of the first tag with this name.
local function attribute(html, tag, name)
	--: is(html, String); is(tag, String); is(name, String)
	local inside = html:match("<" .. tag .. "%s([^>]*)>")
	if not inside then return nil end
	inside = " " .. inside
	local found = inside:match("%s" .. name .. '%s*=%s*"([^"]*)"') or inside:match("%s" .. name .. "%s*=%s*'([^']*)'")
	if type(found) ~= "string" then return nil end
	found = found:gsub("&(%a+);", function(one) return NAMED[one] or "&" .. one .. ";" end)
	return (found:gsub("&#(%d+);", function(one)
		local code = tonumber(one) or 0
		return code < 128 and string.char(code) or "&#" .. one .. ";"
	end))
end
--: is_function(attribute, { String, String, String }, { Optional(String) })

-- What data of one of ABOUT adds to what is known.
local function add_about(about, mime, data)
	--: is(about, About)
	--: is(mime, String)
	--: is(data, String)
	local text = plain(data)
	if mime == PROMISED then
		local address = text:match("^%s*(.-)%s*$") or ""
		if is_address(address) then about.picture = address end
	elseif mime == PROMISED_NAME then
		if text ~= "" then about.name = text end
	elseif mime == MOZ_URL then
		local address, title = text:match("^([^\r\n]*)[\r\n]*([^\r\n]*)")
		if address and is_address(address) and address ~= about.picture then about.link = about.link or address end
		if title and title ~= "" and title ~= address then about.title = about.title or title end
	else
		local source, target, title = attribute(text, "img", "src"), attribute(text, "a", "href"), attribute(text, "img", "alt")
		if source and is_address(source) then about.picture = about.picture or source end
		if target and is_address(target) then about.link = target end
		if title and title ~= "" then about.title = title end
	end
end
--: is_function(add_about, { About, String, String }, {})

function M.about(types)
	--: is(types, Map(String, Boolean))
	local out = {} --: is(out, List(String))
	for _, one in ipairs(ABOUT) do if types[one] then out[#out + 1] = one end end
	return out
end
--: is_function(M.about, { Map(String, Boolean) }, { List(String) })

-- Reads what is known about it, but a file has its own name. read(told)
local function read_about(given, tools, told)
	--: is(given, selections.Given)
	--: is(tools, Tools)
	--: is(told, Function({ About }, {}))
	local about, all = {}, M.about(given.types) --: is(about, About)
	local function go_on(i)
		--: is(i, Number)
		local mime, is_answered = all[i], false
		if not mime then return told(about) end
		local function answer(data)
			--: is(data, Optional(String))
			if is_answered then return end
			is_answered = true
			if data then add_about(about, mime, data) end
			go_on(i + 1)
		end
		given.read(mime, answer)
		tools.later(function() answer(nil) end)
	end
	--: is_function(go_on, { Number }, {})
	go_on(1)
end
--: is_function(read_about, { selections.Given, Tools, Function({ About }, {}) }, {})

function M.take(given, tools, done)
	--: is(given, selections.Given)
	--: is(tools, Tools)
	--: is(done, Done)
	local tried, address, why = candidates(given.types), nil, nil
	--: is(address, Optional(String))
	--: is(why, Optional(String))
	local about = {} --: is(about, About)
	local function finish(came)
		--: is(came, List(Came))
		given.done()
		done(came, why)
	end
	-- Whether a text is only the address that is known already.
	local function is_link(text)
		--: is(text, String)
		local one = text:match("^%s*(%S+)%s*$")
		return one ~= nil and is_address(one) and (one == address or one == about.link or one == about.picture)
	end
	--: is_function(is_link, { String }, { Boolean })
	local function go_on(at)
		--: is(at, Number)
		local mime = tried[at]
		if not mime then
			local link = about.picture or address or about.link
			return finish(link and { { link = link, title = about.title } } or {})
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
					if tools.is_there(path) then came[#came + 1] = { path = path } else why = path .. " doesn't exist or can't be read" end
				end
			elseif mime:find("^image/") or mime:find("^audio/") or mime:find(ANY) then
				-- Firefox encodes a picture that is dragged anew, in each type that it offers.
				came[1] = { is_converted = given.types[PROMISED] == true and not mime:find(ANY), bytes = data, name = about.name or mime:match(';name="([^"]+)"'), type = not mime:find(ANY) and mime or nil, from = about.picture, title = about.title }
			elseif mime == HTML then
				-- Without any words it's only a picture, whose address is known.
				local text = plain(data)
				if text:gsub("<[^>]*>", ""):find("%S") then came[1] = { text = text, type = HTML } end
			elseif not is_link(data) then
				local link = link_files.address_of(data)
				came[1] = link and { link = link, title = about.title } or { text = data }
			end
			if #came > 0 then finish(came) else go_on(at + 1) end
		end
		--: is_function(came_in, { Optional(String) }, {})
		if is_text then selections.read_text(given, came_in) else given.read(mime, came_in) end
	end
	read_about(given, tools, function(found)
		about = found
		go_on(1)
	end)
end

return M
