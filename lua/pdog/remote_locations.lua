-- What a window says and offers about a thing on another machine (folders.remote_folders), by the thing's address.
--
--   remote_places({ remote, saved, save, forget, again }) -> Places
--     remote: the folders.remote_folders Remote. saved() -> the saved places, as pdog.remote_source takes them. save(name, address) and forget(name) -> nil, or why it isn't kept
--     again(server): the windows that show something of this server are to look again
--   Places:
--     shown(at) -> where the thing is, as people write it; nil: it isn't on another machine
--     says(at) -> what somebody has to know about its connection now, or nil
--     actions(at, name, is_folder, say) -> what can be done about its place: id and run. name: of the thing. Only a folder can be saved. say(text): tells the person
--     name(at) -> what the thing is called, for a window that comes back before the server is asked; nil: it isn't on another machine
--     server_of(at) -> which login it is reached by (remote_address.server_of), or nil
--     address_of(at) -> the address of the thing itself, as remote_address writes it, or nil
--     folder(address) -> the folders.folder Folder at this address, which isn't looked for until something is asked of it; nil: not an address
local addresses = require("folders.remote_address")
local folders = require("folders.folder")
local remotes = require("folders.remote_folders")
--: local disk = require("pdog.disk")

--: Saved = { name = String, address = String }
--: Options = { remote = remotes.RemoteFolders, saved = Function({}, { List(Saved) }), save = Function({ String, String }, { Optional(String) }), forget = Function({ String }, { Optional(String) }), again = Function({ String }, {}) }
--: is_data_type(Options)
--: Action = { id = String, run = Function({}, {}) }
--: Places = { shown = Function({ String }, { Optional(String) }), says = Function({ String }, { Optional(String) }), actions = Function({ String, String, Boolean, Function({ String }, {}) }, { List(Action) }), address_of = Function({ String }, { Optional(String) }), server_of = Function({ String }, { Optional(String) }), name = Function({ String }, { Optional(String) }), folder = Function({ String }, { Optional(folders.Folder) }) }

return function(disk_addresses, o)
	--: is(disk_addresses, disk.DiskAddresses); is(o, Options)
	-- The address of the thing itself, and of the folder that was opened.
	local function read(at)
		--: is(at, String)
		--: returns(Optional(addresses.RemoteAddress), Optional(addresses.RemoteAddress))
		local place = disk_addresses.remote_location_from_address(at)
		local opened = place and addresses.parse_address(place.address, true)
		if not place or not opened then return nil, nil end
		return addresses.append_names(opened, place.names), opened
	end
	local places = { shown = function(at)
		local own = read(at)
		return own and addresses.display_text_from_address(own)
	end, name = function(at)
		local own = read(at)
		return own and addresses.folder_name_from_address(own)
	end, server_of = function(at)
		local own = read(at)
		return own and addresses.server_key_from_address(own)
	end, address_of = function(at)
		local own = read(at)
		return own and addresses.text_from_address(own)
	end, says = function(at)
		local own = read(at)
		if not own then return nil end
		local state = o.remote.get_server_state(addresses.server_key_from_address(own))
		if state.discriminator == "connecting" then return "Connecting to “" .. own.host .. "”…" end
		if state.discriminator == "away" then return state.error_message .. " To try again: “Reconnect”." end
		return nil
	end, folder = function(address) return o.remote.folder_from_address(address) end, actions = function(at, name, is_folder, say)
		local own, opened = read(at)
		local out = {} --: is(out, List(Action))
		if not own or not opened then return out end
		local server = addresses.server_key_from_address(own)
		local state = o.remote.get_server_state(server)
		if state.discriminator == "away" then out[#out + 1] = { id = "reconnect_server", run = function()
			o.remote.allow_login_to_server(server)
			o.again(server)
		end } end
		if state.discriminator == "there" or state.discriminator == "connecting" then out[#out + 1] = { id = "disconnect_server", run = function() o.remote.disconnect_and_block_login(server) end } end
		local written, kept = addresses.text_from_address(own), nil --: is(kept, Optional(String))
		for _, one in ipairs(o.saved()) do
			local there = addresses.parse_address(one.address, true)
			if there and addresses.text_from_address(there) == written then kept = one.name end
		end
		if not is_folder then return out end
		if kept then
			local known = kept
			out[#out + 1] = { id = "forget_server", run = function()
				local why = o.forget(known)
				say(why or "Removed “" .. known .. "” from saved servers.")
			end }
		else
			out[#out + 1] = { id = "save_server", run = function()
				-- The name that the window has, with the server for the folder that the login leads to, and a number if another place is called so.
				local wanted, taken = own.path == "" and own.host or name .. " on " .. own.host, {} --: is(taken, Set(String))
				for _, one in ipairs(o.saved()) do taken[one.name] = true end
				local free, count = wanted, 1
				while taken[free] do
					count = count + 1
					free = wanted .. " " .. count
				end
				local why = o.save(free, written)
				say(why or "Added “" .. free .. "” to saved servers.")
			end }
		end
		return out
	end } --: is(places, Places)
	return places
end
