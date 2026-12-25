-- facts_test.lua: what check.facts tells of a file, for each kind of thing that facts.lua lists
local outside = ...
local checker = require("checker")

local SOURCES = {
	["things.lua"] = [[
--: Song = { name = String, tags = Set(String) }
local M = {}
function M.title(song) --: is(song, Song)
	return song.name
end
return M]],
	["main.lua"] = [[
local things = require("things")
--: Row = { songs = List(things.Song), by = Map(Number, things.Song), near = Optional(OneOf(String, Number)) }
local Box = {}
Box.__index = Box
function Box.new() return setmetatable({ n = 1 }, Box) end
local function two(row) --: is(row, Row)
	local song = row.songs[1]
	if song then return things.title(song), 1 end
	return "", 2
end
local shared = nil --: is(shared, Optional(Number))
local late = 1
late = "a" --: is(late, String)
local function set() shared = 2 end
local a, b = two({ songs = {}, by = {}, near = nil })
local text = ("a"):upper()
error(text)]],
}

local failures, tried = 0, 0
local function expect(what, found, wanted)
	tried = tried + 1
	if found ~= wanted then
		failures = failures + 1
		outside.print(("FAIL %s: %s instead of %s"):format(what, tostring(found), tostring(wanted)))
	end
end

local order = {}
local function read(path) return SOURCES[path] end
local config = { provided = outside.names, annotation_names = require("repository").annotation_names,
	module_roots = { { "", "" } }, outside = {} }
local check = checker(config, outside.names, { "main.lua", "things.lua" }, read, true)
check("main.lua")
for index, path in ipairs(check.checked()) do
	order[index] = path .. (check.facts(path) and "" or " without facts")
end
expect("order", table.concat(order, " "), "things.lua main.lua")
expect("errors", #check.errors(), 0)
expect("without has_facts", checker(config, outside.names, { "main.lua" }, read).facts("main.lua"), nil)

local facts = check.facts("main.lua")
local body, ids = facts.chunk.body, {}
for id in pairs(facts.locals) do
	ids[id.name or "self"] = id
end
expect("module", facts.modules[ids.things], "things.lua")
expect("class", facts.class(ids.Box).name .. " " .. facts.class(ids.Box).file, "Box main.lua")
expect("no class", facts.class(ids.two), nil)
local row, song = facts.declared("Row"), check.facts("things.lua").declared("Song")
expect("a declared type", row.name .. " " .. row.file, "Row main.lua")
expect("of another file", song.file, "things.lua")
expect("a list", row.fields.songs.get.shape, "list")
expect("a map", row.fields.by.get.shape, "map")
expect("a set", song.fields.tags.get.shape, "set")
expect("base", #row.fields.near.get.base.members, 2)
expect("stated", facts.stated(ids.row), row)
expect("stated of one that is shared", facts.stated(ids.shared).base.name, "Number")
expect("stated after an assignment", facts.stated(ids.late), nil)
expect("held", #facts.held(ids.late) >= 2, true)
expect("held by a function, too", #facts.held(ids.shared) >= 1, true)

local calls, tables, says, functions = {}, {}, {}, {}
local children = require("syntax").children
local untyped, methods = 0, 0
local function visit(node)
	if node.type == "Call" then
		calls[#calls + 1] = node
	elseif node.type == "Table" then
		tables[#tables + 1] = node
	elseif node.type == "Function" then
		functions[#functions + 1] = node
	elseif node.type == "Index" then
		untyped = untyped + (facts.type(node.object) and 0 or 1)
	elseif node.type == "MethodCall" then
		methods = methods + (facts.called(node) and facts.called(node).kind == "function" and 1 or 0)
	elseif node.type == "Annotation" then
		for _, statement in ipairs(node.statements) do
			says[#says + 1] = facts.says(statement)
			if statement.type == "Assign" then
				expect("a declaration", facts.declaration(statement.targets[1]), row)
			end
		end
	end
	for _, name in ipairs(node.type and children[node.type] or {}) do
		if node[name] then
			visit(node[name])
		end
	end
	for _, one in ipairs(node.type and {} or node) do
		visit(one)
	end
end
visit(body)
expect("says", #says, 3)
-- Those of things.Song in the annotations, which is a type
expect("objects of fields without a type", untyped, 2)
expect("methods that are called", methods, 1)
for _, call in ipairs(calls) do
	local name = call.callee.name
	if name == "two" then
		expect("results", #facts.results(call), 2)
		expect("the second result", facts.results(call)[2].lower[1].name, "Number")
		expect("called", facts.called(call) ~= nil, true)
	end
end
local wanted = 0
for _, one in ipairs(tables) do
	wanted = wanted + (facts.wanted(one) == row and 1 or 0)
end
expect("wanted", wanted, 1)
local known = 0
for _, one in ipairs(functions) do
	known = known + (facts.function_type(one) and facts.function_type(one).kind == "function" and 1 or 0)
end
expect("function types", known, #functions)
outside.print(("%d facts, %d failures"):format(tried, failures))
return failures == 0
