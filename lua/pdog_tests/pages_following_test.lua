-- A document on a disk, shown while others write to it (pages.watched_file), with the pictures beside it and colors for its code (pages.code_highlighting).
local CHECKS = {}
local support = ...
local coloring = require("pages.code_highlighting")
local documents = require("documents.document")
local following = require("pages.watched_file")
local fonts = require("pages.fonts")
local neighbors = require("pdog_tests.neighbors")
local samples = require("pdog_tests.document_samples")(support)
local viewings = require("pages.document_view")

local folders = require("folders.folder")
local LOOK = { text = "#202124", faint = "#5f6368", background_color = "#ffffff", raised = "#f1f3f4", line = "#dadce0", accent = "#1a5fb4", text_px = 16, families = "sans-serif", fixed_families = "monospace", word = "#1e7a34", number = "#9a3a00", comment = "#6b7075", name = "#1a5fb4", added = "#d8f5dd", removed = "#fbe0e0", comment_highlight_color = "#fff2b8" }

local function shown(world, name, reading, most_bytes)
	local place = world.directory()
	local own = { write = place.write, folder = world.folder(place.path), colored = nil }
	own.find = function(wanted) return world.value(function(told) return folders.get_entry_by_name(own.folder, wanted, told) end) end
	own.open = function()
		local all = support.fonts("C")
		own.viewing = viewings.new({ fonts = fonts.new(all, { system = nil, generic = {}, last = assert(all.load_face(support.BUNDLED)) }), math_families = {}, get_document_style = function() return LOOK end, is_dark = function() return false end, follow = function() end,
			load = following.create_folder_loader(world.tools, own.folder, 100000), picture = nil, colored = function(block) return own.colored and own.colored(block) end })
		own.viewing:fit(500, 300, 1920, 1080, 1)
		own.following = following.new({ tools = world.tools, folder = own.folder, name = name, read = reading, viewing = own.viewing, most_bytes = most_bytes or 100000 })
	end
	own.text = function()
		own.viewing:select_all()
		local text = own.viewing:selected()
		own.viewing:unselect()
		return text
	end
	own.till = function(wanted) world.run(function() return own.text() == wanted end, function() return own.text() .. " / " .. tostring(own.following:trouble()) end) end
	return own
end

function CHECKS.a_file_that_others_write(world, _, eq)
	local markdown = samples.FORMATS.markdown(world)
	local own = shown(world, "notes.md", following.document(markdown.reader, assert(documents.find_format_by_name(markdown.reader.supported_formats, markdown.format))), 1000)
	own.open()
	world.run(function() return own.following:trouble() ~= nil end)
	eq(own.text(), "")
	-- It appears, is written to, and is replaced as many editors do it.
	own.write("notes.md", "# One\n\nfirst\n")
	own.till("One\nfirst")
	eq(own.following:trouble(), nil)
	local keys = own.viewing:keys()
	own.write("notes.md", "# Zero\n\nnew\n\n# One\n\nfirst\n")
	own.till("Zero\nnew\nOne\nfirst")
	eq((own.viewing:index_of(keys[1])), 3, "what was seen is still known")
	own.write(".notes.md.new", "# Two\n")
	local old = own.find("notes.md")
	world.value(function(told) return old.remove(told) end)
	local new = own.find(".notes.md.new")
	world.value(function(told) return new.rename("notes.md", told) end)
	own.till("Two")
	-- What can't be shown any more is still there to be read, and it's said why it isn't newer.
	own.write("notes.md", ("a"):rep(1001))
	world.run(function() return own.following:trouble() ~= nil end)
	eq(own.following:trouble(), "it's too large to show")
	eq(own.text(), "Two")
	local large = own.find("notes.md")
	world.value(function(told) return large.remove(told) end)
	own.write("notes.md", "three\n")
	own.till("three")
	eq(own.following:trouble(), nil)
	-- After :close nothing is read any more.
	own.following:close()
	own.write("notes.md", "four\n")
	local is_later = false
	world.tools.schedule(function() is_later = true end, 300)
	world.run(function() return is_later end)
	eq(own.text(), "three")
