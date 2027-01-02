-- A made-up repository and edits to it, one after another, for kept_test.lua: what a file can take of another one, each
-- changed while the files that took it stay as they are.
-- steps: { label, walked?, edit... }[]. walked: the files that are walked when the results of all steps before are kept:
--   only where docs/types.md, "Checking only what changed", says what a file depends on
--   edit: { path, text or false }: the file is that now, or gone. { path, old, new }: `old`, which is there once, becomes `new`
-- apply(tree, step) -> the tree after it; files: those of the first step
local SHAPES = [[
--: Point = { x = Number, y = Number }
--: Size = { wide = Number, high = Number }
--: Square = { wide = Number, high = Number, side = Number }
--: extends(Square, Size)
--: Mark = { name = String, weight = Number, round = Number }
--: Corner = { round = Number }
--: Frame = { corner = Corner, mark = Mark }
--: Kind = OneOf("point", "box", "frame")
local M = {}

function M.point(x, y)
	--: is(x, Number); is(y, Number)
	--: returns(Point)
	local point = { x = x, y = y } --: is(point, Point)
	return point
end

function M.length(point)
	--: is(point, Point)
	return math.sqrt(point.x * point.x + point.y * point.y)
end

function M.area(size)
	--: is(size, Size)
	return size.wide * size.high
end

function M.mark(name, weight)
	local mark = { name = name, weight = weight, round = 0 } --: is(mark, Mark)
	return mark
end

function M.kind(kind)
	--: is(kind, Kind)
	return kind
end

M.unit = 1

return M
]]

local FILES = {
	["lua/shapes.lua"] = SHAPES,
	-- A module that is a function.
	["lua/shout.lua"] = [[
return function(text)
	--: is(text, String)
	return text:upper()
end
]],
	["lua/length.lua"] = [[
local shapes = require("shapes")
return shapes.length(shapes.point(3, 4))
]],
	["lua/area.lua"] = [[
local shapes = require("shapes")

local function area_of(size)
	--: is(size, shapes.Size)
	return shapes.area(size)
end
return area_of
]],
	["lua/marks.lua"] = [[
local shapes = require("shapes")
local shout = require("shout")
local mark = shapes.mark("a", 1)
return shout(mark.name) .. mark.weight
]],
	["lua/frames.lua"] = [[
local shapes = require("shapes")

local function round_of(frame)
	--: is(frame, shapes.Frame)
	return frame.corner.round + 1
end
return round_of
]],
	["lua/kinds.lua"] = [[
local shapes = require("shapes")
return shapes.kind("frame")
]],
	["lua/squares.lua"] = [[
local shapes = require("shapes")

local function area_of(square)
	--: is(square, shapes.Square)
	return shapes.area(square)
end
return area_of
]],
	-- Interfaces with a type parameter, and one that shares a member with it.
	["lua/stores.lua"] = [[
local Store = {} --: is_interface(Store(T))
function Store.take()
	--: returns(Optional(T))
end
local TextStore = {} --: is_interface(TextStore); extends(TextStore, Store(String))
TextStore.take = Store.take
return { Store = Store, TextStore = TextStore }
]],
	["lua/store_users.lua"] = [[
local stores = require("stores")

local function take_from_both(texts, store)
	--: is(texts, stores.TextStore); is(store, stores.Store(T))
	--: returns(Optional(T))
	local text = texts.take()
	local _ = text and text:upper()
	return store.take()
end
return take_from_both
]],
	-- Says something of a type of another file, which those that require it learn.
	["lua/boxes.lua"] = [[
local shapes = require("shapes")
--: Box = { wide = Number, high = Number, deep = Number }
--: extends(Box, shapes.Size)
local M = {}
function M.box(wide, high, deep)
	local box = { wide = wide, high = high, deep = deep } --: is(box, Box)
	return box
end
return M
]],
	["lua/volume.lua"] = [[
local boxes = require("boxes")
local area = require("area")
local box = boxes.box(1, 2, 3)
return area(box) * box.deep
]],
	-- Says something of a type of the hub that the hub doesn't know, and those that require it learn that, however far away.
	["lua/flat.lua"] = [[
local shapes = require("shapes")
--: Flat = { x = Number, y = Number }
--: extends(shapes.Point, Flat)
local M = {}
function M.sum(flat)
	--: is(flat, Flat)
	return flat.x + flat.y
end
return M
]],
	["lua/through.lua"] = [[
local flat = require("flat")
return { sum = flat.sum }
]],
	["lua/sums.lua"] = [[
local shapes = require("shapes")
local through = require("through")
return through.sum(shapes.point(1, 2))
]],
	-- Says something of two types of the hub, and returns nothing of its own.
	["lua/joins.lua"] = [[
local shapes = require("shapes")
--: Round = { round = Number }
--: extends(shapes.Corner, Round)
--: extends(shapes.Mark, shapes.Corner)
return { one = 1 }
]],
	-- Requires that file, so whoever requires this one learns what that one says, and reads nothing else of it.
	["lua/joined.lua"] = [[
local joins = require("joins")
return { one = joins.one }
]],
	["lua/plates.lua"] = [[
local shapes = require("shapes")
local joined = require("joined")

local function round_of(corner)
	--: is(corner, shapes.Corner)
	return corner.round
end
local function mark_of(mark)
	--: is(mark, shapes.Mark)
	return round_of(mark) + joined.one
end
return mark_of
]],
	-- Hands on all of another file.
	["lua/whole.lua"] = [[
local shapes = require("shapes")
local all = shapes
return { all = all }
]],
	["lua/far.lua"] = [[
local whole = require("whole")
return whole.all.unit + 1
]],
	["lua/top.lua"] = [[
local length = require("length")
local volume = require("volume")
local far = require("far")
return length + volume + far
]],
	["lua/alone.lua"] = [[
local M = {}
function M.twice(number)
	return number * 2
end
return M
]],
}

