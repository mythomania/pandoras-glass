-- Proposed edits in a list, with a preview (ui.edit_review), used as a person would.
local edit_set = require("text.edit_set")
local reviews = require("ui.edit_review")
local keeping = require("ui.kept")
local looks = require("ui.looks")
local shown = require("ui.shown")
local trials = require("ui.trial")
local support = ...
local eq = support.eq
local style = support.style(16)
local T = {}

local function part(text, from, to, replacement) return { text = text, from_byte = from, to_byte = to, replacement = replacement } end

local function start(set)
	local kept, clock = keeping.new(nil), { now = 0 }
	local own = reviews.new({ set = set, now_ms = function() return clock.now end, kept = kept, name = function(address) return address end, colors = function() return nil end, code = function() return nil end })
	local person = { rtl = false, style = function() return style end }
	local sheet = looks.sheet({ page = { fill = looks.color("paper", 0xffffffff), color = looks.color("ink", 0xff000000) } })
	local t = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, clock = clock, w = 1200, h = 600,
		root = shown.new({ person = person, kept = kept, page = function() return { title = "Rename", look = sheet, top = { { kind = "text", key = "status", text = own:status() } }, main = own:main(), side = own:side() } end }) })
	return t, own
end

function T.choosing_what_is_applied()
	local a, b = "one two\nthree\none\n", "\tone\n"
	local set = { title = "Rename", texts = { { address = "a.txt", content = a }, { address = "b.txt", content = b }, { address = "c.txt", content = "" } }, entries = {
		{ parts = { part(1, 0, 3, "ONE") } }, { parts = { part(1, 14, 17, "ONE") } }, { label = "In b", parts = { part(2, 1, 4, "ONE") } } } }
	local t, own = start(set)
	eq(own:status(), "3 changes in 2 files") eq(#own.keys, 5)
	eq(own:label("entry 1 1"), "ONE two") eq(own:label("entry 3 2"), "In b")
	eq(own.field:text(), "ONE two\nthree\nONE\n") eq(#own.field.comparison.regions, 2)
	t:press("checkbox", "ONE two")
	eq(own.field:text(), "one two\nthree\nONE\n") eq(own:status(), "2 of 3 changes in 2 files") eq(own:checked("text 1"), "mixed")
	t:press("checkbox", "a.txt") eq(own:checked("text 1"), "true")
	t:press("checkbox", "a.txt") eq(own:status(), "1 of 3 changes in 1 file")
	-- Selecting a row shows its text there, and doesn't change what is chosen.
	own:show("entry 3 2") t:settle() eq(own.field:text(), "\tONE\n") eq(own.field.on.caret, 1) eq(own:checked("entry 3 2"), "true")
	own.list:ask() t:settle()
	t:key("space") eq(own:status(), "No changes selected") eq(own.field:text(), b)
	t:key("space") t:key("up") t:key("up") eq(own.field:text(), a)
	eq(edit_set.result(own.set, own:chosen())[2], "\tONE\n")
	-- Closing the row of a text hides its entries, and leaves them as they are.
	own:fold("text 1") t:settle() eq(#own.keys, 3) eq(t:find("checkbox", "ONE two"), nil)
	local now, left_out = edit_set.moved(set, { "zero\n" .. a, "\tother\n", "" })
	own:replace(now, left_out) t:settle()
	eq(own:status(), "No changes selected") eq(#own.set.entries, 2)
	own:choose({ 1, 2 }, true) eq(own.field:text(), "zero\nONE two\nthree\nONE\n") t:settle()
	own:close()
end

function T.a_result_that_is_refused()
	local set = { title = "", texts = { { address = "a", content = "1" } }, entries = { { parts = { part(1, 0, 1, "x") } } }, check = function(_, content) return content == "x" and "Not a number" or nil end }
	local t, own = start(set)
	eq(own:trouble(), "Not a number")
	t:press("checkbox", "x") eq(own:trouble(), nil)
end

return T
