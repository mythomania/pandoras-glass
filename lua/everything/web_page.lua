-- The program as a web page: the browser runs the same views, and gets from here only what they ask for. It's off until somebody turns it on.
--
--   web_page.serve({ web, at, begin, name, tiles, script, look }) -> web.server's Handing, or nil and why
--     web: linux.system's. at, begin: the address of what the page begins with, and what writes it, as web.reaching has it. A device reaches what can be got from there, and can only read it. name: what it's called
--     tiles: picture.tiles'. script: page/everything/start.js with all that it imports (page/build). look() -> the person's look.json, or nil
local carried = require("web.carried")
local files_of = require("web.files")
local json = require("web.json")
local pages = require("ui.page")
local reaching = require("web.reaching")
local servers = require("web.server")
local tiles_carried = require("picture.tiles_carried")
local tiles_of = require("picture.tiles")

local M = {}

--: Options = { web = servers.Server, name = String, at = String, begin = Function({ carried.Side }, { String }), tiles = tiles_of.Tiles, script = String, look = Function({}, { Optional(String) }) }

-- The look without what it says of single things: these are paths, also of what the device can't reach.
local function look_for_page(text)
	--: is(text, String)
	local value = json.read(text)
	if type(value) ~= "table" or value.is ~= "object" then return nil end
	value.fields.things = nil
	return json.write(value)
end
--: is_function(look_for_page, { String }, { Optional(String) })

function M.serve(o)
	--: is(o, Options)
	local files = files_of.new({ ["base.css"] = pages.BASE, ["everything.js"] = o.script })
	local begins = { [o.at] = o.begin, tiles = function(side) return tiles_carried.Tiles(side).write(o.tiles, "tiles") end } --: is(begins, reaching.Beginnings)
	local function page()
		local text = o.look()
		local look = text and look_for_page(text)
		return pages.html({ title = "Everything", look = {}, top = {}, main = { kind = "text", key = "loading", text = "Loading…", live = "status" } }, { language = "en", rtl = false, rows = 0,
			styles = { files:address("base.css") }, scripts = { files:address("everything.js") }, first = '{"look":' .. (look and json.text(look) or "null") .. ',"begins":' .. json.text(o.at) .. ',"name":' .. json.any_text(o.name) .. "}" })
	end
	--: is_function(page, {}, { String })
	return o.web:hand_out({ name = "everything", port = 0, origins = function(port) return { ("http://localhost:%d"):format(port), ("http://127.0.0.1:%d"):format(port) } end,
		content = function(path)
			if path == "/" then return { type = "text/html; charset=utf-8", body = page() } end
			return files:content(path)
		end, reached = function() return begins end, only_reads = function() return true end, things = function() return {} end, stamp = "" })
end
--: is_function(M.serve, { Options }, { Optional(servers.Handing), Optional(String) })

return M