local S, AREA, MARKS, LENGTH, FAR, WHOLE = "lua/shapes.lua", "lua/area.lua", "lua/marks.lua", "lua/length.lua", "lua/far.lua", "lua/whole.lua"
local SHOUT, BOXES, KINDS, SQUARES, FRAMES, VOLUME, TOP = "lua/shout.lua", "lua/boxes.lua", "lua/kinds.lua", "lua/squares.lua", "lua/frames.lua",
	"lua/volume.lua", "lua/top.lua"
local EXTRA = "--: Extra = { more = Number }\n"
local SPARE = "\nfunction M.spare(value)\n\t--: is(value, Number)\n\t--: returns(Number)\n\treturn value\nend\n"
local RING = 'local other = require("ring_b")\nreturn { one = 1, other = other }\n'

local steps = {
	{ label = "nothing changed", walked = {} },

	-- Types.
	{ label = "hub: a type that nobody uses", walked = { S, WHOLE }, { S, "local M = {}\n", EXTRA .. "local M = {}\n" } },
	{ label = "leaf: names the new type", walked = { AREA },
		{ AREA, "return area_of\n", "local extra = { more = 1 } --: is(extra, shapes.Extra)\nreturn area_of\n" } },
	{ label = "hub: the type that the leaf names is gone", { S, EXTRA, "" } },
	{ label = "hub: it is back in another shape", { S, "local M = {}\n", "--: Extra = { more = String, less = Number }\nlocal M = {}\n" } },
	{ label = "leaf: names a type that isn't there",
		{ AREA, "return area_of\n", "local function missing(value)\n\t--: is(value, shapes.Missing)\n\treturn value\nend\nreturn missing and area_of\n" } },
	{ label = "hub: that type is added", { S, "local M = {}\n", "--: Missing = { there = Boolean }\nlocal M = {}\n" } },
	{ label = "hub: a field of a type has another type", { S, "weight = Number,", "weight = String," } },
	{ label = "hub: as it was", { S, "weight = String,", "weight = Number," } },
	{ label = "hub: a type that is reached through another one changes", { S, "Corner = { round = Number }", "Corner = { round = String }" } },
	{ label = "all as at first; hub: one of a OneOf is gone", { S, SHAPES }, { AREA, FILES[AREA] }, { S, '"box", "frame")', '"box")' } },
	{ label = "hub: as at first, without an extends", { S, SHAPES }, { S, "--: extends(Square, Size)\n", "" } },
	{ label = "hub: as at first, a type has another name", { S, SHAPES }, { S, "--: Corner = { round = Number }", "--: Edge = { round = Number }" },
		{ S, "corner = Corner,", "corner = Edge," } },
	{ label = "hub: as at first, two types the other way around", { S, SHAPES },
		{ S, "--: Mark = { name = String, weight = Number, round = Number }\n--: Corner = { round = Number }\n",
			"--: Corner = { round = Number }\n--: Mark = { name = String, weight = Number, round = Number }\n" } },
	{ label = "hub: a second name for a type", { S, "local M = {}\n", "--: Dot = { x = Number, y = Number, z = Number }\n--: extends(Dot, Point)\nlocal M = {}\n" } },
	{ label = "hub: a type has one more field", { S, "--: Point = { x = Number, y = Number }", "--: Point = { x = Number, y = Number, z = Optional(Number) }" } },
	{ label = "hub: as at first", { S, SHAPES } },
	{ label = "a file in between: without its extends of a type of the hub", { BOXES, "--: extends(Box, shapes.Size)\n", "" } },
	{ label = "a file in between: as at first", { BOXES, FILES[BOXES] } },
	{ label = "a file says no more that a type of the hub is one of its own", { "lua/flat.lua", "--: extends(shapes.Point, Flat)\n", "" } },
	{ label = "it says so again", { "lua/flat.lua", FILES["lua/flat.lua"] } },
	{ label = "a file says no more that a type of the hub is another one of the hub", { "lua/joins.lua", "--: extends(shapes.Mark, shapes.Corner)\n", "" } },
	{ label = "it says so again", { "lua/joins.lua", FILES["lua/joins.lua"] } },
	{ label = "a file that needs what is said there changes, and nothing between them", walked = { "lua/plates.lua" },
		{ "lua/plates.lua", "return mark_of\n", "return mark_of or round_of\n" } },

	-- Fields of what the hub returns.
	{ label = "hub: a function that nobody calls", walked = { S, WHOLE, FAR }, { S, "\nM.unit = 1\n", SPARE .. "\nM.unit = 1\n" } },
	{ label = "leaf: calls it with the wrong type", { LENGTH, "return ", 'local spare = shapes.spare("x")\nreturn ' } },
	{ label = "hub: it takes what the leaf gives", walked = { S, LENGTH, WHOLE, FAR }, { S, "--: is(value, Number)\n\t--: returns(Number)\n\treturn value\n", "--: is(value, String)\n\t--: returns(String)\n\treturn value\n" } },
	{ label = "hub: a function that others call is gone", { S, "function M.area(size)", "local function area(size)" } },
	{ label = "hub: it is back", { S, "local function area(size)", "function M.area(size)" } },
	{ label = "leaf: calls a function that isn't there", { MARKS, "return ", "local absent = shapes.absent(1)\nreturn " } },
	{ label = "hub: that function is added", { S, "\nM.unit = 1\n", "\nfunction M.absent(value)\n\treturn value + 1\nend\n\nM.unit = 1\n" } },
	{ label = "hub: a function takes another type", { S, "--: is(x, Number); is(y, Number)", "--: is(x, String); is(y, Number)" } },
	{ label = "hub: a function returns in two ways, and a leaf uses that", { S, SHAPES }, { MARKS, FILES[MARKS] },
		{ S, "\nM.unit = 1\n", "\nfunction M.found(name)\n\t--: is(name, String)\n\t--: returns(Number, Nil)\n\t--: returns(Nil, String)\n\tif name == \"a\" then return 1, nil end\n\treturn nil, name\nend\n\nM.unit = 1\n" },
		{ LENGTH, "return ", 'local place, why = shapes.found("b")\nlocal said = place and place + 1 or why\nif not place then said = why:upper() end\nreturn ' } },
	{ label = "leaf: a comment, while that is kept", walked = { LENGTH }, { LENGTH, "local place", "-- Two ways.\nlocal place" } },
	{ label = "hub: the two ways say something else of each other", { S, "--: returns(Nil, String)", "--: returns(Nil, Optional(String))" } },
	{ label = "all as at first; hub: a function has another name", { S, SHAPES }, { LENGTH, FILES[LENGTH] }, { MARKS, FILES[MARKS] },
		{ S, "function M.kind(kind)", "function M.sort(kind)" } },
	{ label = "hub: as at first, a field that one leaf reads has another type", walked = { S, FAR, WHOLE }, { S, SHAPES }, { S, "M.unit = 1\n", 'M.unit = "one"\n' } },
	{ label = "hub: as at first, an error in a function", { S, SHAPES }, { S, "return size.wide * size.high", "return size.wide * size.deep" } },
	{ label = "hub: and a type more while it has the error", { S, "local M = {}\n", EXTRA .. "local M = {}\n" } },
	{ label = "hub: it can't be parsed", { S, SHAPES }, { S, "local M = {}\n", "local M = {}\nlocal = 1\n" } },
	{ label = "hub: as at first", { S, SHAPES } },
	{ label = "leaf: a comment", walked = { LENGTH }, { LENGTH, "return ", "-- The length.\nreturn " } },
	{ label = "leaf: an error", { LENGTH, "return ", 'local wrong = ("x")()\nreturn ' } },
	{ label = "leaf: as at first", walked = {}, { LENGTH, FILES[LENGTH] } },
	{ label = "leaf: returns another type", { LENGTH, "return shapes.length(shapes.point(3, 4))", "return tostring(shapes.length(shapes.point(3, 4)))" } },
	{ label = "leaf: as at first", { LENGTH, FILES[LENGTH] } },
	{ label = "leaf: reads a field with a key that isn't written out", { KINDS, 'shapes.kind("frame")', 'shapes["ki" .. "nd"]("frame")' } },
	{ label = "leaf: gives a field of the hub another value", { KINDS, FILES[KINDS] }, { MARKS, "return ", 'shapes.unit = "one"\nreturn ' } },
	{ label = "leaf: gives it a value of its type", { MARKS, 'shapes.unit = "one"\n', "shapes.unit = 2\n" } },
	{ label = "hub: that field is a text", { S, "M.unit = 1\n", 'M.unit = "one"\n' } },
	{ label = "both as at first", { S, SHAPES }, { MARKS, FILES[MARKS] } },

	-- All of the hub, handed on.
	{ label = "a file far away calls a function of the hub that isn't there", { FAR, "return whole.all.unit + 1", "return whole.all.unit + whole.all.spare(1)" } },
	{ label = "hub: that function is added", { S, "\nM.unit = 1\n", SPARE .. "\nM.unit = 1\n" } },
	{ label = "hub: it has another type", { S, "--: is(value, Number)\n\t--: returns(Number)\n\treturn value\n", "--: is(value, String)\n\t--: returns(String)\n\treturn value\n" } },
	{ label = "all as at first", { S, SHAPES }, { FAR, FILES[FAR] } },

	-- A module that is no table.
	{ label = "a function that is a module takes another type", { SHOUT, "--: is(text, String)\n\treturn text:upper()", "--: is(text, Number)\n\treturn text + 1" } },
	{ label = "it is a table now", { SHOUT, "return { shout = function(text)\n\treturn text:upper()\nend }\n" } },
	{ label = "it is a function again", { SHOUT, FILES[SHOUT] } },

	-- Files that come and go.
	{ label = "a file that others require is gone", { BOXES, false } },
	{ label = "it is back", walked = {}, { BOXES, FILES[BOXES] } },
	{ label = "a new file that nobody requires", walked = { "lua/new.lua" }, { "lua/new.lua", 'return require("alone").twice(2)\n' } },
	{ label = "it has an error that stays", { "lua/new.lua", 'return require("alone").twice("two")\n' } },
	{ label = "the file that it requires changes beside that error", { "lua/alone.lua", "function M.twice(number)", "function M.half(number)\n\treturn number / 2\nend\nfunction M.twice(number)" } },
	{ label = "the new file is gone", { "lua/new.lua", false }, { "lua/alone.lua", FILES["lua/alone.lua"] } },

	-- Circles.
	{ label = "two files require each other, and one is above them", { "lua/ring_a.lua", RING },
		{ "lua/ring_b.lua", 'local other = require("ring_a")\nreturn { two = 2, other = other }\n' },
		{ "lua/over.lua", 'local ring = require("ring_a")\nlocal shapes = require("shapes")\nreturn ring.one + shapes.unit\n' } },
	{ label = "nothing changed, with the circle" },
	{ label = "hub: a field has another type, with the circle", { S, "M.unit = 1\n", 'M.unit = "one"\n' } },
	{ label = "the circle is open", { S, SHAPES }, { "lua/ring_b.lua", "return { two = 2 }\n" } },
	{ label = "nothing changed, without the circle", walked = {} },
	{ label = "a file requires itself", { "lua/ring_b.lua", 'local own = require("ring_b")\nreturn { two = 2, own = own }\n' } },
	{ label = "the files of the circle are gone", { "lua/ring_a.lua", false }, { "lua/ring_b.lua", false }, { "lua/over.lua", false } },

	-- Several at once.
	{ label = "the hub and two leaves change together", { S, "--: Size = { wide = Number, high = Number }", "--: Size = { wide = Number, high = Number, deep = Optional(Number) }" },
		{ SQUARES, "return shapes.area(square)", "return shapes.area(square) + square.side" }, { FRAMES, "+ 1", "+ 2" } },
	{ label = "all as at first", walked = {}, { S, SHAPES }, { SQUARES, FILES[SQUARES] }, { FRAMES, FILES[FRAMES] } },
	{ label = "the top changes", walked = { TOP }, { TOP, "return length + volume + far", "return length + volume - far" } },

	-- Interfaces with a type parameter.
	{ label = "an interface is extended with another type", { "lua/stores.lua", "Store(String))", "Store(Number))" } },
	{ label = "it is as at first again", { "lua/stores.lua", "Store(Number))", "Store(String))" } },
	{ label = "the member of the interface with a parameter gives a list", { "lua/stores.lua", "returns(Optional(T))", "returns(List(T))" } },
	{ label = "the interfaces are as at first", { "lua/stores.lua", "returns(List(T))", "returns(Optional(T))" } },
}

local function apply(tree, step)
	local after = {}
	for path, source in pairs(tree) do
		after[path] = source
	end
	for _, edit in ipairs(step) do
		local path, old, new = edit[1], edit[2], edit[3]
		if new then
			local from, to = after[path]:find(old, 1, true)
			assert(from and not after[path]:find(old, to + 1, true), step.label .. ": not there once in " .. path .. ": " .. old)
			after[path] = after[path]:sub(1, from - 1) .. new .. after[path]:sub(to + 1)
		else
			after[path] = old or nil
		end
	end
	return after
end

return { files = FILES, steps = steps, apply = apply }
