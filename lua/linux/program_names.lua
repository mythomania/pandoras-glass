-- What people call a program, from its id on Wayland or its class on X11: the name in its .desktop file (Desktop Entry Specification 1.5), which has the same name as the id.
--
--   program_names({ getenv, read_file }) -> name_of(id) -> its name, or the id if there is no such file
--: Options = { getenv = Function({ String }, { Optional(String) }), read_file = Function({ String }, { Optional(String), Optional(String) }) }

return function(o)
	--: is(o, Options)
	local known = {} --: is(known, Map(String, String))
	local function look_up(id)
		--: is(id, String)
		-- It comes from another program.
		if id:find("/", 1, true) or id:find("^%.") then return id end
		local home = o.getenv("HOME")
		local folders = (o.getenv("XDG_DATA_HOME") or home and home .. "/.local/share" or "") .. ":" .. (o.getenv("XDG_DATA_DIRS") or "/usr/local/share:/usr/share")
		for folder in folders:gmatch("[^:]+") do
			for _, name in ipairs({ id, id:lower() }) do
				local text = o.read_file(folder .. "/applications/" .. name .. ".desktop")
				local entry = text and ("\n" .. text .. "\n["):match("\n%[Desktop Entry%][^\n]*(\n.-)\n%[")
				local found = entry and entry:match("\nName[ \t]*=[ \t]*([^\r\n]+)")
				if found then return found end
			end
		end
		return id
	end
	--: is_function(look_up, { String }, { String })
	return function(id)
		--: is(id, String)
		local name = known[id] or look_up(id)
		known[id] = name
		return name
	end
end
