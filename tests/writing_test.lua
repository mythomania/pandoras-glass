-- Help while writing (lua/writing/helper.lua): the same tests for each impl. HUNSPELL, HUNSPELL_DICTIONARY (the file with ".aff"), LUA_LANGUAGE_SERVER and HARPER_LS say where the programs are.
local documents = require("documents.document")
local helpers = require("writing.helper")
local neighbors = require("neighbors")
local support = ...

-- The mistake in `wrong` is at `at`, and one of its fixes makes `right` of it.
local PROSE = { name = "a b.txt", wrong = "Ä 😀 fine line.\nThis is a sentense.\n", at = "sentense", right = "Ä 😀 fine line.\nThis is a sentence.\n", clean = "A fine line.\n" }
local function language_server(world, name, variable, arguments, languages, patience_ms)
	local own = world.directory()
	return { helper = require("writing.lsp").helper({ tools = world.tools, reach = world.program(world.need(name, variable), arguments(own.path), { "HOME=" .. world.home, "LC_ALL=C.UTF-8", "PATH=/nonexistent" }), folder = world.folder(own.path), path = own.path, languages = languages, patience_ms = patience_ms or 30000 }), folder = world.folder(own.path) }
end
local IMPLS = {
	hunspell = function(world)
		local own = world.directory()
		local dictionary = world.need("en_US.aff", "HUNSPELL_DICTIONARY"):gsub("%.aff$", "")
		return { helper = require("writing.hunspell").helper({ tools = world.tools, program = assert(world.commands.open(world.need("hunspell", "HUNSPELL"))), place = world.commands.place(own.path, "write"), dictionary = world.commands.place(dictionary, "read"), words = { "Xqzzy" } }), sample = PROSE }
	end,
	harper = function(world)
		local own = language_server(world, "harper-ls", "HARPER_LS", function() return { "--stdio" } end, { txt = "plaintext", md = "markdown" })
		own.sample = PROSE
		return own
	end,
	lua_language_server = function(world)
		local own = language_server(world, "lua-language-server", "LUA_LANGUAGE_SERVER", function(path) return { "--logpath=" .. world.home .. "/log", "--metapath=" .. world.home .. "/meta" } end, { lua = "lua" }, 8000)
		own.says_only_what_is_wrong = true
		own.sample = { name = "a b.lua", wrong = "local face = \"Ä 😀\" print(face, nowhere)\n", at = "nowhere", clean = "return 1\n" }
		return own
	end,
}
local CHECKS = {}
local function open(world, own, name, content) return world.value(function(told) return own.helper.open({ name = name, content = content }, told) end) end
local function problems_of(world, text)
	local problems
	-- A server can be busy at first.
	for _ = 1, 40 do
		local told = world.ask(text.list_problems)
		if told.is ~= "not now" then
			assert(told.is == "done", told.why)
			problems = told.value
			break
		end
		local is_time = false
		world.tools.wake(function() is_time = true end, world.tools.now_ms() + (told.again_in_ms or 100))
		world.run(function() return is_time end)
	end
	return assert(problems, "it never said what is wrong")
end

function CHECKS.a_mistake_is_found_where_it_is(world, own, eq)
	local sample = own.sample
	local text = open(world, own, sample.name, sample.wrong)
	local problems = problems_of(world, text)
	local found
	for _, one in ipairs(problems) do if sample.wrong:sub(one.from_byte + 1, one.to_byte) == sample.at then found = one end end
	assert(found, "it isn't found")
	assert(found.message ~= "", "it says why")
	if sample.right then
		local right = false
		for _, fix in ipairs(world.value(found.list_fixes)) do
			local content = assert(helpers.apply(sample.wrong, sample.name, fix.changes))
			if content == sample.right then right = content end
		end
		eq(right, sample.right, "one of the fixes is right")
		local better = world.value(function(told) return text.change(right, told) end)
		eq(better.content, right, "the new content")
		for _, one in ipairs(problems_of(world, better)) do assert(better.content:sub(one.from_byte + 1, one.to_byte) ~= sample.at, "it's still there") end
	end
