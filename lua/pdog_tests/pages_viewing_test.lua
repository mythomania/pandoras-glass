-- What is shown of a document in a window (lua/pages/document_view.lua, window.lua), used as a person does, without a window: the same tests for a Document and for a page of HTML that say the same.
local borrowing = require("pages.engine_element")
local documents = require("documents.document")
local fonts = require("pages.fonts")
local keeping = require("ui.persistent_state")
local neighbors = require("pdog_tests.neighbors")
local persons = require("ui.user_preferences")
local trials = require("ui.test_window")
local viewings = require("pages.document_view")
local parts = require("pages.document_element")
local support = ...

local samples = require("pdog_tests.document_samples")(support)

local MARKDOWN = [[
# Winter storage

Bulbs keep **longest** in dry sand, see [the table](#how-long) or [a page](https://example.org/bulbs) and [a script](javascript:alert(1)).

- dahlia
- *begonia*, which is a long name for a plant that does not want to stand in a cold room for the whole of the winter, nor in the light

```lua
local days = 40 -- at least
```

## How long

| Plant | Days |
|---|---|
| Dahlia | 120 |
| Begonia | 90 |

> Quoted by nobody.

![A drawing of bulbs](bulbs.png)

Last words: שלום עולם and more.[^1]

[^1]: The note says dahlia, too.
]]
local HTML = [[<!doctype html><title>x</title><h1>Winter storage</h1>
<p>Bulbs keep <strong>longest</strong> in dry sand, see <a href="#how-long">the table</a> or <a href="https://example.org/bulbs">a page</a> and <a href="java&#9;script:alert(1)">a script</a>.</p>
<ul><li>dahlia</li><li><em>begonia</em>, which is a long name for a plant that does not want to stand in a cold room for the whole of the winter, nor in the light</li></ul>
<pre><code>local days = 40 -- at least
</code></pre><h2 id="how-long">How long</h2>
<table><tr><th>Plant</th><th>Days</th></tr><tr><td>Dahlia</td><td>120</td></tr><tr><td>Begonia</td><td>90</td></tr></table>
<blockquote><p>Quoted by nobody.</p></blockquote>
<p><img src="bulbs.png" alt="A drawing of bulbs"></p>
<p>Last words: שלום עולם and more.<sup><a href="#n1">1</a></sup></p><ol><li id="n1">The note says dahlia, too. <a href="#x">↩</a></li></ol>
<script>document.title = "ran"</script><img src="https://example.org/seen.gif">]]

local LOOK = { text = "#202124", faint = "#5f6368", background_color = "#ffffff", raised = "#f1f3f4", line = "#dadce0", accent = "#1a5fb4", text_px = 16, families = "sans-serif", fixed_families = "monospace", word = "#1e7a34", number = "#9a3a00", comment = "#6b7075", name = "#1a5fb4", added = "#d8f5dd",
	removed = "#fbe0e0", comment_highlight_color = "#fff2b8" }

local KINDS = {
	page = function(_, text) return { discriminator = "page", html = text or HTML } end,
	document = function(world, text)
		local own = samples.FORMATS.markdown(world)
		return { discriminator = "document", document = world.value(function(told) return own.reader.read_document({ content = text or MARKDOWN, format = assert(documents.find_format_by_name(own.reader.supported_formats, own.format)) }, told) end).value }
	end,
}

local function shown(world, source, options)
	options = options or {}
	local all = support.fonts("C")
	local bundled = assert(all.face(support.BUNDLED))
	local own = fonts.new(all, { system = nil, generic = {}, last = bundled })
	local followed, clock, kept = {}, { now = 0 }, options.kept or keeping.new(nil)
	local viewing = viewings.new({ fonts = own, math_families = {}, get_document_style = function() return LOOK end, is_dark = function() return options.is_dark or false end, load = options.load, picture = options.picture, colored = function() return nil end, follow = function(address) followed[#followed + 1] = address end })
	viewing:set_source(source)
	local screen = function() return { w = 1920, h = 1080, density = 1 } end
	local borrowed = options.engine and borrowing.new(viewing, { engine = options.engine, when = options.when, load = nil, runs_scripts = false, name = function() return "Bulbs" end, screen = screen, is_dark = function() return false end, text_px = 16, follow = function() end }) or nil
	local part = parts.new(viewing, { borrowed = borrowed, name = function() return "Bulbs" end, ui_state = kept, scroll_position_key = "bulbs", ring = 0xFF1A5FB4, screen = screen })
	local trial = trials.new({ person = persons.new(all.list({ bundled }), 1, false), glyphs = support.glyphs(), memory = support.memory, kept = kept, w = options.w or 500, h = options.h or 300, clock = clock,
		root = function() return part:element("document", false) end })
	return { borrowed = borrowed, viewing = viewing, part = part, trial = trial, followed = followed, kept = kept, world = world }
end

local function pixels(own)
	local out, surface = {}, own.trial.surface
	for i = 0, surface.width * surface.height - 1 do out[i + 1] = surface.pixels:get(math.floor(i / surface.width) * surface.stride + i % surface.width) end
	return out
end
local function differing(a, b)
	local count = 0
	for i, one in ipairs(a) do if one ~= b[i] then count = count + 1 end end
	return count
end

local CHECKS = {}

function CHECKS.what_there_is(world, source, eq)
	local own = shown(world, source, { h = 3000 })
	own.trial:need("heading", "Winter storage")
	own.trial:need("listitem", "dahlia")
	own.trial:need("cell", "120")
	own.trial:need("columnheader", "Plant")
	own.trial:need("blockquote", "Quoted by nobody.")
	own.trial:need("link", "a page")
	eq(own.viewing:missing(), nil, "nothing is missing")
	local wanted = {}
	for i, one in ipairs(own.viewing:unloaded()) do wanted[i] = one.what .. " " .. one.address end
	eq(table.concat(wanted, "\n"), source.discriminator == "page" and "picture bulbs.png\npicture https://example.org/seen.gif" or "picture bulbs.png", "not loaded")
end

function CHECKS.links(world, source, eq)
	local own = shown(world, source, { h = 3000 })
	own.trial:press("link", "a page")
	own.trial:press("link", "a script")
	eq(table.concat(own.followed, " "), "https://example.org/bulbs", "only addresses that lead somewhere")
	-- By keyboard, in their order, and within the document.
	own = shown(world, source, { h = 120 })
	for _ = 1, 3 do own.trial:key("tab") end
	own.trial:key("enter")
	eq(table.concat(own.followed, " "), "https://example.org/bulbs", "by keyboard")
	own.trial:key("tab", "shift")
	own.trial:key("enter")
	local heading = own.trial:need("heading", "How long")
	eq(heading.sy > -1 and heading.sy < 60, true, "it is at the top: " .. heading.sy)
end

function CHECKS.selecting(world, source, eq)
	local own = shown(world, source, { h = 3000 })
	local first, last = own.trial:need("heading", "Winter storage"), own.trial:need("blockquote", "Quoted by nobody.")
	own.trial:drag(first.sx + 1, first.sy + first.h - 6, last.sx + 499, last.sy + last.h - 3)
	own.trial:key("c", "ctrl")
	eq(own.trial.copied.clipboard:gsub("%s*\n", "\n"), "Winter storage\nBulbs keep longest in dry sand, see the table or a page and a script.\ndahlia\nbegonia, which is a long name for a plant that does not want to stand in a cold room for the whole of the winter, nor in the light\nlocal days = 40 -- at least\nHow long\nPlant\tDays\nDahlia\t120\nBegonia\t90\nQuoted by nobody.", "copied")
	own.trial:double("listitem", "dahlia")
	eq(#own.viewing:selected() > 0, true, "a word: " .. own.viewing:selected())
	own.trial:key("escape")
	eq(own.viewing:selected(), "", "nothing")
	own.trial:key("a", "ctrl")
	local all = own.viewing:selected()
	eq(all:find("Winter storage", 1, true) == 1 and all:find("too.", 1, true) ~= nil, true, "all")
	-- From one line to the next by keyboard.
	own.viewing:select({ text = 1, byte = 0 }, { text = 1, byte = 0 })
	for _ = 1, 6 do own.trial:key("right", "shift") end
	eq(own.viewing:selected(), "Winter", "letters")
	own.trial:key("end", "shift")
	eq(own.viewing:selected(), "Winter storage", "to the end of the line")
	own.trial:key("down", "shift")
	eq(own.viewing:selected():find("^Winter storage\nBulbs keep") ~= nil, true, "a line further: " .. own.viewing:selected())
end

-- Beyond the edge it scrolls on, and what isn't seen any more is copied, too.
function CHECKS.selecting_beyond_the_edge(world, source, eq)
	local own = shown(world, source, { h = 150 })
	local how = { device = "mouse", shift = false, ctrl = false, time = 0 }
	own.trial.input:down(30, 60, "left", how)
	own.trial.input:move(60, 100)
	own.trial.input:move(200, 230)
	for _ = 1, 200 do own.trial:wait(40) end
	own.trial.input:up(200, 230)
	own.trial:settle()
	eq(own.viewing:selected():find("120", 1, true) ~= nil and own.viewing:selected():find("begonia", 1, true) ~= nil, true, "selected: " .. own.viewing:selected())
	eq(own.trial:find("heading", "Winter storage"), nil, "the beginning is out of sight")
end

function CHECKS.searching(world, source, eq)
	local own = shown(world, source, { h = 150 })
	local function count(wanted, ignores_case)
		own.viewing:find(wanted, ignores_case)
		while not own.viewing:find_more() do end
		return (own.viewing:found_now())
	end
	eq(count("DAHLIA", true), 3, "found")
	eq(count("DAHLIA", false), 0, "with capitals")
	count("dahlia", true)
	local seen = {}
	for i = 1, 4 do
		own.part.searched.move_by_matches(1)
		own.trial:settle()
		seen[i] = own.viewing:selected()
	end
	eq(table.concat(seen, " "), "dahlia Dahlia dahlia dahlia", "one after the other, and again from the first")
	own.part.searched.move_by_matches(-1)
	own.trial:settle()
	local found = false
	local function look(node)
		if node.sy > -20 and node.sy < 150 and node.el.is and (node.el.is.name or ""):find("The note says", 1, true) then found = true end
		for _, one in ipairs(node.nodes) do look(one) end
	end
	look(own.trial.ui.root)
	eq(found, true, "it is in sight")
end

function CHECKS.staying(world, source, eq)
	local own = shown(world, source, { h = 150 })
	own.part:scroll_to_element_id("how-long")
	own.trial:settle()
	own.trial:wheel(50, 50, 7)
	local before = own.trial:need("cell", "120")
	local y = before.sy
	own.viewing:select(own.viewing:point(own.viewing:key_with(1), 0, 0), { text = 2, byte = 5 })
	local selected = own.viewing:selected()
	local text = source.discriminator == "page" and HTML:gsub("<li>dahlia</li>", "<li>dahlia</li><li>tulip</li><li>crocus<p>and<p>more</li>") or MARKDOWN:gsub("%- dahlia\n", "- dahlia\n- tulip\n- crocus\n")
	own.viewing:set_source(KINDS[source.discriminator](world, text))
	own.trial:settle()
	local now = own.trial:need("cell", "120")
	eq(math.abs(now.sy - y) < 1.01, true, ("it stays where it was: %s, %s"):format(y, now.sy))
	eq(own.viewing:selected(), selected, "and so does what is selected")
	-- What was read is itself changed: what follows is where it was, more or less.
	text = text:gsub("Begonia", "Begonias"):gsub("How long", "How many")
	own.viewing:set_source(KINDS[source.discriminator](world, text))
	own.trial:settle()
	now = own.trial:need("cell", "120")
	eq(math.abs(now.sy - y) < 60, true, ("still near: %s, %s"):format(y, now.sy))
end

-- Started again, everything is drawn as it was; another width breaks the lines anew and keeps the place.
function CHECKS.sizes(world, source, eq)
	local own = shown(world, source, { h = 200, w = 500 })
	own.part:scroll_to_element_id("how-long")
	own.trial:settle()
	local before = pixels(own)
	own.trial.ui:resize(300, 200, 1)
	own.trial:settle()
	eq(own.trial:need("heading", "How long").sy < 40, true, "still there")
	own.trial.ui:resize(500, 200, 1)
	own.trial:settle()
	eq(differing(before, pixels(own)), 0, "as before")
	local again = shown(world, source, { h = 200, w = 500, kept = keeping.new(own.kept:create_snapshot()) })
	eq(differing(before, pixels(again)), 0, "as before, after a restart")
end

-- What a web page gets: the same, without anything that could ask for more, and with what was loaded in it.
function CHECKS.as_a_web_page(world, source, eq)
	local PNG = "\137PNG\r\n\26\n and so on"
	local own = shown(world, source, { load = function(wanted, told)
		if wanted.address == "bulbs.png" then world.tools.schedule(function() told({ discriminator = "done", value = PNG }) end, 1) else world.tools.schedule(function() told({ discriminator = "failed", why = "no" }) end, 1) end
		return { stop = function() end }
	end })
	own.viewing:html()
	local version, done = own.viewing.version, false
	world.tools.schedule(function() done = true end, 20)
	world.run(function() return done end)
	local text, links = require("pages.sandboxed_iframe").html(own.viewing:html(), "/shown/abc/")
	eq(text:find("data:image/png;base64,iVBORw0KGgoaCiBhbmQgc28gb24=", 1, true) ~= nil or text:find("data:image/png;base64,", 1, true) ~= nil, true, "the picture is in it")
	eq(text:find("document.title", 1, true), nil, "no script")
	eq(text:find('href="javascript', 1, true), nil, "nor in an address")
	eq(links[1], "https://example.org/bulbs", "a link")
	eq(text:find("https://example.org/bulbs", 1, true), nil, "which isn't in the text")
	eq(text:find("Winter storage</h1>", 1, true) ~= nil, true, "the text is there")
end

-- A picture has the size that the page says. If it can't be loaded, its alternative text is shown in full, whatever that size is.
function CHECKS.sized_pictures(world, source, eq)
	local text = 'a <img src="b.png" width="16" height="8" alt="Bulbs in sand"> c'
	local green_pixels = support.memory.UInt32s(64 * 64)
	for i = 0, 64 * 64 - 1 do green_pixels:set(i, 0xFF00FF00) end
	local function pixels_with(load)
		return pixels(shown(world, KINDS[source.discriminator](world, text), { load = load, picture = function(_, told)
			told({ discriminator = "done", value = { pixels = green_pixels, width = 64, height = 64 } })
			return { cancel = function() end }
		end }))
	end
	local function answer(result) return function(_, told)
		told(result)
		return { cancel = function() end }
	end end
	local green = 0
	for _, pixel in ipairs(pixels_with(answer({ discriminator = "done", value = "bytes" }))) do if pixel == 0xFF00FF00 then green = green + 1 end end
	eq(green, 16 * 8, "its size")
	local missing, as_text = pixels_with(answer({ discriminator = "failed", error_message = "no" })), pixels(shown(world, KINDS[source.discriminator](world, "a Bulbs in sand c"), {}))
	eq(differing(missing, as_text), 0, "like text")
end

-- A web engine instead: ours until it is there, and again when it's gone.
function CHECKS.with_an_engine(world, source, eq)
	local opened, hearing, done, points, closed = nil, nil, nil, {}, 0
	local engine = { name = "made up", open = function(what, hears, told)
		opened, hearing, done = what, hears, told
		return { stop = function() end }
	end }
	local own = shown(world, source, { engine = engine, when = "always" })
	eq(own.trial:find("heading", "Winter storage") ~= nil, true, "ours at first")
	eq(opened.html:find("Winter storage", 1, true) ~= nil, true, "it got the page")
	eq(opened.load, nil, "nothing is loaded")
	eq(opened.runs_scripts, false, "no scripts")
	local spoken = { role = "document", name = "", is_focused = false, nodes = { { role = "heading", name = "From the engine", is_focused = false, box = { x = 10, y = 10, w = 200, h = 30 }, nodes = {} } } }
	local place = 0
	local view = { resize = function() end, point = function(one) points[#points + 1] = one end, key = function(e) points[#points + 1] = { does = "key " .. e.key } end, copy = function(told) told({ discriminator = "done", value = "copied from it" }) return { stop = function() end } end, select_all = function() end,
		read = function(told) told({ discriminator = "done", value = spoken }) return { stop = function() end } end, press = function() end, show = function() end, place = function() return place end, go = function(to) place = to end, close = function() closed = closed + 1 end }
	local size = opened.size
	local px = support.memory.UInt32s(size.w * size.h)
	for i = 0, size.w * size.h - 1 do px:set(i, 0xFF00FF00) end
	hearing.drew({ pixels = px, width = size.w, height = size.h })
	done({ discriminator = "done", value = view })
	own.trial:settle()
	eq(pixels(own)[1000], 0xFF00FF00, "its picture")
	own.trial:press("heading", "From the engine")
	eq(points[#points].does .. points[#points].x .. " " .. points[#points].y, "up110 25", "pressed where it is in the page")
	own.trial:wheel(100, 100, 40)
	eq(points[#points].does .. points[#points].by_y, "wheel40", "scrolled")
	own.trial:key("c", "ctrl")
	eq(own.trial.copied.clipboard, "copied from it", "copied")
	hearing.ended("it fell over")
	own.trial:settle()
	eq(own.trial:find("heading", "Winter storage") ~= nil, true, "ours again")
	eq(own.borrowed:why(), "it fell over", "and why")
	-- Only if needed: this page needs none, the next one does.
	opened = nil
	own = shown(world, source, { engine = engine, when = "if needed" })
	eq(opened, nil, "it isn't started")
	own.viewing:set_source({ discriminator = "page", html = "<div style='display: grid'>a</div>" })
	own.trial:settle()
	eq(opened ~= nil, true, "now it is")
	eq(own.viewing:missing(), "Not fully supported on this page: display: grid", "what is missing")
end

-- What is wider than its room is moved from side to side by itself.
function CHECKS.wide(world, source, eq)
	local long = ("long "):rep(60) .. "end"
	local text = source.discriminator == "page" and "<h1>Top</h1><pre>" .. long .. "</pre><p>below</p>" or "# Top\n\n    " .. long .. "\n\nbelow\n"
	local own = shown(world, KINDS[source.discriminator](world, text), {})
	local code, below = own.trial:need("code", long), own.trial:need("paragraph", "below")
	local before, y = pixels(own), code.sy + 25
	own.trial:wheel(100, y, 0, 4000)
	eq(differing(before, pixels(own)) > 100, true, "it moved")
	eq(own.trial:need("paragraph", "below").sx, below.sx, "but nothing else")
	own.trial:double("code", long)
	own.trial:press_at(460, y)
	own.trial:press_at(460, y)
	eq(own.viewing:selected() == "end" or own.viewing:selected() == "long", true, "what is there now: " .. own.viewing:selected())
	own.trial:wheel(100, y, 0, -4000)
	own.viewing:unselect()
	own.trial:settle()
	eq(differing(before, pixels(own)), 0, "and back")
end

-- Ctrl+F in a window with two documents, of which one is long: our own docs/ui.md, eight times.
function CHECKS.searched(world, source, eq)
	local ours, long = shown(world, source, {}), shown(world, KINDS.document(world, support.read(support.root .. "/docs/ui.md"):rep(8)), {})
	local by_name = { bulbs = ours.part, long = long.part }
	local all = support.fonts("C")
	local person, kept = persons.new(all.list({ assert(all.face(support.BUNDLED)) }), 1, false), keeping.new(nil)
	local page = { title = "Notes", style_sheet = require("ui.style_sheets").sheet({}), top = {}, main = { discriminator = "group", key = "all", children = {
		{ discriminator = "document", key = "one", document = "bulbs", label = "Bulbs" }, { discriminator = "document", key = "two", document = "long", label = "The UI" } } } }
	ours.part.options.ui_state, long.part.options.ui_state = kept, kept:get_scoped_state("long")
	local trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, w = 700, h = 600, clock = { now = 0 },
		root = require("ui.window_renderer").new({ person = person, ui_state = kept, page = function() return page end, documents = function(name) return by_name[name] end }) })
	local function status()
		local found = nil
		local function look(node)
			if node.el.is and node.el.is.role == "status" then found = node.el.is.name end
			for _, one in ipairs(node.nodes) do look(one) end
		end
		look(trial.ui.root)
		return found
	end
	eq(status(), nil, "nothing is there of it")
	-- Whoever has the focus is searched, and gets it back.
	trial:press("heading", "Winter storage")
	local before = trial.ui.hub.focus
	trial:key("f", "ctrl")
	eq(trial:need("textbox", "Find in Bulbs").path, trial.ui.hub.focus, "the field has the focus")
	eq(status(), "")
	trial:type("DAHL")
	eq(status(), "1 of 3: dahlia", "the first from there on")
	eq(ours.viewing:selected(), "dahl")
	trial:key("enter")
	eq(status(), "2 of 3: Dahlia")
	eq(trial:need("textbox", "Find in Bulbs").path, trial.ui.hub.focus, "it keeps the focus")
	trial:press("button", "Next")
	eq(status(), "3 of 3: " .. (source.discriminator == "page" and "The note says dahlia, too. ↩" or "The note says dahlia, too. ↩"))
	trial:key("f3")
	eq(status(), "1 of 3: dahlia", "round the end")
	trial:key("f3", "shift")
	eq(status():match("^3 of 3") ~= nil, true, "and back")
	-- Another text; what isn't there.
	trial:key("f", "ctrl")
	trial:type("nowhere")
	eq(status(), "No results")
	trial:key("f", "ctrl")
	trial:type("longest")
	eq(status():match("^1 of 1") ~= nil, true, status())
	-- What is written there changes: nobody is moved, and it's counted again.
	local changed = source.discriminator == "page" and { discriminator = "page", html = "<h1>Longest</h1><p>one</p>" .. HTML } or KINDS.document(world, "# Longest\n\none\n\n" .. MARKDOWN)
	ours.viewing:set_source(changed, true)
	trial:wait(10)
	trial:wait(10)
	eq(status():match("^2 of 2") ~= nil, true, status())
	eq(ours.viewing:selected(), "longest")
	trial:key("escape")
	eq(status(), nil, "closed")
	eq(trial.ui.hub.focus, before, "the focus is back")
	eq(ours.viewing:selected(), "longest", "what was found is still chosen")
	eq(ours.viewing:found_now(), 0, "and nothing is marked")
	-- The other one, which takes several steps. The text that was looked for before is still there.
	local two = trial:need("document", "Bulbs")
	trial:press_at(two.sx + 30, two.sy + two.h + 40)
	trial:key("f", "ctrl")
	trial:need("textbox", "Find in The UI")
	trial:type("screen reader")
	eq(status():find("^%d+ of %d+%+") ~= nil or status() == "Searching…", true, "in parts: " .. status())
	for _ = 1, 200 do trial:wait(1) end
	local count = tonumber(status():match("of (%d+):"))
	local text = support.read(support.root .. "/docs/ui.md"):rep(8):lower():gsub("%s+", " ")
	local _, wanted = text:gsub("screen reader", "")
	eq(count, wanted, status())
	eq(status():match("^1 of") ~= nil, true, status())
	trial:key("tab")
	trial:key("tab")
	trial:key("escape")
	eq(status(), nil, "closed from its buttons")
	eq(trial.ui.hub.focus:find("two", 1, true) ~= nil, true, "back in the other one")
end

-- As a thing of a page (ui.page_description): in a window with a bar beside it, and in a web page as a frame. The same page for both.
function CHECKS.in_a_page_of_ours(world, source, eq)
	local names = {}
	local function page_of(is_main)
		local text = { discriminator = "text", key = "text", text = "Beside it" }
		local document = { discriminator = "document", key = "text of it", document = "bulbs", label = "Bulbs" }
		return { title = "Notes", style_sheet = require("ui.style_sheets").sheet({}), top = { text }, main = is_main and document or { discriminator = "group", key = "all", children = { document } } }
	end
	for _, is_main in ipairs({ true, false }) do
		-- Where one is in it is kept, so each gets its own.
		local own, page = shown(world, source, {}), page_of(is_main)
		local all = support.fonts("C")
		local person = persons.new(all.list({ assert(all.face(support.BUNDLED)) }), 1, false)
		local kept = keeping.new(nil)
		local root = require("ui.window_renderer").new({ person = person, ui_state = kept, page = function() return page end, documents = function(name)
			names[#names + 1] = name
			return own.part
		end })
		local trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, w = 600, h = 260, clock = { now = 0 }, root = root })
		eq(names[#names], "bulbs")
		local whole, heading = trial:need("document", "Bulbs"), trial:need("heading", "Winter storage")
		eq(whole.w > 500 and whole.w < 600, true, "its bar is beside it")
		eq(whole.h > (is_main and 200 or 100), true, "how high it is: " .. whole.h)
		local before = heading.sy
		trial:wheel(100, heading.sy + 5, 30)
		eq(trial:need("heading", "Winter storage").sy, before - 30, "scrolled")
		eq(trial:need("document", "Bulbs").sy, whole.sy, "in it, not with it")
		local text = require("ui.page").html(page, { language = "en", rtl = false, rows = 1, styles = {}, documents = function(name) return "shown/" .. name .. "/" end })
		eq(text:find('<iframe [^>]*src="shown/bulbs/"') ~= nil and text:find('sandbox="allow-same-origin"', 1, true) ~= nil and text:find('title="Bulbs"', 1, true) ~= nil, true, text)
	end
	for _, address in ipairs({ "//evil.example/", "/\\evil.example/", "https://evil.example/", "javascript:alert(1)", "/\t/evil.example/" }) do
		eq(not pcall(function() require("ui.page").html(page_of(true), { language = "en", rtl = false, rows = 1, styles = {}, documents = function() return address end }) end), true, address)
	end
end

-- What is drawn piece by piece is what is drawn at once.
function CHECKS.scrolled(world, source, eq)
	local whole, part = shown(world, source, { h = 2000 }), shown(world, source, { h = 200 })
	local w, all = 500, pixels(whole)
	for step = 1, 6 do
		local place = part.kept:get_scroll_position("bulbs")
		local top = whole.part.spots[place.key].y - place.offset
		local own, count = pixels(part), 0
		for i, one in ipairs(own) do if one ~= all[i + top * w] then count = count + 1 end end
		eq(count, 0, "different pixels after step " .. step)
		part.trial:wheel(50, 50, 67)
	end
end

local IMPLS = {}
for kind, make in pairs(KINDS) do IMPLS[kind] = function(world) return make(world) end end

return neighbors.each(support, IMPLS, CHECKS)
