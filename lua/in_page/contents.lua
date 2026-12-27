-- The contents of files where the browser loads them itself: in links, <video> and downloads. The computer sends them as it reads them, and each part that is asked for (web.server's "content").
--
--   contents.address(part, kind) -> of the content of a file. part: the files.file.File of a thing. kind: its media type, for what an element shows; the server takes only those of sound, films, pictures and PDF
--   contents.download(browser, types, things): the browser saves those that are files. How far that is, and stopping it, is in the browser's own list of downloads
--   contents.dragged(browser, types, things) -> the "DownloadURL" of what is dragged, which Chromium has, and downloads once it's dropped; nil unless it's one file. Other browsers have nothing like it
local browsers = require("web.browser")
local described = require("web.described")
local percent = require("web.percent")
local thing = require("everything.thing")

local M = {}

--: local Thing = thing.Thing

local KIND, TYPE = "files.file.File", "application/octet-stream"

function M.address(browser, part, kind)
	--: is(browser, browsers.Window); is(part, Thing); is(kind, String)
	return "content/" .. browser.encodeURIComponent(part.at) .. "?type=" .. browser.encodeURIComponent(kind)
end
--: is_function(M.address, { browsers.Window, Thing, String }, { String })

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