end

function CHECKS.a_page_with_pictures_beside_it(world, _, eq)
	local own = shown(world, "page.html", following.html(world.tools))
	local inside = world.value(function(told) return own.folder.add_folder("in", told) end)
	world.value(function(told) return inside.add_file({ name = "a b.png", content = "\137PNG inside" }, told) end)
	own.write("look.css", "p { color: #ff0000 }")
	world.value(function(told) return own.folder.add_link({ name = "leads.png", link_target = "look.css" }, told) end)
	own.write("page.html", [[<!doctype html><meta charset=windows-1252><link rel=stylesheet href=look.css><details><summary>More</summary>inside</details><p>caf]] .. "\233" .. [[</p>
<img src="in/a%20b.png?1"><img src="../outside.png"><img src="/etc/hostname"><img src="leads.png"><img src="in/%2e%2e/look.css"><img src="https://example.org/seen.gif"><img src="//example.org/seen.gif">]])
	own.open()
	world.run(function() return own.text():find("^More\ncafé") ~= nil end)
	local function has(text) return function() return require("pages.html").serialize(own.viewing:html().root):find(text, 1, true) ~= nil end end
	world.run(has("data:image/png;base64,"))
	world.run(has("color: #ff0000"))
	local source = require("pages.html").serialize(own.viewing:html().root)
	local _, count = source:gsub("data:image", "")
	eq(count, 1, "only what lies beside it")
	for _, one in ipairs({ "../outside.png", "/etc/hostname", "leads.png", "in/%2e%2e/look.css", "https://example.org/seen.gif", "//example.org/seen.gif" }) do eq(source:find('src="' .. one .. '"', 1, true) ~= nil, true, one) end
	-- What was unfolded stays so in the next version.
	local lead = own.viewing:get_block_layout(own.viewing:keys()[1]).leads[1]
	own.viewing:press(lead)
	eq(own.text():find("^More\ninside\ncafé") ~= nil, true)
	own.write("page.html", "<!doctype html><details><summary>More</summary>inside</details><p>tea</p>")
	own.till("More\ninside\ntea")
	own.following:close()
end

function CHECKS.colors_for_code(world, _, eq)
	local markdown = samples.FORMATS.markdown(world)
	local own = shown(world, "notes.md", following.document(markdown.reader, assert(documents.find_format_by_name(markdown.reader.supported_formats, markdown.format))))
	local lua = require("documents.lua_syntax").create_reader(world.tools, support.load("../annotated_lua/parser.lua")(support.load("../annotated_lua/syntax.lua")))
	local asked = {}
	own.colored = coloring.new(function(language)
		asked[#asked + 1] = language
		return language == "lua" and lua or nil
	end, function() own.viewing:restyle() end)
	own.write("notes.md", "```lua\nlocal a = 'text' -- why\nlocal function other() return 12 end\n```\n\n```cobol\nMOVE 1\n```\n\n    plain = 1\n")
	own.open()
	world.run(function() return require("pages.html").serialize(own.viewing:html().root):find('class="s-comment"', 1, true) ~= nil end)
	local source = require("pages.html").serialize(own.viewing:html().root)
	for _, one in ipairs({ [[<span class="s-text">'text'</span>]], [[<span class="s-comment">-- why</span>]], [[<span class="s-name">other</span>]], [[<span class="s-number">12</span>]], ">MOVE 1<", ">plain = 1<" }) do eq(source:find(one, 1, true) ~= nil, true, one .. " in " .. source) end
	for _, one in ipairs(asked) do eq(one == "lua" or one == "cobol", true, one) end
	own.following:close()
end

return neighbors.each(support, { on_disk = function() return {} end }, CHECKS)
