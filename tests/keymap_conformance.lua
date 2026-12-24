-- Compares input.xkb's reading of keymaps with libxkbcommon's, for a range of
-- xkeyboard-config layouts:
--
--   bin/luajit tests/conformance.lua keymap <keymap_reference> <work-dir>
--
-- <keymap_reference> is keymap_reference.c built against libxkbcommon.
-- Prints the keysym lookups compared per layout and returns whether none
-- differs. It is handed reference(layout, variant, options), which returns what
-- that program prints and the text of the keymap, or nothing when it makes
-- none; and print.
local reference, print = ...

local keyboard = require("input.keyboard")

-- Layout, variant, options.
local LAYOUTS = {
	{ "us" }, { "us", "intl" }, { "us", "dvorak" }, { "us", "colemak" }, { "us", "altgr-intl" }, { "us", "", "caps:escape" },
	{ "gb" }, { "de" }, { "de", "neo" }, { "fr" }, { "fr", "bepo" }, { "es" }, { "it" }, { "pt" }, { "br" }, { "se" },
	{ "no" }, { "ch", "fr" }, { "be" }, { "pl" }, { "cz" }, { "hu" }, { "tr" }, { "ro" }, { "ca", "multix" }, { "ru" },
	{ "ua" }, { "gr" }, { "il" }, { "ara" }, { "in" }, { "th" }, { "jp" }, { "jp", "kana" }, { "kr" }, { "cn" },
	{ "us,ru", ",", "grp:alt_shift_toggle" }, { "us,de,gr,il", ",,,", "lv3:ralt_switch,compose:rctrl" },
	{ "de", "nodeadkeys", "shift:both_capslock" }, { "us", "", "numpad:mac" }, { "us", "", "ctrl:swapcaps,altwin:swap_lalt_lwin" },
}

local failed, skipped = 0, 0
for _, l in ipairs(LAYOUTS) do
	local name = l[1] .. (l[2] and l[2] ~= "" and "(" .. l[2] .. ")" or "") .. (l[3] and " " .. l[3] or "")
	local expected, text = reference(l[1], l[2] or "", l[3] or "")
	if not expected then
		skipped = skipped + 1
		print(name .. ": libxkbcommon made no keymap")
	else
		local kb = assert(keyboard.from_text(text, function() end))
		local compared, wrong = 0, 0
		for line in expected:gmatch("[^\n]+") do
			local code, group, repeats, rest = line:match("^(%d+) (%d+) (%d)(.*)$")
			code, group = tonumber(code), tonumber(group)
			if kb:repeats(code) ~= (repeats == "1") then wrong = wrong + 1 end
			local mods, locked = 0, false
			for want in rest:gmatch(" ([^ ]*)") do
				kb:set_state(locked and 0 or mods, 0, locked and mods or 0, group)
				local keymap = kb.keymap
				local syms = keymap:lookup(code, keymap:effective(locked and 0 or mods, 0, locked and mods or 0),
					keymap:wrap_group(group))
				local got = {}
				for i, s in ipairs(syms or {}) do got[i] = string.format("%x", s) end
				compared = compared + 1
				if table.concat(got, ",") ~= want then
					wrong = wrong + 1
					if wrong <= 5 then
						print(string.format("%s: key %d layout %d modifiers %02x%s: %s, libxkbcommon has %s", name, code, group,
							mods, locked and " locked" or "", table.concat(got, ","), want))
					end
				end
				mods = mods + 1
				if mods == 256 then mods, locked = 0, true end
			end
		end
		failed = failed + wrong
		print(string.format("%-60s %7d compared %5d differ", name, compared, wrong))
	end
end
print(failed == 0 and "all the same" or failed .. " differ", skipped .. " skipped")
return failed == 0 and skipped == 0
