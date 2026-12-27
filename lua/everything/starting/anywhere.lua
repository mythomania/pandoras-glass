-- What the person can do so that a key opens search, or does an action that needs no window, while another program has the focus.
--
--   anywhere({ sys, source, is_hyprland }) -> keys: linux.system's, or nil; hint(what, action, preferred) -> what is said where the desktop gives programs no keys
--     what: what the key does, for people. action: the id of the action, nil for search. preferred: the key that is proposed (keys.keys' Preferred), or nil
return function(o)
	local sys, source = o.sys, o.source
	-- Starting the program again calls up the search window, and with `do` an action. Every desktop can bind a key to a command. Nothing is written into a desktop's settings from here.
	local command = sys.files.realpath(source .. "/bin/everything") or source .. "/bin/everything"
	return { keys = sys.keys, hint = function(what, action, preferred)
		local line = command .. (action and " do " .. action or "")
		local first = "For “" .. what .. "” from anywhere, "
		-- Hyprland reads hyprland.lua from 0.55, and hyprland.conf no more from 0.57 (hypr.land/news/update55, update57).
		if not o.is_hyprland or not preferred then return first .. "set a key for this command in your desktop's keyboard settings: " .. line end
		local held = {}
		for _, name in ipairs({ "super", "ctrl", "alt", "shift" }) do if preferred[name] then held[#held + 1] = name:upper() end end
		local key = #preferred.key == 1 and preferred.key:upper() or preferred.key == "print" and "Print" or preferred.key
		local all = { unpack(held) }
		all[#all + 1] = key
		return first .. "add a line such as this to your Hyprland configuration.\nIn hyprland.lua (Hyprland 0.55 and later): hl.bind(\"" .. table.concat(all, " + ") .. "\", hl.dsp.exec_cmd(\"" .. line .. "\"))\nIn hyprland.conf (before 0.57): bind = " .. table.concat(held, " ") .. ", " .. key .. ", exec, " .. line
	end }
end
