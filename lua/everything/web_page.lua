-- The program as a web page: the browser runs the same views, and gets from here only what they ask for.
--
--   web_page.serve({ web, port, places, bases, devices, keep, begin, tiles, script, look }) -> web.server's Handing, or nil and why
--     web: linux.system's. port, places: as for web.server. bases: the addresses that it's reached by, those of links first. devices, keep: as for web.server
--     begin(gives) -> what a device begins with, by what web.devices has of it, or nil and why there's nothing. Beginning: { folder, name, shows }; name: of the folder; shows: the address in it, after its own, that
--       is seen first, or nil: the folder itself. The device reaches what can be got from there, and can only read it
--     tiles: picture.tiles'. script: page/everything/start.js with all that it imports (page/build). look() -> the person's look.json, or nil
local carried = require("web.carried")
local devices_of = require("web.devices")
local files_of = require("web.files")
local folder_carried = require("folders.folder_carried")
local folders = require("folders.folder")
local json = require("web.json")
local pages = require("ui.page")
local reaching = require("web.reaching")
local servers = require("web.server")
local tiles_carried = require("picture.tiles_carried")
local tiles_of = require("picture.tiles")

local M = {}

--: Beginning = { folder = folders.Folder, name = String, shows = Optional(String) }
--: Options = { web = servers.Server, port = Number, places = List(String), bases = List(String), devices = List(devices_of.Device), keep = Function({ List(devices_of.Device) }, {}), begin = Function({ String }, { Optional(Beginning), Optional(String) }), tiles = tiles_of.Tiles, script = String, look = Function({}, { Optional(String) }) }

local AT = "shared"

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
	local handing, why = nil, nil
	--: is(handing, Optional(servers.Handing)); is(why, Optional(String))
	local function begin(device)
		--: is(device, String)
		local gives = handing and handing.devices:gives(device)
		if not gives then return nil, "Nothing is shared with this device." end
		return o.begin(gives)
	end
	--: is_function(begin, { String }, { Optional(Beginning), Optional(String) })
	local function page(device)
		--: is(device, String)
		local one, trouble = begin(device)
		local text = o.look()
		local look, at = text and look_for_page(text), AT
		if one and one.shows then at = AT .. one.shows end
		local scripts = {} --: is(scripts, List(String))
		if one then scripts[1] = files:address("everything.js") end
		return pages.html({ title = "Everything", look = {}, top = {}, main = { kind = "text", key = "loading", text = one and "Loading…" or trouble or "", live = "status" } }, { language = "en", rtl = false, rows = 0,
			styles = { files:address("base.css") }, scripts = scripts, first = '{"look":' .. (look and json.text(look) or "null") .. ',"begins":' .. json.any_text(at) .. ',"name":' .. json.any_text(one and one.name or "") .. "}" })
	end
	--: is_function(page, { String }, { String })
	handing, why = o.web:hand_out({ name = "everything", port = o.port, places = o.places, devices = o.devices, keep = o.keep, origins = function(port)
		local all = {} --: is(all, List(String))
		for i, one in ipairs(o.bases) do all[i] = one end
		all[#all + 1] = ("http://localhost:%d"):format(port)
		all[#all + 1] = ("http://127.0.0.1:%d"):format(port)
		return all
	end, content = function(path, device)
		if path == "/" then return { type = "text/html; charset=utf-8", body = page(device) } end
		return files:content(path)
	end, reached = function(device)
		local one = begin(device)
		if not one then return nil end
		local begins = { [AT] = function(side) return folder_carried.Folder(side).write(one.folder, AT) end, tiles = function(side) return tiles_carried.Tiles(side).write(o.tiles, "tiles") end } --: is(begins, reaching.Beginnings)
		return begins
	end, only_reads = function() return true end, things = function() return {} end, stamp = "" })
	return handing, why
end
--: is_function(M.serve, { Options }, { Optional(servers.Handing), Optional(String) })

return M
