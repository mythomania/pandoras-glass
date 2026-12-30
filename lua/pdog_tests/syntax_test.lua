-- How programs are built (lua/documents/syntax.lua): the same tests for each impl.
local neighbors = require("pdog_tests.neighbors")
local support = ...
local syntax = require("documents.syntax")

local LUA = { text = [[
-- A comment.
local count = 1
local function add(a, b)
	if a then return "text" end
	return a + b -- the sum
end
function M.deep(x)
	for i = 1, 3 do add(i, "é") end
	return function() return add(2) end
end
]], wrong = "local a = 1\nlocal b = = 2\n", before = "do\n", after = "end\n", functions = "add M.deep -", counts = "114", inside = "add" }

local IMPLS = {
	our_parser = function(world) return { reader = require("documents.lua_syntax").reader(world.tools, support.load("../annotated_lua/parser.lua")(support.load("../annotated_lua/syntax.lua"))), sample = LUA } end,
}

local CHECKS = {}
function CHECKS.what_is_where(world, own, eq)
	local text = own.sample.text
	local read = world.value(function(told) return own.reader.read(text, told) end)
	eq(#read.problems, 0, "no mistakes")
	eq(read.tree.node_type .. read.tree.from_byte .. "-" .. read.tree.to_byte, "file0-" .. #text, "all of it")
	local names = {}
	for i, one in ipairs(syntax.list_nodes_of_type(read.tree, "function")) do names[i] = one.name or "-" end
	eq(table.concat(names, " "), own.sample.functions, "functions")
	eq(#syntax.list_nodes_of_type(read.tree, "call"), 2, "calls")
	eq(#syntax.list_nodes_of_type(read.tree, "comment"), 2, "comments")
	eq(#syntax.list_nodes_of_type(read.tree, "condition") .. #syntax.list_nodes_of_type(read.tree, "loop") .. #syntax.list_nodes_of_type(read.tree, "result"), own.sample.counts, "conditions, loops and results")
	eq(syntax.list_nodes_of_type(read.tree, "variable")[1].name, "count", "a variable")
	local at = assert(text:find("text", 1, true)) - 1
	local path = syntax.find_path_at_byte(read.tree, at)
	local around = nil
	for _, one in ipairs(path) do if one.node_type == "function" then around = one end end
	eq(around.name, own.sample.inside, "the function around it")
	eq(syntax.is_text(read.tree, at), true, "in a text")
	eq(syntax.is_text(read.tree, assert(text:find("sum", 1, true)) - 1), true, "in a comment")
	eq(syntax.is_text(read.tree, assert(text:find("return", 1, true)) - 1), false, "not in a text")
	-- Bytes, not letters, and each node is in the one around it.
	local texts = syntax.list_nodes_of_type(read.tree, "text")
	eq(text:sub(texts[2].from_byte + 1, texts[2].to_byte), '"é"', "bytes")
	local function look(node)
		local last = node.from_byte
		for _, one in ipairs(node.nodes) do
			assert(one.from_byte >= last and one.to_byte <= node.to_byte, one.called .. " isn't in " .. node.called)
			last = one.from_byte
			look(one)
		end
	end
	look(read.tree)
end
function CHECKS.mistakes(world, own, eq)
	local read = world.value(function(told) return own.reader.read(own.sample.wrong, told) end)
	assert(#read.problems >= 1, "there is a mistake")
	local at = assert(own.sample.wrong:find("= =", 1, true)) - 1
	assert(read.problems[1].from_byte >= at and read.problems[1].from_byte <= at + 2, "it's at " .. read.problems[1].from_byte)
	eq(#read.tree.nodes > 0, own.goes_on or false, "whether it goes on after it")
end
function CHECKS.nothing_and_a_lot(world, own, eq)
	eq(#world.value(function(told) return own.reader.read("", told) end).tree.nodes, 0, "nothing")
	-- A function in Lua can have only 200 variables.
	local many = (own.sample.before or "") .. own.sample.text
	many = (many .. (own.sample.after or "")):rep(300)
	eq(#syntax.list_nodes_of_type(world.value(function(told) return own.reader.read(many, told) end).tree, "function"), 900, "many")
end
return neighbors.each(support, IMPLS, CHECKS)
