-- Copies, moves and links things through the clipboard or drag and drop: as things between windows of this program, and as files for other programs.
--
--   handed.offer(things, verb, path_of, shown, read, files_of) -> window.selections' Offered. verb: what happens when they're pasted or dropped: "copy", "take" (they're moved), or "carry" (moved by dragging)
--     shown(path): the path as displayed to users and other programs. Programs that only accept text get the paths
--     files_of(things, told): for those that have no path, such as what is in an archive: told(the paths of files with what they are), or told(nil). It's only called when a program asks for files,
--       as it has to make them; nil: such things are only given to this program
--   handed.instead(offered, given, address) -> Offered: gives other programs a different content than the thing's own. address(name, content) -> the address of a file with it, or nil
--   handed.OWN: the type used within this program. handed.read(text) -> verb and the addresses, or nil. The addresses include the version hashes
local json = require("web.json")
local percent = require("web.percent")
local selections = require("window.selections")
local texts = require("unicode.texts")
local thing = require("everything.thing")
local values = require("web.values")
local way = require("everything.way")

local M = {}

--: local Json = json.Json

M.OWN = "application/x-everything-things"

-- For programs that accept a picture but not a file, such as text editors that support pictures.
local PICTURES = { png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", gif = "image/gif", webp = "image/webp", avif = "image/avif", bmp = "image/bmp", svg = "image/svg+xml" }
--: is(PICTURES, Map(String, String))

function M.offer(all, verb, path_of, shown, read, files_of)
	--: is(files_of, Optional(Function({ List(thing.Thing), Function({ Optional(List(String)) }, {}) }, {})))
	--: is(all, List(thing.Thing))
	--: is(verb, String)
	--: is(path_of, Function({ String }, { Optional(String) }))
	--: is(shown, Function({ String }, { String }))
	--: is(read, Function({ String }, { Optional(String), Optional(String) }))
	local at, addresses, paths, loose = {}, {}, {}, {}
	--: is(at, List(Json)); is(addresses, List(String)); is(paths, List(String)); is(loose, List(thing.Thing))
	for i, one in ipairs(all) do
		at[i] = one.seen
		local path = path_of(one.at)
		if path then addresses[#addresses + 1], paths[#paths + 1] = percent.file(path), shown(path) elseif files_of then loose[#loose + 1] = one end
	end
	-- The addresses of all of them as files, of which some may have to be made first.
	local function as_files(give)
		--: is(give, Function({ Optional(List(String)) }, {}))
		if #loose == 0 or not files_of then return give(addresses) end
		files_of(loose, function(made)
			if not made then return give(nil) end
			local out = {} --: is(out, List(String))
			for i, one in ipairs(addresses) do out[i] = one end
			for _, path in ipairs(made) do out[#out + 1] = percent.file(path) end
			give(out)
		end)
	end
	--: is_function(as_files, { Function({ Optional(List(String)) }, {}) }, {})
	local own = json.write_any({ is = "object", fields = { verb = verb, at = { is = "list", items = at } } })
	local first = all[1]
	local picture, picture_path = first and #all == 1 and PICTURES[texts.fold(first.name:match("%.([^.]+)$") or "")] or nil, first and path_of(first.at)
	local types = { M.OWN } --: is(types, List(String))
	if #addresses > 0 or #loose > 0 then types = { M.OWN, "text/uri-list", "x-special/gnome-copied-files" } end
	if picture and picture_path then types[#types + 1] = picture end
	local text = #paths > 0 and selections.text(table.concat(paths, "\n")) or nil
	for _, mime in ipairs(text and text.types or {}) do types[#types + 1] = mime end
	local keeps, plain = { M.OWN }, text and text.types[1] --: is(keeps, List(String))
	if plain then keeps[#keeps + 1] = plain end
	return { can_move = verb == "carry" and #addresses > 0, types = types, keeps = keeps, write = function(mime, give)
		if mime == M.OWN then give(own)
		elseif mime == "text/uri-list" then as_files(function(files) give(files and table.concat(files, "\r\n") .. "\r\n") end)
		elseif mime == "x-special/gnome-copied-files" then as_files(function(files) give(files and (verb == "take" and "cut" or "copy") .. "\n" .. table.concat(files, "\n")) end)
		elseif mime == picture and picture_path then give((read(picture_path)))
		elseif text then text.write(mime, give)
		else give(nil) end
	end }
end
--: is_function(M.offer, { List(thing.Thing), String, Function({ String }, { Optional(String) }), Function({ String }, { String }), Function({ String }, { Optional(String), Optional(String) }), Optional(Function({ List(thing.Thing), Function({ Optional(List(String)) }, {}) }, {})) }, { selections.Offered })

function M.instead(offered, given, address)
	--: is(offered, selections.Offered)
	--: is(given, way.Given)
	--: is(address, Function({ String, String }, { Optional(String) }))
	return { types = { M.OWN, "text/uri-list", given.type }, keeps = { M.OWN, given.type }, write = function(mime, give)
		if mime == M.OWN then return offered.write(mime, give) end
		given.write(function(content)
			if not content or mime == given.type then return give(content) end
			local at = address(given.name, content)
			give(at and at .. "\r\n" or nil)
		end)
	end }
end
--: is_function(M.instead, { selections.Offered, way.Given, Function({ String, String }, { Optional(String) }) }, { selections.Offered })

function M.read(text)
	--: is(text, String)
	local at = {} --: is(at, List(String))
	local verb = attempt(function()
		local f = values.fields(json.read_any(text))
		for _, one in ipairs(values.items(f.at)) do at[#at + 1] = values.text(one) end
		return values.text(f.verb)
	end)
	if not verb then return nil, at end
	return verb, at
end
--: is_function(M.read, { String }, { Optional(String), List(String) })

return M
