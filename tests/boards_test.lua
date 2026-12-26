-- lua/boards: every check is made with each kind of board. What Excalidraw itself makes of what we wrote is asked too, if it's there: NODE, and EXCALIDRAW: a node_modules with @excalidraw/excalidraw 0.17.6, react 18, react-dom 18 and jsdom.
-- JSON Canvas has no program of its own that runs without a window. Its example is from https://jsoncanvas.org.
local support = ...
local neighbors = require("neighbors")
local json = require("web.json")

local function reader_of(world, module)
	return module.reader({ now_ms = world.tools.now_ms, wake = world.tools.wake, random = world.tools.random, unix_time = function() return 1798243200 end })
end
local IMPLS = {}
function IMPLS.canvas(world) return { reader = reader_of(world, require("boards.canvas")), is_markdown = true } end
function IMPLS.excalidraw(world) return { reader = reader_of(world, require("boards.excalidraw")), is_markdown = false } end

local function place(x, y, width, height) return { x = x, y = y, width = width, height = height, turned_radians = 0 } end
local function card(own, text, at) return { is = "text", place = at, text = text, is_markdown = own.is_markdown } end
local function change(world, board, edits) return world.value(function(told) return board.change(edits, told) end) end
local function fails(world, eq, board, edits, why) eq(world.ask(function(told) return board.change(edits, told) end).is, "failed", why) end
local function said(board, text) for _, one in ipairs(board.things) do if one.text == text then return one end end error("no " .. text, 2) end

local CHECKS = {}

