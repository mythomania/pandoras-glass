-- A document on a disk, shown while others write to it (pages.watched_file), with the pictures beside it and colors for its code (pages.code_highlighting).
local CHECKS = {}
local support = ...
local code_highlighting = require("pages.code_highlighting")
local documents = require("documents.document")
local watched_file = require("pages.watched_file")
local fonts = require("pages.fonts")
local neighbors = require("pdog_tests.neighbors")
local samples = require("pdog_tests.document_samples")(support)
local document_view = require("pages.document_view")

local folders = require("folders.folder")
local DOCUMENT_STYLE = { text_color = "#202124", secondary_text_color = "#5f6368", background_color = "#ffffff", raised_background_color = "#f1f3f4", border_color = "#dadce0", accent_color = "#1a5fb4", font_size_px = 16, font_families = "sans-serif", monospace_font_families = "monospace", string_color = "#1e7a34", number_color = "#9a3a00", comment_color = "#6b7075", name_color = "#1a5fb4", insertion_color = "#d8f5dd", deletion_color = "#fbe0e0", comment_highlight_color = "#fff2b8" }

-- get_syntax_tree: of a page's code blocks.
local function create_document_source(document, get_syntax_tree)
	return { discriminator = "document", document = document, document_page_converter = require("pdog.startup.document_page_converter").create_document_page_converter(),
		document_page_options = { get_syntax_tree = get_syntax_tree, get_image_replacement = nil }, get_document_style = function() return DOCUMENT_STYLE end }
end

local function shown(world, name, reading, max_bytes)
	local place = world.directory()
	local own = { write = place.write, folder = world.folder(place.path) }
	own.find = function(wanted) return world.value(function(told) return folders.get_entry_by_name(own.folder, wanted, told) end) end
	own.open = function()
		local all = support.fonts("C")
		own.viewing = document_view.create({ fonts = fonts.create(all, { system_fonts = nil, generic_families = {}, last_resort_face = assert(all.load_face(support.BUNDLED)) }), math_font_families = {}, is_dark = function() return false end, open_link = function() end,
			load_resource = watched_file.create_folder_loader(world.tools, own.folder, 100000), decode_image = nil })
		own.viewing:set_viewport({ width = 500, height = 300, screen_width = 1920, screen_height = 1080, device_pixel_ratio = 1 })
		own.following = watched_file.open({ event_loop = world.tools, folder = own.folder, file_name = name, read = reading, viewed_document = own.viewing, max_bytes = max_bytes or 100000 })
	end
	own.text = function()
		own.viewing:select_all()
		local text = own.viewing:get_selected_text()
		own.viewing:clear_selection()
		return text
	end
	own.till = function(wanted) world.run(function() return own.text() == wanted end, function() return own.text() .. " / " .. tostring(own.following:get_error_message()) end) end
	return own
end

function CHECKS.a_file_that_others_write(world, _, eq)
	local markdown = samples.FORMATS.markdown(world)
	local own = shown(world, "notes.md", watched_file.create_document_reader(markdown.reader, assert(documents.find_format_by_name(markdown.reader.supported_formats, markdown.format)), function(document) return create_document_source(document, function() return nil end) end), 1000)
	own.open()
	world.run(function() return own.following:get_error_message() ~= nil end)
	eq(own.text(), "")
	-- It appears, is written to, and is replaced as many editors do it.
	own.write("notes.md", "# One\n\nfirst\n")
	own.till("One\nfirst")
	eq(own.following:get_error_message(), nil)
	local keys = own.viewing:list_leaf_keys()
	own.write("notes.md", "# Zero\n\nnew\n\n# One\n\nfirst\n")
	own.till("Zero\nnew\nOne\nfirst")
	eq((own.viewing:find_leaf_index(keys[1])), 3, "what was seen is still known")
	own.write(".notes.md.new", "# Two\n")
	local old = own.find("notes.md")
	world.value(function(told) return old.remove(told) end)
	local new = own.find(".notes.md.new")
	world.value(function(told) return new.rename("notes.md", told) end)
	own.till("Two")
	-- What can't be shown any more is still there to be read, and it's said why it isn't newer.
	own.write("notes.md", ("a"):rep(1001))
	world.run(function() return own.following:get_error_message() ~= nil end)
	eq(own.following:get_error_message(), "it's too large to show")
	eq(own.text(), "Two")
	local large = own.find("notes.md")
	world.value(function(told) return large.remove(told) end)
	own.write("notes.md", "three\n")
	own.till("three")
	eq(own.following:get_error_message(), nil)
	-- After :close nothing is read any more.
	own.following:close()
	own.write("notes.md", "four\n")
	local is_later = false
	world.tools.schedule(function() is_later = true end, 300)
	world.run(function() return is_later end)
	eq(own.text(), "three")
