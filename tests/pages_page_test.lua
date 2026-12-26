-- Documents in a web page of ours, in real browsers: each in a frame that is as high as what is in it, with all of its text, so that the browser's own search finds it.
-- CHROMIUM and FIREFOX say where the browsers are, if not in PATH.
local M = {}
local support = ...
local documents = require("documents.document")
local fonts = require("pages.fonts")
local framed = require("pages.framed")
local looks = require("ui.looks")
local neighbors = support.made("tests/neighbors.lua")
local pages = require("ui.page")
local samples = support.made("tests/document_samples.lua")(support)
local viewings = require("pages.viewing")

local LOOK = { text = "#202124", faint = "#5f6368", back = "#ffffff", raised = "#f1f3f4", line = "#dadce0", accent = "#1a5fb4", text_px = 16, families = "sans-serif", fixed_families = "monospace", word = "#1e7a34", number = "#9a3a00", comment = "#6b7075", name = "#1a5fb4", added = "#d8f5dd", removed = "#fbe0e0", marked = "#fff2b8" }

local function check(world, kind, eq)
	local bun = support.program("BUN", "bun")
	if not bun then support.skip("there is no bun (BUN says where it is)") end
	local browser = support.program(kind:upper(), kind)
	if not browser then support.skip("there is no " .. kind .. " (" .. kind:upper() .. ")") end
	local place, markdown = world.directory(), samples.FORMATS.markdown(world)
	local texts = { short = "A *short* one.\n", long = support.read(support.root .. "/docs/ui.md") }
	local wanted = {}
	for name, text in pairs(texts) do
		local all = support.fonts("C")
		local viewing = viewings.new({ fonts = fonts.new(all, { system = nil, generic = {}, last = assert(all.face(support.BUNDLED)) }), math_families = {}, look = function() return LOOK end, is_dark = function() return false end, colored = function() return nil end, follow = function() end })
		viewing:show({ is = "document", document = world.value(function(told) return markdown.reader.read({ content = text, format = assert(documents.format(markdown.reader.formats, markdown.format)) }, told) end).value })
		place.write(name .. ".html", (framed.html(viewing:html(), "pressed/")))
		viewing:select_all()
		wanted[name] = viewing:selected():gsub("%s+", "")
	end
	local headers = {}
	for name, value in pairs(framed.headers()) do headers[#headers + 1] = ("%q: %q"):format(name, value) end
	place.write("frame_headers.json", "{" .. table.concat(headers, ", ") .. "}")
	place.write("policy", assert(support.read(support.root .. "/lua/web/server.lua"):match('"Content%-Security%-Policy", "([^"]+)"')))
	local function one(name) return { kind = "document", key = name, document = name, label = name } end
	local page = { title = "Documents", look = looks.sheet({}), top = { { kind = "text", key = "beside", text = "Beside them" } }, main = { kind = "group", key = "all", children = { one("short"), one("long") } } }
	place.write("base.css", pages.BASE)
	place.write("page.css", pages.css(page))
	place.write("page.html", pages.html(page, { language = "en", rtl = false, rows = 1, styles = { "base.css", "page.css" }, scripts = { "document_program.js" }, documents = function(name) return name .. ".html" end }))
	place.write("document_program.js", support.read(support.root .. "/tests/page/document_program.js"))
	local built, problem = support.run(support.LONGEST, support.root .. "/page/build", place.path)
	assert(built, problem)
	local ok, printed = support.run(support.LONGEST, bun, support.root .. "/tests/page/document.mjs", kind, browser, place.path)
	assert(ok, printed)
	local said = {}
	for name, value in printed:gmatch("([%w_]+): ([^\n]*)\n") do said[name] = value end
	local function number(name) return assert(tonumber(said[name]), printed) end
	eq(number("short_shown"), number("short_all"), "as high as what is in it")
	eq(number("short_shown") > 20 and number("short_shown") < 150, true, "which is little: " .. said.short_shown)
	eq(number("long_shown"), 320, "but not higher than 20 heights of the text")
	eq(number("long_size") >= #wanted.long, true, "all of the text is there")
	eq(said.short_text, wanted.short)
	eq(said.taken:match("[^,]*$"), "ffalse", "Ctrl+F stays the browser's")
	if kind == "chromium" then eq(said.found, "true", "which finds what is far below") end
	eq(said.problems or "", "")
	eq(said.asked, "base.css long.html page.css page.html short.html")
end

return neighbors.each(support, { chromium = function() return "chromium" end, firefox = function() return "firefox" end }, { in_a_web_page = check })
