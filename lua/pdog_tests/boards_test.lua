-- lua/boards: what others wrote on a board stays as they wrote it, but for what is changed. The example is from https://jsoncanvas.org.
local support = ...
local neighbors = require("pdog_tests.neighbors")
local json = require("web.json")
local drawings = require("drawings.drawing")

local function reader_of(world, module)
	return module.reader({ now_ms = world.tools.now_ms, schedule = world.tools.schedule, random_bytes = world.tools.random_bytes, now_unix_seconds = function() return 1798243200 end })
end
local IMPLS = {}
function IMPLS.canvas(world) return reader_of(world, require("boards.canvas")) end
function IMPLS.excalidraw(world) return reader_of(world, require("boards.excalidraw")) end

local function place(x, y, width, height) return { x = x, y = y, width = width, height = height, turned_radians = 0 } end
local LOOK, BELONGS = { is_rounded = true }, { groups = {}, is_locked = false }
local function new(id, what, at) return { discriminator = "add", item = { id = id, rectangle = at, style = LOOK, metadata = BELONGS, content = what } } end
local function called(file, id) for _, one in ipairs(file.board.items) do if one.id == id then return one end end end
-- The file after the edits, all of which have to fit.
local function change(reader, content, edits)
	local file, unfit, why = reader.change(content, edits)
	assert(file, why)
	support.eq(#unfit, 0, "what doesn't fit")
	return file
end

local CHECKS_OF = {}
function CHECKS_OF.canvas(_, reader, eq)
	local content = [[
{
	"nodes":[
		{"id":"754a8ef995f366bc","type":"group","x":-300,"y":-460,"width":610,"height":200,"label":"JSON Canvas"},
		{"id":"8132d4d894c80022","type":"file","file":"readme.md","x":-280,"y":-200,"width":570,"height":560,"color":"6","subpath":"#Part"},
		{"id":"7efdbbe0c4742315","type":"text","text":"Learn \u00e4","x":-280,"y":-440,"width":217,"height":80,"of":{"a plugin": [1.50, null]}},
		{"id":"0ba565e7f30e0652","type":"link","url":"https://example.org","x":360,"y":-400,"width":400,"height":400,"color":"#FF0000"},
		{"id":"new","type":"later","x":0,"y":0,"width":1,"height":1}
	],
	"edges":[
		{"id":"6fa11ab87f90b8af","fromNode":"7efdbbe0c4742315","fromSide":"right","toNode":"8132d4d894c80022","toSide":"left","toEnd":"none"},
		{"id":"x","fromNode":"nowhere","toNode":"8132d4d894c80022"}
	], "metadata": {"version": "1.0-1.0"}
}
]]
	local file = assert(reader.read(content))
	local kinds, lines = {}, {}
	for _, one in ipairs(file.board.items) do
		if one.content.discriminator == "line" then lines[#lines + 1] = one else kinds[#kinds + 1] = one.content.discriminator .. (one.style.color and " " .. one.style.color or "") end
	end
	eq(table.concat(kinds, ", "), "group, file purple, text, address #FF0000, unknown", "things")
	local FILE, TEXT, LINE = "8132d4d894c80022", "7efdbbe0c4742315", "6fa11ab87f90b8af"
	eq(called(file, FILE).content.address .. called(file, FILE).content.subpath .. called(file, TEXT).content.text .. called(file, "new").content.name, "readme.mdPartLearn älater", "what they say")
	eq(#lines, 1, "one leads nowhere")
	local at, points = lines[1].rectangle, lines[1].content.relative_points
	eq(table.concat({ at.x + points[1].x, at.y + points[1].y, at.x + points[2].x, at.y + points[2].y, tostring(lines[1].content.target_end.has_arrow) }, " "), "-63 -400 -280 80 false", "from side to side")
	eq(change(reader, content, {}).content, content, "nothing changed")
	-- Only what changes is another one.
	local changed = change(reader, content, { { discriminator = "what", id = TEXT, content = { discriminator = "text", text = "So \"it\" is", is_markdown = true, is_wrapped = true } }, { discriminator = "place", id = "new", rectangle = place(0, 7.4, 1, 1) } })
	eq(changed.content, (content:gsub('"Learn \\u00e4"', function() return '"So \\"it\\" is"' end):gsub('"later","x":0,"y":0', '"later","x":0,"y":7')), "only that")
	changed = change(reader, content, { { discriminator = "remove", id = TEXT }, { discriminator = "remove", id = LINE } })
	eq(changed.content, (content:gsub('[^\n]*7efdbbe0c4742315","type[^\n]*\n', ""):gsub('%s*{"id":"6fa[^\n]*', "")), "with its line")
	changed = change(reader, "", { new("one", { discriminator = "file", address = "a.md", subpath = "^x" }, place(0, 0, 10, 10)) })
	eq(called(assert(reader.read(changed.content)), "one").content.address .. called(changed, "one").content.subpath, "a.md^x", "in a file that was empty")
	eq(reader.change(content, { new("one", { discriminator = "shape", shape = "ellipse" }, place(0, 0, 1, 1)) }), nil, "there are no shapes")
	eq(reader.read("[1, 2"), nil, "not a board")
	eq(reader.read("[]"), nil, "not a board either")
end

function CHECKS_OF.excalidraw(_, reader, eq)
	local file = change(reader, reader.new().content, { new("one", { discriminator = "shape", shape = "diamond", text = "Is it ripe?" }, place(0, 0, 200, 100)), new("two", { discriminator = "text", text = "A text\nof two lines", is_markdown = false, is_wrapped = false }, place(0, 900, 1, 1)) })
	-- A field that nobody knows, and a number that is written another way, stay.
	local UNKNOWN = '"of":{"b" : 1.50,"a":[ ]}'
	local content, count = file.content:gsub('"version":%d+', function(version) return UNKNOWN .. "," .. version end)
	assert(count >= 3, "a text in a shape is an element of its own")
	local changed = change(reader, content, { { discriminator = "what", id = "one", content = { discriminator = "shape", shape = "diamond", text = "Is it?" } } })
	eq(called(assert(reader.read(changed.content)), "one").content.text, "Is it?")
	local _, left = changed.content:gsub('"of":{"b" : 1.50,"a":%[ %]}', "")
	eq(left, count, "unknown fields")
	-- Its text goes along with it.
	local without = change(reader, changed.content, { { discriminator = "remove", id = "one" } })
	local kept = 0
	for _, one in ipairs(assert(json.parse(without.content, 100)).fields.elements.items) do if one.fields.isDeleted ~= true then kept = kept + 1 end end
	eq(kept, 1, "only the other text")
	eq(reader.read("[1, 2"), nil, "not a board")
end

local tests = {}
for of, check in pairs(CHECKS_OF) do tests["own_" .. of] = neighbors.each(support, { [of] = IMPLS[of] }, { own = check })["own_" .. of] end

function tests.a_drawing_item_keeps_text_that_is_not_utf8()
	local text = "caf\233"
	local item = new("one", { discriminator = "text", text = text, is_markdown = false, is_wrapped = false }, place(0, 0, 10, 10)).item
	local saved = json.serialize_surrogateescape(drawings.serialize_items({ item }))
	local items = drawings.parse_items((json.parse_surrogateescape(saved)))
	support.eq(#items, 1)
	support.eq(items[1].content.text, text)
end
return tests