end

function CHECKS.a_page_with_pictures_beside_it(world, _, eq)
	local own = shown(world, "page.html", watched_file.create_html_reader(world.tools))
	local inside = world.value(function(told) return own.folder.add_folder("in", told) end)
	world.value(function(told) return inside.add_file({ name = "a b.png", content = "\137PNG inside" }, told) end)
	own.write("look.css", "p { color: #ff0000 }")
	world.value(function(told) return own.folder.add_link({ name = "leads.png", link_target = "look.css" }, told) end)
	own.write("page.html", [[<!doctype html><meta charset=windows-1252><link rel=stylesheet href=look.css><details><summary>More</summary>inside</details><p>caf]] .. "\233" .. [[</p>
<img src="in/a%20b.png?1"><img src="../outside.png"><img src="/etc/hostname"><img src="leads.png"><img src="in/%2e%2e/look.css"><img src="https://example.org/seen.gif"><img src="//example.org/seen.gif">]])
	own.open()
	world.run(function() return own.text():find("^More\ncafé") ~= nil end)
	local function has(text) return function() return require("pages.html").serialize(own.viewing:create_page().root):find(text, 1, true) ~= nil end end
	world.run(has("data:image/png;base64,"))
	world.run(has("color: #ff0000"))
	local source = require("pages.html").serialize(own.viewing:create_page().root)
	local _, count = source:gsub("data:image", "")
	eq(count, 1, "only what lies beside it")
	for _, one in ipairs({ "../outside.png", "/etc/hostname", "leads.png", "in/%2e%2e/look.css", "https://example.org/seen.gif", "//example.org/seen.gif" }) do eq(source:find('src="' .. one .. '"', 1, true) ~= nil, true, one) end
	-- What was unfolded stays so in the next version.
	local summary = own.viewing:get_leaf_layout(own.viewing:list_leaf_keys()[1]).activatables[1]
	own.viewing:activate(summary)
	eq(own.text():find("^More\ninside\ncafé") ~= nil, true)
	own.write("page.html", "<!doctype html><details><summary>More</summary>inside</details><p>tea</p>")
	own.till("More\ninside\ntea")
	own.following:close()
end

function CHECKS.colors_for_code(world, _, eq)
	local markdown = samples.FORMATS.markdown(world)
	local get_syntax_tree
	local own = shown(world, "notes.md", watched_file.create_document_reader(markdown.reader, assert(documents.find_format_by_name(markdown.reader.supported_formats, markdown.format)), function(document)
		return create_document_source(document, function(block) return get_syntax_tree(block) end)
	end))
	local lua = require("documents.lua_syntax").create_reader(world.tools, support.load("../annotated_lua/parser.lua")(support.load("../annotated_lua/syntax.lua")))
	local asked = {}
	get_syntax_tree = code_highlighting.create(function(language)
		asked[#asked + 1] = language
		return language == "lua" and lua or nil
	end, function() own.viewing:reload_styles() end)
	own.write("notes.md", "```lua\nlocal a = 'text' -- why\nlocal function other() return 12 end\n```\n\n```cobol\nMOVE 1\n```\n\n    plain = 1\n")
	own.open()
	world.run(function() return require("pages.html").serialize(own.viewing:create_page().root):find('class="s-comment"', 1, true) ~= nil end)
	local source = require("pages.html").serialize(own.viewing:create_page().root)
	for _, one in ipairs({ [[<span class="s-text">'text'</span>]], [[<span class="s-comment">-- why</span>]], [[<span class="s-name">other</span>]], [[<span class="s-number">12</span>]], ">MOVE 1<", ">plain = 1<" }) do eq(source:find(one, 1, true) ~= nil, true, one .. " in " .. source) end
	for _, one in ipairs(asked) do eq(one == "lua" or one == "cobol", true, one) end
	own.following:close()
end

return neighbors.each(support, { on_disk = function() return {} end }, CHECKS)
