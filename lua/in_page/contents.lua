-- The contents of files where the browser loads them itself: in links, <video> and downloads. The computer sends them as it reads them, and each part that is asked for (web.server's "content").
--
--   contents.address(part, kind) -> of the content of a file. part: the files.file.File of a thing. kind: its media type, for what an element shows; the server takes only those of sound, films, pictures and PDF
--   contents.address_of(browser, side, file, kind) -> the same for a File from the computer. side: it came from there
--   contents.download(browser, types, things): the browser saves those that are files. How far that is, and stopping it, is in the browser's own list of downloads
--   contents.dragged(browser, types, things) -> the "DownloadURL" of what is dragged, which Chromium has, and downloads once it's dropped; nil unless it's one file. Other browsers have nothing like it
local browsers = require("web.browser")
local carried = require("web.carried")
local described = require("web.described")
local file_carried = require("files.file_carried")
local files = require("files.file")
local json = require("web.json")
local percent = require("web.percent")
local thing = require("everything.thing")

local texts = require("unicode.texts")

local M = {}

--: local Thing = thing.Thing

local KIND, TYPE = "files.file.File", "application/octet-stream"

local function address(browser, at, kind)
	--: is(browser, browsers.Window); is(at, String); is(kind, String)
	return "content/" .. browser.encodeURIComponent(at) .. "?type=" .. browser.encodeURIComponent(kind)
end
--: is_function(address, { browsers.Window, String, String }, { String })

-- By the ending of the name, as the bytes of a file aren't looked at in a page. Not ".ts", which is mostly TypeScript.
local MEDIA_TYPES = { mov = "video/quicktime", m4a = "audio/mp4", mp4 = "video/mp4", webm = "video/webm", mkv = "video/x-matroska", opus = "audio/ogg", ogg = "video/ogg", avi = "video/x-msvideo", wmv = "video/x-ms-wmv", flv = "video/x-flv",
	m4v = "video/mp4", oga = "audio/ogg", ogv = "video/ogg", aac = "audio/aac", mpg = "video/mpeg", mpeg = "video/mpeg", m2ts = "video/mp2t", flac = "audio/flac", wav = "audio/wav", mp3 = "audio/mpeg" } --: is(MEDIA_TYPES, Map(String, String))

-- The media type of a video or audio file with this name, for a <video> or <audio>; nil: it isn't one.
function M.media_type(name)
	--: is(name, String)
	return MEDIA_TYPES[texts.fold(name:match("%.([^.]*)$") or "")]
end
--: is_function(M.media_type, { String }, { Optional(String) })

function M.address(browser, part, kind)
	--: is(browser, browsers.Window); is(part, Thing); is(kind, String)
	return address(browser, part.at, kind)
end
--: is_function(M.address, { browsers.Window, Thing, String }, { String })

function M.address_of(browser, side, file, kind)
	--: is(browser, browsers.Window); is(side, carried.Side); is(file, files.File); is(kind, String)
	-- What goes to the computer for one that came from it is where it is.
	local said = json.read(file_carried.File(side).write(file, ""))
	local at = type(said) == "table" and said.is == "object" and said.fields.at or nil
	if type(at) ~= "string" then error("this file isn't from the computer", 0) end
	return address(browser, at, kind)
end
--: is_function(M.address_of, { browsers.Window, carried.Side, files.File, String }, { String })

local function link(browser, types, one)
	--: is(browser, browsers.Window); is(types, described.Types); is(one, Thing)
	local part = thing.part(types, one, KIND)
	local node = browser.HTMLAnchorElement.of(browser.document.createElement("a"))
	if not part or not node then return nil end
	node.href = "content/" .. browser.encodeURIComponent(part.at) .. "?save=" .. browser.encodeURIComponent(one.name)
	node.download = one.name
	return node
end
--: is_function(link, { browsers.Window, described.Types, Thing }, { Optional(browsers.HTMLAnchorElement) })

function M.download(browser, types, things)
	--: is(browser, browsers.Window); is(types, described.Types); is(things, List(Thing))
	for _, one in ipairs(things) do
		local node = link(browser, types, one)
		if node then node.click() end
	end
end
--: is_function(M.download, { browsers.Window, described.Types, List(Thing) }, {})

function M.dragged(browser, types, things)
	--: is(browser, browsers.Window); is(types, described.Types); is(things, List(Thing))
	local one = things[1]
	local node = one and #things == 1 and link(browser, types, one) or nil
	if not one or not node then return nil end
	-- The first two colons separate its parts.
	return TYPE .. ":" .. one.name:gsub(":", "_") .. ":" .. node.href
end
--: is_function(M.dragged, { browsers.Window, described.Types, List(Thing) }, { Optional(String) })

return M
