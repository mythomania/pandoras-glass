-- One of each of the controls, for trying them: a menu with a submenu, a context menu, two selects, a checkbox, a dialog, and
-- a text of several lines with a scroll bar. What was done last is written at the top. What there is to see is described in
-- example.controls_page, how it looks in example.controls_look.
--
--   controls(options) -> { root, kept, page, out }; options: person, now_ms, saved: what out() gave some time
--     page() -> the description, for ui.page
local changes = require("things.changes")
local controls_look = require("example.controls_look")
local controls_page = require("example.controls_page")
local controls = require("ui.control")
local elements = require("ui.elements")
local keeping = require("ui.kept")
local shown = require("ui.shown")
local things = require("ui.things")

--: Saved = { values = controls_page.Values, ui = keeping.Saved }
--: Options = { person = elements.Person, now_ms = Function({}, { Number }), saved = Optional(Saved) }

local SIZES, NUMBERS = { "Small", "Medium", "Large" }, {}
--: is(SIZES, List(String))
--: is(NUMBERS, List(String))
for i = 1, 200 do NUMBERS[i] = ("%d"):format(i) end

local function source_of(keys)
	--: is(keys, List(String))
	return { count = function() return #keys end, key_at = function(i) return keys[i] end, index_of = function(key)
		for i, one in ipairs(keys) do
			if one == key then return i, true end
		end
		return 1, false
	end, name = function(key) return key end }
end
--: is_function(source_of, { List(String) }, { controls.Source })

return function(o)
	--: is(o, Options)
	local person, saved, noted, last = o.person, o.saved, changes.new(), "Nothing yet"
	local values, kept = saved and saved.values or { wrap = true, size = "Medium", number = "50", naming = false }, keeping.new(saved and saved.ui)
	--: is(values, controls_page.Values)

	local function did(what)
		--: is(what, String)
		last = what
		noted:wrote("last")
	end
	local describe = controls_page.new({ values = values, last = function() return last end, did = did, set = function(what)
		noted:wrote("values")
		did(what)
	end, read = function(name) noted:read(name) end, sizes = source_of(SIZES), numbers = source_of(NUMBERS),
		name = kept:field("name", { now_ms = o.now_ms, text = "Untitled" }),
		text = kept:field("text", { now_ms = o.now_ms, multiline = true, text = ("A text of several lines. It breaks where the window ends.\n"):rep(40) }) })
	local function page() return describe(controls_look) end
	--: is_function(page, {}, { things.Page })
	return { root = shown.new({ person = person, kept = kept, page = page }), kept = kept, page = page,
		out = function() return { values = values, ui = kept:out() } end }
end