end
function CHECKS.an_old_text_is_not_asked(world, own, eq)
	local text = open(world, own, own.sample.name, own.sample.wrong)
	local new = world.value(function(told) return text.change(own.sample.clean, told) end)
	eq(world.ask(text.list_problems).is, "failed", "the one before")
	eq(world.ask(function(told) return text.change("x", told) end).is, "failed", "it can't be changed again")
	if own.says_only_what_is_wrong then eq(world.ask(new.list_problems).is, "not now", "nobody knows")
	else eq(#problems_of(world, new), 0, "nothing is wrong") end
	world.value(new.close)
	eq(world.ask(new.list_problems).is, "failed", "a closed one")
	world.value(own.helper.close)
	eq(world.ask(function(told) return own.helper.open({ name = "x", content = "" }, told) end).is, "failed", "a closed Helper")
end

function IMPLS.hunspell_watched(world)
	local own = IMPLS.hunspell(world)
	own.helper = require("writing.helper_watched").Helper(own.helper, world.watcher)
	return own
end
local tests = neighbors.each(support, IMPLS, CHECKS)

local function with_world(test)
	return function()
		local world = neighbors.new(support)
		local ok, why = xpcall(function() test(world, support.eq) end, function(e) return type(e) == "table" and e or support.traceback(e) end)
		world.close()
		if not ok then error(why, 0) end
	end
end

tests.a_language_server_knows_where_things_come_from = with_world(function(world, eq)
	local own = IMPLS.lua_language_server(world)
	local other = "local M = {}\n-- Ä 😀\n---Adds two numbers.\nfunction M.add(a, b) return a + b end\nreturn M\n"
	world.value(function(told) return own.folder.add_file({ name = "other.lua", content = other }, told) end)
	local content = "local other = require(\"other\")\nlocal s = \"😀\" .. other.add(1, 2)\nlocal t = other.add(3, 4)\nreturn s .. t .. oth\n"
	local text = open(world, own, "main.lua", content)
	problems_of(world, text)
	local at = assert(content:find("add", 1, true))
	local function eventually(ask)
		local told
		for _ = 1, 50 do
			told = world.ask(ask)
			if told.is == "done" and (type(told.value) == "string" and told.value ~= "" or #told.value > 0) then return told.value end
			local is_time = false
			world.tools.wake(function() is_time = true end, world.tools.now_ms() + 200)
			world.run(function() return is_time end)
		end
		error("nothing came: " .. told.is .. " " .. (told.why or ""))
	end
	local places = eventually(function(told) return text.find_definitions(at, told) end)
	local there
	for _, one in ipairs(places) do if one.name == "other.lua" then there = one end end
	assert(other:sub(there.from_byte + 1, there.to_byte):find("add", 1, true), "where it comes into being")
	local uses = eventually(function(told) return text.find_uses(at, told) end)
	eq(#uses, 3, "uses in both files")
	assert(eventually(function(told) return text.explain(at, told) end):find("Adds two numbers", 1, true), "what there is to say")
	local changes = eventually(function(told) return text.rename({ at_byte = at, new_name = "sum" }, told) end)
	eq(helpers.apply(content, "main.lua", changes), (content:gsub("%.add", ".sum")), "renamed here")
	eq(helpers.apply(other, "other.lua", changes), (other:gsub("%.add", ".sum")), "and there")
	local completions = eventually(function(told) return text.complete(#content - 1, told) end)
	local whole
	for _, one in ipairs(completions) do if one.label == "other" then whole = helpers.apply(content, "main.lua", one.changes) end end
	eq(whole, content:sub(1, -2) .. "er\n", "how the word goes on")
end)

tests.the_words_of_a_document = with_world(function(world, eq)
	local own = IMPLS.hunspell(world)
	eq(open(world, own, "x", "").complete, nil, "it only knows words")
	eq(#problems_of(world, open(world, own, "x", "Xqzzy")), 0, "a word that was said to be right")
	local reader = require("documents.markdown").reader(world.tools)
	local document = world.value(function(told) return reader.read({ content = "# Teh title\n\nA *wro*ld, `sentense` and [@sentense].\n\n- anothr\n", format = reader.formats[1] }, told) end).value
	local found = world.value(function(told) return require("writing.in_documents").list_problems(world.tools, own.helper, document.blocks, told) end)
	local words = {}
	for i, one in ipairs(found) do words[i] = one.passage.block.text:sub(one.passage.from_byte + 1, one.passage.to_byte) end
	eq(table.concat(words, " "), "Teh wrold anothr", "not those in code and citations")
	-- What is wrong is mended in the document itself, and nothing else in it changes.
	local passage = found[3].passage
	local mended = world.value(function(told) return document.change({ { is = "new text", block = passage.block, from_byte = passage.from_byte, to_byte = passage.to_byte, text = "another" } }, told) end).value
	eq(mended.content, (document.content:gsub("anothr", "another")), "only that word")
end)

return tests
