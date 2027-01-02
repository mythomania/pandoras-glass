-- Folders on other machines in the search window (pdog.palette_sources): the saved ones by their names, and an address that is typed.
--
--   remote_source({ id, label, scope, saved, open }) -> { source, listed }
--     saved() -> the saved places: name and address (folders.remote_address), in their order. open(address, name): opens the folder at this address in a window
--     source: a sources.Source. It offers a saved place whose name or address fits, and "Connect to …" for a text that is an address beyond doubt: one with "sftp://" or "ssh://", or
--       "user@host:path". "host:path" and "host" alone could be words of the search ("in:games"), so they only count in `listed`
--     listed: a finder.Listed for "Connect to server…": the field takes an address, and Enter opens it. Until something is typed, it lists the saved places
local addresses = require("folders.remote_address")
local finders = require("pdog.command_palette")
local palettes = require("ui.palette")
local remote_places = require("pdog.remote_locations")
local sources = require("pdog.palette_sources")

--: Options = { id = String, label = String, scope = List(String), saved = Function({}, { List(remote_places.Saved) }), open = Function({ String, String }, {}) }
--: is_data_type(Options)
--: Made = { source = sources.Source, listed = finders.SearchableList }

return function(o)
	--: is(o, Options)
	local function saved_item(one)
		--: is(one, remote_places.Saved)
		--: returns(palettes.PaletteItem)
		local read = addresses.parse_address(one.address, true)
		local item = { key = "server " .. one.name, label = one.name, secondary_text = "Saved server · " .. (read and addresses.display_text_from_address(read) or one.address), run = function() o.open(one.address, one.name) end } --: is(item, palettes.PaletteItem)
		return item
	end
	local function typed_item(text, is_named)
		--: is(text, String); is(is_named, Boolean)
		--: returns(Optional(palettes.PaletteItem))
		local read = addresses.parse_address(text, is_named)
		if not read then return nil end
		local written = addresses.text_from_address(read)
		local item = { key = "connect " .. written, label = "Connect to " .. addresses.display_text_from_address(read), secondary_text = "Folder on a server · SFTP", is_first = true, run = function() o.open(written, addresses.folder_name_from_address(read)) end } --: is(item, palettes.PaletteItem)
		return item
	end
	local function fitting(words)
		--: is(words, String)
		--: returns(List(palettes.PaletteItem))
		local out = {} --: is(out, List(palettes.PaletteItem))
		for _, one in ipairs(o.saved()) do if finders.matches(one.name .. " " .. one.address, words) then out[#out + 1] = saved_item(one) end end
		return out
	end
	local source = { id = o.id, label = o.label, scope = o.scope, activation_condition = "always", is_at_once = true, open = function(_)
		return { ask = function(words, add, ended)
			--: is(words, String); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
			local out = {} --: is(out, List(sources.Entry))
			if words:find("%S") then
				local typed = typed_item(words, false)
				if typed then out[#out + 1] = { item = typed, fit = 1 } end
				for _, item in ipairs(fitting(words)) do out[#out + 1] = { item = item, fit = nil } end
			end
			add(out)
			ended(nil)
			return nil
		end }, nil
	end } --: is(source, sources.Source)
	local listed = { title = "Connect to server", help = "Address, e.g. sftp://host/path or host:path", nothing = function(words)
		local _, why = addresses.parse_address(words, true)
		return words:find("%S") and (why or "") or "No saved servers"
	end, ask = function(words, add)
		local out = {} --: is(out, List(palettes.PaletteItem))
		local typed = words:find("%S") and typed_item(words, true) or nil
		if typed then out[#out + 1] = typed end
		for _, item in ipairs(fitting(words)) do out[#out + 1] = item end
		add(out)
		return nil
	end } --: is(listed, finders.SearchableList)
	local made = { source = source, listed = listed } --: is(made, Made)
	return made
end
