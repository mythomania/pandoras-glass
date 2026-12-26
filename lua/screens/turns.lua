-- How a picture is turned, as wl_output has it (wayland.xml, wl_output.transform): counted counterclockwise, and from 4 mirrored first. GNOME's Mutter counts the same.
--
--   turns.number(shown) -> it; turns.read(number) -> turned, is_mirrored, as screens.screens has them
local screens = require("screens.screens")

local M = {}

local TURNS = { "not", "three quarters", "a half", "a quarter" }
--: is(TURNS, List(screens.Turn))

function M.number(shown)
	--: is(shown, screens.Shown)
	local own = 0
	for i, turn in ipairs(TURNS) do if turn == shown.turned then own = i - 1 end end
	return own + (shown.is_mirrored and 4 or 0)
end
--: is_function(M.number, { screens.Shown }, { Number })

function M.read(number)
	--: is(number, Number)
	return TURNS[number % 4 + 1] or "not", number >= 4
end
--: is_function(M.read, { Number }, { screens.Turn, Boolean })

return M
