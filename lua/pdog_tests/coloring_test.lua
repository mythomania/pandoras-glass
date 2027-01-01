-- What texts are colored by: writing.languages, writing.syntax_highlighter and, in its locked process, writing.tree_sitter_highlighter with the grammars that ship.
local colorers = require("writing.syntax_highlighter")
local languages = require("writing.languages")
local tree_sitter_highlighter = require("writing.tree_sitter_highlighter")
local support = ...
local eq = support.eq

local shipped = languages.list_built_in_languages(support.root .. "/data/languages", support.root .. "/native/linux-" .. support.architecture .. "/languages", ".so.gz")
local function fail(why) error(why, 0) end
local sockets, _, pair = support.connections(fail)
local idle, other_end = pair()
local start = support.locked(sockets, fail)
local colorer = tree_sitter_highlighter.create_tree_sitter_highlighter({ files = support.files, memory = support.memory, root = support.root, start = start, schedule = sockets.schedule, now_ms = support.now_ms, list_languages = function() return shipped end, log = fail })

local T = {}

-- "what:name what:name" of the marks that have one of these names
local function said(marks, text, names)
	local out = {}
	for _, one in ipairs(marks) do
		if names[one.highlight_name:match("^[^.]*")] then out[#out + 1] = text:sub(one.start_byte + 1, one.end_byte) .. ":" .. one.highlight_name:match("^[^.]*") end
	end
	return table.concat(out, " ")
end

local function answer(colored, text)
	local got
	colored.request_highlights(0, #text, function(marks) got = marks end)
	local give_up = support.now_ms() + 20000
	while not got do
		assert(other_end.fd and support.now_ms() < give_up, "nothing happens")
		idle:receive(16, 50)
	end
	return got
end

-- Waits for them: a language that the text only names is there after the others.
local function comes_to(colored, text, names, wanted)
	local got
	colored.request_highlights(0, #text, function(marks) got = said(marks, text, names) end)
	local give_up = support.now_ms() + 20000
	while got ~= wanted and support.now_ms() < give_up do idle:receive(16, 50) end
	eq(got, wanted)
end

function T.which_language_a_text_is_in()
	local function name(...)
		local one = languages.find_language_by_file(shipped, ...)
		return one and one.name
	end
	eq(name("/x/types.d.ts", ""), "typescript")
	eq(name("run", "#!/usr/bin/env -S python3.12 -u\n"), "python")
	local template, around = languages.find_language_by_file(shipped, "page.html.j2", "")
	eq(template.name .. " " .. around.name, "jinja2 html")
end

function T.marks_move_with_what_is_typed()
	local marks = { { start_byte = 0, end_byte = 5, highlight_name = "keyword" }, { start_byte = 6, end_byte = 9, highlight_name = "variable" } }
	local function after(...)
		local out = {}
		for i, one in ipairs(colorers.move_ranges_by_edits(marks, { ... })) do out[i] = one.start_byte .. "-" .. one.end_byte end
		return table.concat(out, " ")
	end
	eq(after({ start_byte = 2, removed_byte_count = 0, added_text = "xy" }), "0-7 8-11")
	eq(after({ start_byte = 5, removed_byte_count = 0, added_text = "s" }), "0-6 7-10")
	eq(after({ start_byte = 5, removed_byte_count = 0, added_text = " " }), "0-5 7-10")
	eq(after({ start_byte = 4, removed_byte_count = 3, added_text = "" }), "0-4 4-6")
	eq(after({ start_byte = 0, removed_byte_count = 6, added_text = "" }, { start_byte = 0, removed_byte_count = 0, added_text = "( " }), "2-5")
end

function T.each_language_has_its_colors()
	for _, language in ipairs(shipped) do
		-- Not every grammar is in the repository (.gitignore).
		if not language.is_hidden and support.files.find_file_type(language.grammar.library_path) then
			local colored = assert(colorer.open_session(language.name, function() return "x" end), language.name)
			answer(colored, "x")
			colored.close()
		end
	end
end

function T.a_language_within_another()
	local text = "A *b*\n\n```lua\nlocal function now() return os.time() end\n```\n"
	local colored = assert(colorer.open_session("markdown", function() return text end))
	comes_to(colored, text, { keyword = true }, "local:keyword function:keyword return:keyword end:keyword")
	colored.close()
	text = "{% if a %}<p class='b'>{{ c }}</p>{% endif %}"
	colored = assert(colorer.open_session("jinja2", function() return text end, "html"))
	comes_to(colored, text, { keyword = true, tag = true, string = true }, "if:keyword p:tag b:string p:tag endif:keyword")
	colored.close()
end

function T.what_is_typed_is_colored_anew()
	local text = "local a = 1"
	local colored = assert(colorer.open_session("lua", function() return text end))
	local names = { keyword = true, comment = true, number = true }
	eq(said(answer(colored, text), text, names), "local:keyword 1:number")
	colored.apply_edits({ { start_byte = 0, removed_byte_count = 0, added_text = "-- " } })
	text = "-- " .. text
	eq(said(answer(colored, text), text, names), text .. ":comment")
	colored.apply_edits({ { start_byte = 0, removed_byte_count = 3, added_text = "" }, { start_byte = 10, removed_byte_count = 1, added_text = "23" } })
	text = "local a = 23"
	eq(said(answer(colored, text), text, names), "local:keyword 23:number")
	colored.close()
end

return T
