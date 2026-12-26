-- What is shown of a document in a window (lua/pages/viewing.lua, window.lua), used as a person does, without a window: the same tests for a Document and for a page of HTML that say the same.
local documents = require("documents.document")
local fonts = require("pages.fonts")
local keeping = require("ui.kept")
local neighbors = require("neighbors")
local persons = require("ui.person")
local trials = require("ui.trial")
local viewings = require("pages.viewing")
local windows = require("pages.window")
local support = ...

local samples = require("document_samples")(support)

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

local LOOK = { text = "#202124", faint = "#5f6368", back = "#ffffff", raised = "#f1f3f4", line = "#dadce0", accent = "#1a5fb4", text_px = 16, families = "sans-serif", fixed_families = "monospace", word = "#1e7a34", number = "#9a3a00", comment = "#6b7075", name = "#1a5fb4", added = "#d8f5dd",
	removed = "#fbe0e0", marked = "#fff2b8" }

local KINDS = {
	page = function(_, text) return { is = "page", html = text or HTML } end,
	document = function(world, text)
		local own = samples.FORMATS.markdown(world)
		return { is = "document", document = world.value(function(told) return own.reader.read({ content = text or MARKDOWN, format = assert(documents.format(own.reader.formats, own.format)) }, told) end).value }
	end,
}

local function shown(world, source, options)
	options = options or {}
	local all = support.fonts("C")
	local bundled = assert(all.face(support.BUNDLED))
	local own = fonts.new(all, { system = nil, generic = {}, last = bundled })
	local followed, clock, kept = {}, { now = 0 }, options.kept or keeping.new(nil)
	local viewing = viewings.new({ fonts = own, math_families = {}, look = function() return LOOK end, is_dark = function() return options.is_dark or false end, load = options.load, picture = options.picture, colored = function() return nil end, follow = function(address) followed[#followed + 1] = address end })
	viewing:show(source)
	local window = windows.new(viewing, { name = function() return "Bulbs" end, kept = kept, place = "bulbs", bar = nil, ring = 0xFF1A5FB4, screen = function() return { w = 1920, h = 1080, density = 1 } end })
	local trial = trials.new({ person = persons.new(all.list({ bundled }), 1, false), glyphs = support.glyphs(), memory = support.memory, kept = kept, w = options.w or 500, h = options.h or 300, clock = clock,
		root = function() return window:element("document") end })
	return { viewing = viewing, window = window, trial = trial, followed = followed, kept = kept, world = world }
end

local function pixels(own)
	local out, surface = {}, own.trial.surface
	for i = 0, surface.w * surface.h - 1 do out[i + 1] = surface.px:get(math.floor(i / surface.w) * surface.stride + i % surface.w) end
	return out
end
local function differing(a, b)
	local count = 0
	for i, one in ipairs(a) do if one ~= b[i] then count = count + 1 end end
	return count
end

local function ppm(image)
	local out = { "P6 " .. image.w .. " " .. image.h .. " 255\n" }
	for i = 0, image.w * image.h - 1 do
		local v = image.px:get(math.floor(i / image.w) * image.stride + i % image.w)
		out[#out + 1] = string.char(math.floor(v / 65536) % 256, math.floor(v / 256) % 256, v % 256)
	end
	return table.concat(out)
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
	if support.setting("PICTURE", 0) == 1 then
		local kept = support.directory()
		kept.write("view.ppm", ppm(own.trial.surface))
		error("in " .. kept.path)
	end
	eq(own.viewing:missing(), nil, "nothing is missing")
	local wanted = {}
	for i, one in ipairs(own.viewing:unloaded()) do wanted[i] = one.what .. " " .. one.address end
	eq(table.concat(wanted, "\n"), source.is == "page" and "picture bulbs.png\npicture https://example.org/seen.gif" or "picture bulbs.png", "not loaded")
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
	eq(own.viewing:find("DAHLIA", true), 3, "found")
	eq(own.viewing:find("DAHLIA", false), 0, "with capitals")
	own.viewing:find("dahlia", true)
	local seen = {}
	for i = 1, 4 do
		own.window:find_next(1)
		own.trial:settle()
		seen[i] = own.viewing:selected()
	end
	eq(table.concat(seen, " "), "dahlia Dahlia dahlia dahlia", "one after the other, and again from the first")
	own.window:find_next(-1)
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
	own.window:go("how-long")
	own.trial:settle()
	own.trial:wheel(50, 50, 7)
	local before = own.trial:need("cell", "120")
	local y = before.sy
	own.viewing:select(own.viewing:point(own.viewing:key_with(1), 0, 0), { text = 2, byte = 5 })
	local selected = own.viewing:selected()
	local text = source.is == "page" and HTML:gsub("<li>dahlia</li>", "<li>dahlia</li><li>tulip</li><li>crocus<p>and<p>more</li>") or MARKDOWN:gsub("%- dahlia\n", "- dahlia\n- tulip\n- crocus\n")
	own.viewing:show(KINDS[source.is](world, text))
	own.trial:settle()
	local now = own.trial:need("cell", "120")
	eq(math.abs(now.sy - y) < 1.01, true, ("it stays where it was: %s, %s"):format(y, now.sy))
	eq(own.viewing:selected(), selected, "and so does what is selected")
	-- What was read is itself changed: what follows is where it was, more or less.
	text = text:gsub("Begonia", "Begonias"):gsub("How long", "How many")
	own.viewing:show(KINDS[source.is](world, text))
	own.trial:settle()
	now = own.trial:need("cell", "120")
	eq(math.abs(now.sy - y) < 60, true, ("still near: %s, %s"):format(y, now.sy))
end

-- Started again, everything is drawn as it was; another width breaks the lines anew and keeps the place.
function CHECKS.sizes(world, source, eq)
	local own = shown(world, source, { h = 200, w = 500 })
	own.window:go("how-long")
	own.trial:settle()
	local before = pixels(own)
	own.trial.ui:resize(300, 200, 1)
	own.trial:settle()
	eq(own.trial:need("heading", "How long").sy < 40, true, "still there")
	own.trial.ui:resize(500, 200, 1)
	own.trial:settle()
	eq(differing(before, pixels(own)), 0, "as before")
	local again = shown(world, source, { h = 200, w = 500, kept = keeping.new(own.kept:out()) })
	eq(differing(before, pixels(again)), 0, "as before, after a restart")
end

-- What is drawn piece by piece is what is drawn at once.
function CHECKS.scrolled(world, source, eq)
	local whole, part = shown(world, source, { h = 2000 }), shown(world, source, { h = 200 })
	local w, all = 500, pixels(whole)
	for step = 1, 6 do
		local place = part.kept:place("bulbs")
		local top = whole.window.spots[place.key].y - place.offset
		local own, count = pixels(part), 0
		for i, one in ipairs(own) do if one ~= all[i + top * w] then count = count + 1 end end
		eq(count, 0, "different pixels after step " .. step)
		part.trial:wheel(50, 50, 67)
	end
end

local IMPLS = {}
for kind, make in pairs(KINDS) do IMPLS[kind] = function(world) return make(world) end end

return neighbors.each(support, IMPLS, CHECKS)
