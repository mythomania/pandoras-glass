-- Things on their way from one place to another, through the clipboard or by dragging: between windows of this program as themselves, and for other programs as files.
--
--   handed.offer(things, verb, path_of, read) -> window.selections' Offered. verb: what happens to them where they are put: "copy", "take" (they go there), or "carry": the same, by the hand
--   handed.OWN: the type of it. handed.read(text) -> verb and the addresses, or nil
local handing = require("loose.handing")
local json = require("web.json")
local selections = require("window.selections")
local thing = require("everything.thing")
local values = require("web.values")

local M = {}

--: local Json = json.Json

M.OWN = "application/x-everything-things"

-- For programs that take a picture and not a file, such as an editor of text with pictures.
local PICTURES = { png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", gif = "image/gif", webp = "image/webp", avif = "image/avif", bmp = "image/bmp", svg = "image/svg+xml" }
--: is(PICTURES, Map(String, String))

function M.offer(all, verb, path_of, read)
	--: is(all, List(thing.Thing))
	--: is(verb, String)
	--: is(path_of, Function({ String }, { Optional(String) }))
	--: is(read, Function({ String }, { Optional(String), Optional(String) }))
	local at, addresses = {}, {}
	--: is(at, List(Json)); is(addresses, List(String))
	for i, one in ipairs(all) do
		at[i] = one.at
		local path = path_of(one.at)
		if path then addresses[#addresses + 1] = handing.address_of(path) end
	end
	local own = json.write_any({ is = "object", fields = { verb = verb, at = { is = "list", items = at } } })
	local first = all[1]
	local picture, picture_path = first and #all == 1 and PICTURES[(first.name:match("%.([^.]+)$") or ""):lower()] or nil, first and path_of(first.at)
	local types = { M.OWN } --: is(types, List(String))
	if #addresses > 0 then types = { M.OWN, "text/uri-list", "x-special/gnome-copied-files" } end
	if picture and picture_path then types[#types + 1] = picture end
	return { types = types, write = function(mime, give)
		if mime == M.OWN then give(own)
		elseif mime == "text/uri-list" then give(table.concat(addresses, "\r\n") .. "\r\n")
		elseif mime == "x-special/gnome-copied-files" then give((verb == "take" and "cut" or "copy") .. "\n" .. table.concat(addresses, "\n"))
		elseif mime == picture and picture_path then give((read(picture_path)))
		else give(nil) end
	end }
end
--: is_function(M.offer, { List(thing.Thing), String, Function({ String }, { Optional(String) }), Function({ String }, { Optional(String), Optional(String) }) }, { selections.Offered })

function M.read(text)
	--: is(text, String)
	local at = {} --: is(at, List(String))
	local verb = attempt(function()
		local f = values.fields(json.read_any(text))
		for i, one in ipairs(values.items(f.at)) do at[i] = values.text(one) end
		return values.text(f.verb)
	end)
	if not verb then return nil, at end
	return verb, at
end
--: is_function(M.read, { String }, { Optional(String), List(String) })

return M
