-- What texts are colored by: writing.languages, writing.colorer and, in its locked process, writing.tree_colors with the grammars that ship.
local colorers = require("writing.colorer")
local languages = require("writing.languages")
local locked = require("linux.locked")
local processes = require("locked.process")
local tree_colors = require("writing.tree_colors")
local support = ...
local eq = support.eq

local shipped = languages.shipped(support.root .. "/data/languages", support.root .. "/native/linux-" .. support.architecture .. "/languages", ".so.gz")
local function fail(why) error(why, 0) end
local sockets, _, pair = support.connections(fail)
local idle, other_end = pair()
local start = processes({ start = locked({ c = support.libc, memory = support.memory, architecture = support.architecture, root = support.root, socket = sockets,
	read_file = function(path) return (support.files.read_file(path)) end, now_ms = support.now_ms }), wake = sockets.wake, now_ms = support.now_ms, log = fail })
local colorer = tree_colors({ files = support.files, memory = support.memory, root = support.root, start = start, wake = sockets.wake, now_ms = support.now_ms, languages = function() return shipped end, log = fail })

local T = {}

-- "what:name what:name" of the marks that have one of these names
local function said(marks, text, names)
	local out = {}
	for _, one in ipairs(marks) do
		if names[one.name:match("^[^.]*")] then out[#out + 1] = text:sub(one.from_byte + 1, one.to_byte) .. ":" .. one.name:match("^[^.]*") end
	end
	return table.concat(out, " ")
end

local function answer(colored, text)
	local got
	colored.ask(0, #text, function(marks) got = marks end)
	local give_up = support.now_ms() + 20000
	while not got do
		assert(other_end.fd and support.now_ms() < give_up, "nothing happens")
		idle:recv(16, 50)
	end
	return got
end

-- Waits for them: a language that the text only names is there after the others.
local function comes_to(colored, text, names, wanted)
	local got
	colored.ask(0, #text, function(marks) got = said(marks, text, names) end)
	local give_up = support.now_ms() + 20000
	while got ~= wanted and support.now_ms() < give_up do idle:recv(16, 50) end
	eq(got, wanted)
end

function T.which_language_a_text_is_in()
	local function name(...)
		local one = languages.of(shipped, ...)
		return one and one.name
	end
	eq(name("a.lua", ""), "lua")
	eq(name("/x/types.d.ts", ""), "typescript")
	eq(name("PKGBUILD", ""), "bash")
	eq(name("run", "#!/usr/bin/env -S python3.12 -u\n"), "python")
	eq(name("notes", "a text"), nil)
	eq(languages.called(shipped, "JS").name, "javascript")
	local template, around = languages.of(shipped, "page.html.j2", "")
	eq(template.name .. " " .. around.name, "jinja2 html")
end

function T.marks_move_with_what_is_typed()
	local marks = { { from_byte = 0, to_byte = 5, name = "keyword" }, { from_byte = 6, to_byte = 9, name = "variable" } }
	local function after(...)
		local out = {}
		for i, one in ipairs(colorers.moved(marks, { ... })) do out[i] = one.from_byte .. "-" .. one.to_byte end
		return table.concat(out, " ")
	end
	eq(after({ at = 2, removed = 0, added = "xy" }), "0-7 8-11")
	eq(after({ at = 5, removed = 0, added = "s" }), "0-6 7-10")
	eq(after({ at = 5, removed = 0, added = " " }), "0-5 7-10")
	eq(after({ at = 4, removed = 3, added = "" }), "0-4 4-6")
	eq(after({ at = 0, removed = 6, added = "" }, { at = 0, removed = 0, added = "( " }), "2-5")
end

function T.each_language_has_its_colors()
	for _, language in ipairs(shipped) do
		-- Not every grammar is in the repository (.gitignore).
		if not language.is_hidden and support.files.kind(language.grammar.file) then
			local colored = assert(colorer.open(language.name, function() return "x" end), language.name)
			answer(colored, "x")
			colored.close()
		end
	end
end

function T.a_language_within_another()
	local text = "A *b*\n\n```lua\nlocal function now() return os.time() end\n```\n"
	local colored = assert(colorer.open("markdown", function() return text end))
	comes_to(colored, text, { keyword = true }, "local:keyword function:keyword return:keyword end:keyword")
	colored.close()
	text = "{% if a %}<p class='b'>{{ c }}</p>{% endif %}"
	colored = assert(colorer.open("jinja2", function() return text end, "html"))
	comes_to(colored, text, { keyword = true, tag = true, string = true }, "if:keyword p:tag b:string p:tag endif:keyword")
	colored.close()
end

function T.what_is_typed_is_colored_anew()
	local text = "local a = 1"
	local colored = assert(colorer.open("lua", function() return text end))
	local names = { keyword = true, comment = true, number = true }
	eq(said(answer(colored, text), text, names), "local:keyword 1:number")
	colored.change({ { at = 0, removed = 0, added = "-- " } })
	text = "-- " .. text
	eq(said(answer(colored, text), text, names), text .. ":comment")
	colored.change({ { at = 0, removed = 3, added = "" }, { at = 10, removed = 1, added = "23" } })
	text = "local a = 23"
	eq(said(answer(colored, text), text, names), "local:keyword 23:number")
	colored.close()
end

return T
