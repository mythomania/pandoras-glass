-- Serves the program as a web page: the browser runs the same views and only requests the data they need. It's off until the user turns it on.
--
--   web_page.serve({ web, port, places, bases, devices, keep, begin, search, tiles, colors, boards, helping, script, look }) -> web.server's Handing, or nil and why
--     web: linux.system's. port, places, devices, keep: as for web.server. bases: the public addresses, the one for links first
--     begin(gives, device, is_private) -> the Beginning of a device, or nil and why there is none. gives, is_private: what web.devices stores for the device. The device can reach everything from there
--     Beginning: { folder, name, notebooks, shows, can_change, files, removed }. notebooks(): those in it, as everything.shared_notebooks' Shared. can_change: nil: the device can only read. files, removed: as everything.shared_folder has them. name: the folder's display name. shows: the address below the folder of what is shown first; nil: the folder itself
--     search(root, notebooks): an everything.search for what is in everything.looking's Root. tiles: picture.tiles'. colors: everything.text_colors'. boards(side): everything.board_views'. helping: everything.text_helping's. script: page/everything/start.js with all its imports (lua/annotated_lua/page.lua). look() -> the fields of the user's settings
--     background(path) -> a folder.Folder with only the picture there, which only reads. It's asked for the settings' background pictures; the device isn't told their paths, but names that are made up here
local backgrounds = require("everything.backgrounds")
local carried = require("web.carried")
local devices_of = require("web.devices")
local files_of = require("web.files")
local folder_carried = require("folders.folder_carried")
local folders = require("folders.folder")
local json = require("web.json")
local looking = require("everything.looking")
local nine_patch = require("picture.nine_patch")
local pages = require("ui.page")
local reaching = require("web.reaching")
local search_carried = require("everything.search_carried")
local font_views = require("everything.font_views")
local font_views_carried = require("everything.font_views_carried")
local spectrograms = require("sound.spectrograms")
local spectrograms_carried = require("sound.spectrograms_carried")
local waveforms = require("sound.waveforms")
local waveforms_carried = require("sound.waveforms_carried")
local model_views = require("everything.model_views")
local model_views_carried = require("everything.model_views_carried")
local picture_edits = require("everything.picture_edits")
local picture_edits_carried = require("everything.picture_edits_carried")
local remote_files = require("everything.remote_files")
local remote_files_carried = require("everything.remote_files_carried")
local searches = require("everything.search")
local servers = require("web.server")
local shared_notebooks = require("everything.shared_notebooks")
local rendered_texts = require("everything.rendered_texts")
local rendered_texts_carried = require("everything.rendered_texts_carried")
local board_views = require("everything.board_views")
local board_views_carried = require("everything.board_views_carried")
local text_colors = require("everything.text_colors")
local text_colors_carried = require("everything.text_colors_carried")
local text_helping = require("everything.text_helping")
local text_helping_carried = require("everything.text_helping_carried")
local tiles_carried = require("picture.tiles_carried")
local tiles_of = require("picture.tiles")

local M = {}

--: local Json = json.Json
--: Notebooks = Function({}, { List(shared_notebooks.Shared) })
--: Beginning = { folder = folders.Folder, documents = rendered_texts.RenderedTexts, name = String, notebooks = Notebooks, shows = Optional(String), can_change = Optional(Boolean), files = Optional(remote_files.RemoteFiles), removed = Optional(folders.Folder), edits = Optional(picture_edits.PictureEdits), models = Optional(model_views.ModelViews), fonts = Optional(font_views.FontViews), waveforms = Optional(waveforms.Waveforms), spectrograms = Optional(spectrograms.Spectrograms) }
--: Options = { web = servers.Server, port = Number, places = List(String), bases = List(String), devices = List(devices_of.Device), keep = Function({ List(devices_of.Device) }, {}), begin = Function({ String, String, Boolean }, { Optional(Beginning), Optional(String) }), search = Function({ looking.Root, Notebooks }, { searches.Search }), tiles = tiles_of.Tiles, colors = text_colors.TextColors, boards = Function({ carried.Side }, { board_views.BoardViews }), helping = text_helping.TextHelping, script = String, look = Function({}, { Map(String, Json) }), background = Function({ String }, { folders.Folder }) }

local AT, REMOVED = "shared", "removed"

-- The same settings, in which the paths of background pictures are what name_of gives for them.
local function without_paths(value, name_of)
	--: is(value, Json); is(name_of, Function({ String }, { String }))
	if type(value) ~= "table" or value.is ~= "object" then return value end
	local own = {} --: is(own, Map(String, Json))
	for name, one in pairs(value.fields) do
		local path = name == "background_picture" and type(one) == "table" and one.is == "object" and one.fields.path or nil
		if type(path) == "string" and type(one) == "table" and one.is == "object" then
			local fields = {} --: is(fields, Map(String, Json))
			for key, each in pairs(one.fields) do fields[key] = each end
			fields.path = name_of(path)
			own[name] = { is = "object", fields = fields }
		else own[name] = without_paths(one, name_of) end
	end
	return { is = "object", fields = own }
end
--: is_function(without_paths, { Json, Function({ String }, { String }) }, { Json })

