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
	our_parser = function(world) return { reader = require("documents.lua_syntax").create_reader(world.tools, support.load("../annotated_lua/parser.lua")(support.load("../annotated_lua/syntax.lua"))), sample = LUA } end,
}

local CHECKS = {}
function CHECKS.what_is_where(world, own, eq)
	local text = own.sample.text
	local read = world.value(function(told) return own.reader.parse(text, told) end)
	eq(#read.syntax_errors, 0, "no mistakes")
	eq(read.root_node.node_type .. read.root_node.start_byte .. "-" .. read.root_node.end_byte, "file0-" .. #text, "all of it")
	local names = {}
	for i, one in ipairs(syntax.list_nodes_of_type(read.root_node, "function")) do names[i] = one.name or "-" end
	eq(table.concat(names, " "), own.sample.functions, "functions")
	eq(#syntax.list_nodes_of_type(read.root_node, "call"), 2, "calls")
	eq(#syntax.list_nodes_of_type(read.root_node, "comment"), 2, "comments")
	eq(#syntax.list_nodes_of_type(read.root_node, "condition") .. #syntax.list_nodes_of_type(read.root_node, "loop") .. #syntax.list_nodes_of_type(read.root_node, "result"), own.sample.counts, "conditions, loops and results")
	eq(syntax.list_nodes_of_type(read.root_node, "variable")[1].name, "count", "a variable")
	local at = assert(text:find("text", 1, true)) - 1
	local path = syntax.find_path_at_byte(read.root_node, at)
	local around = nil
	for _, one in ipairs(path) do if one.node_type == "function" then around = one end end
	eq(around.name, own.sample.inside, "the function around it")
	eq(syntax.is_in_text_or_comment(read.root_node, at), true, "in a text")
	eq(syntax.is_in_text_or_comment(read.root_node, assert(text:find("sum", 1, true)) - 1), true, "in a comment")
	eq(syntax.is_in_text_or_comment(read.root_node, assert(text:find("return", 1, true)) - 1), false, "not in a text")
	-- Bytes, not letters, and each node is in the one around it.
	local texts = syntax.list_nodes_of_type(read.root_node, "text")
	eq(text:sub(texts[2].start_byte + 1, texts[2].end_byte), '"é"', "bytes")
	local function look(node)
		local last = node.start_byte
		for _, one in ipairs(node.child_nodes) do
			assert(one.start_byte >= last and one.end_byte <= node.end_byte, one.grammar_name .. " isn't in " .. node.grammar_name)
			last = one.start_byte
			look(one)
		end
	end
	look(read.root_node)
end
function CHECKS.mistakes(world, own, eq)
	local read = world.value(function(told) return own.reader.parse(own.sample.wrong, told) end)
	assert(#read.syntax_errors >= 1, "there is a mistake")
	local at = assert(own.sample.wrong:find("= =", 1, true)) - 1
	assert(read.syntax_errors[1].start_byte >= at and read.syntax_errors[1].start_byte <= at + 2, "it's at " .. read.syntax_errors[1].start_byte)
	eq(#read.root_node.child_nodes > 0, own.goes_on or false, "whether it goes on after it")
end
function CHECKS.nothing_and_a_lot(world, own, eq)
	eq(#world.value(function(told) return own.reader.parse("", told) end).root_node.child_nodes, 0, "nothing")
	-- A function in Lua can have only 200 variables.
	local many = (own.sample.before or "") .. own.sample.text
	many = (many .. (own.sample.after or "")):rep(300)
	eq(#syntax.list_nodes_of_type(world.value(function(told) return own.reader.parse(many, told) end).root_node, "function"), 900, "many")
end
return neighbors.each(support, IMPLS, CHECKS)
