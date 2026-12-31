-- Folding lines by their indentation (text.folding).
local handed = require("pdog_tests.handed")
local edits = require("text.edit")
local folding = require("text.folding")
local support = ... or error("lua/pdog_tests/run.lua runs this", 0)
--: is(support, handed.Support)
local eq = support.eq
local T = {}

local CODE = "local M = {}\n\nfunction M.one(a)\n\tif a then\n\t\tb()\n\n\t\tc()\n\tend\nend\n\nfunction M.two()\n\treturn 2\nend\n"

local function start(text)
	local on = edits.new({ text = text, multiline = true, now_ms = function() return 0 end })
	on:select(0, 0)
	return on, folding.new(on, function() end)
end
-- What is folded moves with edits elsewhere, and is opened by those that reach it.
function T.edits_beside_folds()
	local first = assert((CODE:find("\tif a", 1, true))) - 1
	local after = assert((CODE:find("\nend\n\n", 1, true)))
	for _, case in ipairs({ { 0, 0, "x\n", 2 }, { first - 1, first - 1, "x", 2 }, { first - 1, first - 1, "\n", 1 }, { first - 1, first, "", 1 }, { first, first, "x", 1 }, { after - 1, after, "", 1 }, { after, after, "x", 2 }, { after, after, "\tx\n", 2 } }) do
		local on, own = start(CODE)
		own:fold_all()
		on:replace(case[1], case[2], case[3], "set", 0, 0)
		local count = 0
		for _, one in ipairs(own:list_outermost_folds()) do
			local text = on:get_text_range(one.start_byte, one.end_byte)
			if text:find("^\tif a.*\tend\n$") or text == "\treturn 2\n" then count = count + 1 end
		end
		eq(count, case[4], ("%d to %d: %q"):format(case[1], case[2], case[3]))
	end
end

return T