-- Only what a page can use. Not the settings for single things, because these contain paths, also of things that the device can't access.
local function look_for_page(all, name_of)
	--: is(all, Map(String, Json)); is(name_of, Function({ String }, { String }))
	local out = {} --: is(out, Map(String, Json))
	out.color_notation = all.color_notation
	local function only(from, is_kept)
		--: is(from, String); is(is_kept, Function({ String }, { Boolean }))
		local value, own = all[from], {} --: is(own, Map(String, Json))
		for name, one in pairs(type(value) == "table" and value.is == "object" and value.fields or {}) do if is_kept(name) then own[name] = without_paths(one, name_of) end end
		out[from] = { is = "object", fields = own }
	end
	only("appearance", function(name) return name ~= "by_path" end)
	only("default_view", function() return true end)
	only("sound", function() return true end)
	return json.write_any({ is = "object", fields = out })
end
--: is_function(look_for_page, { Map(String, Json), Function({ String }, { String }) }, { String })

function M.serve(o)
	--: is(o, Options)
	local files = files_of.new({ ["base.css"] = pages.BASE, ["everything.js"] = o.script })
	local names, count = {}, 0 --: is(names, Map(String, String))
	local function name_of(path)
		--: is(path, String)
		local name = names[path]
		if not name then
			count = count + 1
			name = ("%d%s"):format(count, nine_patch.is_named(path) and ".9.png" or "")
			names[path] = name
		end
		return name
	end
	--: is_function(name_of, { String }, { String })
	local handing, why = nil, nil
	--: is(handing, Optional(servers.Handing)); is(why, Optional(String))
	local function begin(device)
		--: is(device, String)
		local gives = handing and handing.devices:gives(device)
		if not gives then return nil, "Nothing is shared with this device." end
		return o.begin(gives, device, handing and handing.devices:is_private(device) or false)
	end
	--: is_function(begin, { String }, { Optional(Beginning), Optional(String) })
	local function page(device)
		--: is(device, String)
		local one, trouble = begin(device)
		local look, at = look_for_page(o.look(), name_of), AT
		if one and one.shows then at = AT .. one.shows end
		local scripts = {} --: is(scripts, List(String))
		if one then scripts[1] = files:address("everything.js") end
		return pages.html({ title = "Everything", look = {}, top = {}, main = { kind = "text", key = "loading", text = one and "Loading…" or trouble or "", live = "status" } }, { language = "en", rtl = false, rows = 0,
			styles = { files:address("base.css") }, scripts = scripts, first = '{"look":' .. json.text(look) .. ',"begins":' .. json.any_text(at) .. ',"name":' .. json.any_text(one and one.name or "") .. ',"can_change":' .. (one and one.can_change and "true" or "false") .. ',"can_arrange":' .. (one and one.files and "true" or "false") .. ',"has_models":' .. (one and one.models and "true" or "false") .. "}" })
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
		local search = o.search({ at = AT, name = one.name, folder = one.folder }, one.notebooks)
		local begins = { search = function(side) return search_carried.Search(side).write(search, "search") end, [AT] = function(side) return folder_carried.Folder(side).write(one.folder, AT) end, tiles = function(side) return tiles_carried.Tiles(side).write(o.tiles, "tiles") end, colors = function(side) return text_colors_carried.TextColors(side).write(o.colors, "colors") end, boards = function(side) return board_views_carried.BoardViews(side).write(o.boards(side), "boards") end, documents = function(side) return rendered_texts_carried.RenderedTexts(side).write(one.documents, "documents") end, helping = function(side) return text_helping_carried.TextHelping(side).write(o.helping, "helping") end } --: is(begins, reaching.Beginnings)
		local own_files, removed, edits = one.files, one.removed, one.edits
		if edits then begins.edits = function(side) return picture_edits_carried.PictureEdits(side).write(edits, "edits") end end
		look_for_page(o.look(), function(path)
			local name = backgrounds.PREFIX .. name_of(path)
			begins[name] = function(side) return folder_carried.Folder(side).write(o.background(path), name) end
			return name
		end)
		local models = one.models
		if models then begins.models = function(side) return model_views_carried.ModelViews(side).write(models, "models") end end
		local fonts = one.fonts
		if fonts then begins.fonts = function(side) return font_views_carried.FontViews(side).write(fonts, "fonts") end end
		local measured = one.waveforms
		if measured then begins.waveforms = function(side) return waveforms_carried.Waveforms(side).write(measured, "waveforms") end end
		local pictured = one.spectrograms
		if pictured then begins.spectrograms = function(side) return spectrograms_carried.Spectrograms(side).write(pictured, "spectrograms") end end
		if own_files and removed then
			begins.files = function(side) return remote_files_carried.RemoteFiles(side).write(own_files, "files") end
			begins[REMOVED] = function(side) return folder_carried.Folder(side).write(removed, REMOVED) end
		end
		return begins
	end, only_reads = function(device)
		local one = begin(device)
		return not one or not one.can_change
	end, things = function() return {} end, stamp = "" })
	return handing, why
end
--: is_function(M.serve, { Options }, { Optional(servers.Handing), Optional(String) })

return M
