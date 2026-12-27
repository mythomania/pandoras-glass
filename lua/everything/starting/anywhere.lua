-- What the person can do so that a key opens search or the shelf while another program has the focus.
--
--   anywhere({ sys, source, is_hyprland }) -> keys: linux.system's, or nil; hint, shelf_hint: what is said about it
return function(o)
	local sys, source = o.sys, o.source
	-- Starting the program again calls up the search window, which every desktop can bind a key to. Nothing is written into a desktop's settings from here.
	local command = sys.files.realpath(source .. "/bin/everything") or source .. "/bin/everything"
	local shelf_hint = "To open the shelf from anywhere, set a key for this command in your desktop's keyboard settings: " .. command .. " show=shelf"
	local hint = "To open search from anywhere, set a key for this command in your desktop's keyboard settings: " .. command
	-- Hyprland reads hyprland.lua from 0.55, and hyprland.conf no more from 0.57 (hypr.land/news/update55, update57).
	if o.is_hyprland then
		hint = "To open search from anywhere, add a line such as this to your Hyprland configuration.\nIn hyprland.lua (Hyprland 0.55 and later): hl.bind(\"SUPER + space\", hl.dsp.exec_cmd(\"" .. command .. "\"))\nIn hyprland.conf (before 0.57): bind = SUPER, space, exec, " .. command
		shelf_hint = "To open the shelf from anywhere, add this line to your Hyprland configuration.\nIn hyprland.lua (Hyprland 0.55 and later): hl.bind(\"CTRL + ALT + S\", hl.dsp.exec_cmd(\"" .. command .. " show=shelf\"))\nIn hyprland.conf (before 0.57): bind = CTRL ALT, S, exec, " .. command .. " show=shelf"
	end
	return { keys = sys.keys, hint = hint, shelf_hint = shelf_hint }
end