function CHECKS.builds_and_changes(world, own, eq)
	local empty = own.reader.new()
	eq(#empty.things + #empty.lines, 0, "empty")
	local pears, plums, all = card(own, "Pears \"now\"\n& then", place(-10, 0, 200, 60)), card(own, "Plums", place(400, 0, 200, 60)), { is = "group", place = place(-50, -50, 800, 300), text = "Fruit" }
	local board = change(world, empty, { { is = "new thing", thing = all }, { is = "new thing", thing = pears }, { is = "new thing", thing = plums }, { is = "new line", from = pears, to = plums, text = "before" } })
	eq(#board.things .. " " .. #board.lines, "3 1", "all there")
	eq(#empty.things, 0, "a value")
	local line = board.lines[1]
	eq(line.text .. tostring(line.from.has_arrow) .. tostring(line.to.has_arrow), "beforefalsetrue", "the line")
	eq(line.from.thing.text .. line.to.thing.text, pears.text .. "Plums", "what it holds on to")
	assert(line.from.y >= 0 and line.from.y <= 60 and line.to.y >= 0 and line.to.y <= 60, "level")
	assert(line.from.x > 0 and line.to.x == 400, "at the edges")
	-- Whoever it holds on to is moved.
	local moving = said(board, "Plums")
	local to = { x = 400, y = 500, width = moving.place.width, height = moving.place.height, turned_radians = 0 }
	local moved = change(world, board, { { is = "new place", thing = moving, place = to }, { is = "new text", line = line, text = "after" } })
	eq(said(moved, "Plums").place.y, 500, "moved")
	assert(moved.lines[1].to.y >= 499, "the line came along: " .. moved.lines[1].to.y)
	eq(moved.lines[1].text, "after", "another text")
	eq(said(moved, pears.text).place.x, -10, "the other stays")
	moved = change(world, moved, { { is = "new text", thing = said(moved, "Plums"), text = "Prunes" }, { is = "new text", thing = said(moved, "Fruit"), text = "Dried" } })
	eq(#own.reader.read(moved.content).things, 3, "read again")
	said(moved, "Prunes")
	said(moved, "Dried")
	-- All or none.
	fails(world, eq, moved, { { is = "removal", thing = said(moved, "Prunes") }, { is = "removal", thing = plums } }, "not of this board")
	fails(world, eq, moved, { { is = "new line", from = plums, to = said(moved, "Prunes") } }, "a line from nowhere")
	local without = change(world, moved, { { is = "removal", thing = said(moved, "Prunes") } })
	eq(#without.things .. " " .. #without.lines, "2 0", "with its line")
	without = change(world, without, { { is = "removal", thing = without.things[1] }, { is = "removal", thing = without.things[2] } })
	eq(#without.things, 0, "nothing left")
	json.read(without.content)
	eq(#change(world, without, { { is = "new thing", thing = pears } }).things, 1, "and one again")
	without = change(world, moved, { { is = "removal", line = moved.lines[1] } })
	eq(#without.things .. " " .. #without.lines, "3 0", "only the line")
	assert(own.reader.read("[1, 2") == nil and own.reader.read("[]") == nil, "neither is a board")
end

local tests = neighbors.each(support, IMPLS, CHECKS)

local CHECKS_OF = {}
function CHECKS_OF.canvas(world, own, eq)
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
	local board = own.reader.read(content)
	local kinds = {}
	for i, one in ipairs(board.things) do kinds[i] = one.is .. (one.color and " " .. one.color or "") end
	eq(table.concat(kinds, ", "), "group, file purple, text, address #FF0000, unknown", "things")
	eq(board.things[2].address .. board.things[2].part .. board.things[3].text .. board.things[5].what, "readme.mdPartLearn älater", "what they say")
	local line = board.lines[1]
	eq(#board.lines, 1, "one leads nowhere")
	eq(table.concat({ line.from.x, line.from.y, line.to.x, line.to.y, tostring(line.to.has_arrow) }, " "), "-63 -400 -280 80 false", "from side to side")
	eq(world.value(function(told) return board.change({}, told) end).content, content, "nothing changed")
	-- Only what changes is another one.
	local three, five = board.things[3], board.things[5]
	local changed = change(world, board, { { is = "new text", thing = three, text = "So \"it\" is" }, { is = "new place", thing = five, place = place(0, 7.4, 1, 1) } })
	eq(changed.content, (content:gsub('"Learn \\u00e4"', function() return '"So \\"it\\" is"' end):gsub('"later","x":0,"y":0', '"later","x":0,"y":7')), "only that")
	changed = change(world, board, { { is = "removal", thing = three } })
	eq(changed.content, (content:gsub('[^\n]*7efdbbe0c4742315","type[^\n]*\n', ""):gsub('%s*{"id":"6fa[^\n]*', "")), "with its line")
	changed = change(world, board, { { is = "new line", from = five, to = three } })
	assert(changed.content:find('"toNode":"8132d4d894c80022"},\n\t\t{"fromNode":"new"', 1, true), changed.content)
	changed = change(world, own.reader.read(""), { { is = "new thing", thing = { is = "file", place = place(0, 0, 10, 10), address = "a.md", part = "^x", color = "green" } } })
	eq(changed.things[1].address .. changed.things[1].part .. changed.things[1].color, "a.md^xgreen", "in a file that was empty")
	fails(world, eq, board, { { is = "new thing", thing = { is = "shape", shape = "ellipse", place = place(0, 0, 1, 1) } } }, "there are no shapes")
	fails(world, eq, board, { { is = "new text", thing = board.things[2], text = "x" } }, "a file has no text")
end

local function by_excalidraw(world, board)
	local folder = world.directory()
	folder.write("a.excalidraw", board.content)
	local ok, said_so = support.run(60, "env", "NODE_ENV=production", world.need("node", "NODE"), support.root .. "/tests/excalidraw_read.js", (world.need("node_modules", "EXCALIDRAW")), folder.path .. "/a.excalidraw")
	assert(ok, said_so)
	return assert(json.read(said_so, 100)).items
end
function CHECKS_OF.excalidraw(world, own, eq)
	local board = own.reader.new()
	local shape = { is = "shape", shape = "diamond", place = place(0, 0, 200, 100), text = "Is it ripe?", color = "#ff0000" }
	local ellipse, stroke, web = { is = "shape", shape = "ellipse", place = place(500, 300, 100, 100) }, { is = "stroke", place = place(0, 0, 0, 0), points = { { x = 5, y = 5 }, { x = 25, y = -5 }, { x = 45, y = 5 } } }, { is = "address", place = place(0, 600, 300, 200), address = "https://example.org/" }
	board = change(world, board, { { is = "new thing", thing = shape }, { is = "new thing", thing = ellipse }, { is = "new thing", thing = stroke }, { is = "new thing", thing = web }, { is = "new thing", thing = card(own, "A text\nof two lines", place(0, 900, 1, 1)) }, { is = "new line", from = shape, to = ellipse, text = "yes" } })
	board = change(world, board, { { is = "new place", thing = board.things[2], place = place(500, 600, 150, 100) }, { is = "new text", thing = board.things[2], text = "Eat" } })
	eq(board.things[1].text .. board.things[1].color .. board.things[2].text .. board.lines[1].text, "Is it ripe?#ff0000Eatyes", "texts")
	eq(#board.things[3].points .. " " .. board.things[3].place.y .. " " .. board.things[4].address, "3 -5 https://example.org/", "the others")
	-- A field that nobody knows, and a color that is written another way, stay.
	board = own.reader.read((board.content:gsub('"version":1', '"of":{"b" : 1.50,"a":[ ]},"version":1')))
	local before = board.content
	board = change(world, board, { { is = "new text", thing = board.things[1], text = "Is it?" } })
	eq(select(2, board.content:gsub('"of":{"b" : 1.50,"a":%[ %]}', "")), select(2, before:gsub('"of":{', "")), "unknown fields")
	-- What Excalidraw has to repair would be another one afterwards.
	local mine, theirs = json.read(board.content, 100).fields.elements.items, by_excalidraw(world, board)
	eq(#theirs, #mine, "it takes all of them")
	for i, one in ipairs(mine) do
		for name, value in pairs(one.fields) do
			local other = theirs[i].fields[name]
			-- The last of these is one of later versions than 0.17.6.
			if name ~= "updated" and name ~= "of" and name ~= "lastCommittedPoint" and name ~= "autoResize" then eq(json.write(other == nil and "none" or other), json.write(value), ("%s of %s"):format(name, one.fields.type)) end
		end
	end
	local without = change(world, board, { { is = "removal", thing = board.things[1] } })
	eq(#without.things .. " " .. #without.lines, "4 0", "its text and its line went along")
	theirs = by_excalidraw(world, without)
	eq(#theirs, 5, "the ellipse with its text, and three")
	for _, one in ipairs(theirs) do if one.fields.type == "ellipse" then eq(#one.fields.boundElements.items, 1, "only its text holds on to it") end end
end
for of, check in pairs(CHECKS_OF) do tests["own_" .. of] = neighbors.each(support, { [of] = IMPLS[of] }, { own = check })["own_" .. of] end

return tests
