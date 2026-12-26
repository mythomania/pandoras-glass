-- Folding lines by their indentation (text.folding), and how text.editor shows it.
local editor = require("text.editor")
local edits = require("text.edit")
local folding = require("text.folding")
local support = ...
local eq = support.eq
local style = support.style(16)
local T = {}

local CODE = "local M = {}\n\nfunction M.one(a)\n\tif a then\n\t\tb()\n\n\t\tc()\n\tend\nend\n\nfunction M.two()\n\treturn 2\nend\n"

local function start(text)
	local on = edits.new({ text = text, multiline = true, now_ms = function() return 0 end })
	on:select(0, 0)
	return on, folding.new(on, function() end)
end
local function hidden(own)
	local out = {}
	for i, one in ipairs(own:folds()) do out[i] = own.on:between(one.from, one.to) .. one.lines end
	return table.concat(out, "|")
end

function T.what_is_folded()
	local on, own = start(CODE)
	local a, b = CODE:find("b()", 1, true) - 1, CODE:find("return", 1, true) - 1
	-- The innermost block around the caret, then the one around that. The caret goes to the line that stays.
	on:select(a, a) eq(own:fold(a), true) eq(hidden(own), "\t\tb()\n\n\t\tc()\n3") eq(on.caret, CODE:find("then", 1, true) + 3)
	eq(own:fold(on.caret), true) eq(hidden(own), "\tif a then\n\t\tb()\n\n\t\tc()\n\tend\n5") eq(on.caret, CODE:find("(a)", 1, true) + 2)
	eq(own:fold(on.caret), false)
	eq(own:unfold(on.caret), true) eq(hidden(own), "\t\tb()\n\n\t\tc()\n3")
	own:unfold_all() eq(hidden(own), "") own:fold_all() eq(#own.folded, 3) eq(#own:folds(), 2)
	local kept = own:out()
	own:unfold_all() own:back(kept) eq(#own.folded, 3)
	eq(own:can_fold(0), false) eq(own:can_fold(CODE:find("function", 1, true) - 1), true) eq(own:can_fold(CODE:find("\nend", 1, true)), false)
	-- Another caret opens only what it is in.
	on:select(b, b) own:follow_carets() eq(#own:folds(), 1) eq(#own.folded, 2)
	on:select(0, #CODE) own:follow_carets() eq(#own.folded, 0)
	for _, text in ipairs({ "", "a", "\n", "a\n\tb", "a\r\n\tb\r\n\tc\r\nd", ("\t"):rep(70000) .. "a\n", "a\n" .. ("\n"):rep(500) .. "\tb\n" }) do
		local other, folds = start(text)
		folds:fold_all() folds:fold(other:length()) folds:can_fold(0)
		if text:find("\r") then eq(hidden(folds), "\tb\r\n\tc\r\n2") end
		if text == "a\n\tb" then eq(#folds.folded, 0) end
	end
	local long = "a {\n\t" .. ("x"):rep(200000) .. "\n\tb\n}\n"
	local _, folds = start(long)
	folds:fold_all() eq(folds:folds()[1].lines, 2) eq(folds:folds()[1].to, #long - 2)
end

-- What is folded moves with edits elsewhere, and is opened by those that reach it.
function T.edits_beside_folds()
	local first = CODE:find("\tif a", 1, true) - 1
	local after = CODE:find("\nend\n\n", 1, true)
	for _, case in ipairs({ { 0, 0, "x\n", 2 }, { first - 1, first - 1, "x", 2 }, { first - 1, first - 1, "\n", 1 }, { first - 1, first, "", 1 }, { first, first, "x", 1 }, { after - 1, after, "", 1 }, { after, after, "x", 2 }, { after, after, "\tx\n", 2 } }) do
		local on, own = start(CODE)
		own:fold_all()
		on:replace(case[1], case[2], case[3], "set", 0, 0)
		local count = 0
		for _, one in ipairs(own:folds()) do
			local text = on:between(one.from, one.to)
			if text:find("^\tif a.*\tend\n$") or text == "\treturn 2\n" then count = count + 1 end
		end
		eq(count, case[4], ("%d to %d: %q"):format(case[1], case[2], case[3]))
	end
end

function T.shown_and_pressed()
	local on, own = start(CODE)
	local ed = editor.new(on, style)
	ed:set_width(500) ed:fold_with(own) ed:show(0, 1000)
	local high, line = ed:height(), ed.parts.line_height
	own:fold_all() ed:show(0, 1000)
	eq(math.floor((high - ed:height()) / line + 0.5), 6)
	local marks = ed:fold_marks(1, #ed.layout.lines)
	eq(#marks, 2) eq(marks[1].is_folded, true)
	-- Down skips it, and right goes into it.
	local at = CODE:find("(a)", 1, true) + 2
	on:select(at, at) ed:move_lines(1) eq(on:between(on.caret, on.caret), "") eq(#own:folds(), 2)
	assert(on.caret >= CODE:find("\nend", 1, true))
	on:select(at, at) ed:move_right() ed:show(0, 1000) eq(on.caret, at + 1) eq(#own:folds(), 2)
	own:unfold_all() own:fold_all() ed:show(0, 1000)
	local mark = ed:fold_marks(1, #ed.layout.lines)[1]
	ed:press(mark.x + 1, mark.y + 1, "char") ed:show(0, 1000)
	eq(own:folds()[1].lines, 3)
	-- In the gap beside the text, it's folded again.
	ed:press(-4, mark.y + 1, "char") ed:show(0, 1000) eq(own:folds()[1].lines, 5)
end

return T
