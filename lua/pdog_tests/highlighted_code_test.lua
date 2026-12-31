-- The colors of code in formatted texts: pdog.highlighted_code with ui.page and ui.window_renderer, and a colorer that answers when it's told to.
local highlighted_code = require("pdog.highlighted_code")
local keeping = require("ui.persistent_state")
local looks = require("ui.style_sheets")
local pages = require("ui.page")
local persons = require("ui.user_preferences")
local shown = require("ui.window_renderer")
local trials = require("ui.test_window")
local support = ...
local eq = support.eq

local T = {}

local TEXT = "local a = 1"
local function page_of(language, rule)
	return { title = "Code", style_sheet = looks.sheet({ page = { fill = looks.color("paper", 0xffffffff), color = looks.color("ink", 0xff20242b) }, syntax_keyword = rule }), top = {},
		main = { discriminator = "formatted_text", key = "text", content_blocks = { { discriminator = "code", language = language, text = TEXT, marks = {} } } } }
end

local function colorer()
	local due, asked = {}, {}
	local loop = { now_ms = function() return 0 end, schedule = function(f) due[#due + 1] = f end }
	local code = highlighted_code.new({ read = function(what, told) asked[#asked + 1] = { what = what, told = told } return { cancel = function() end } end }, loop)
	local function run() while due[1] do table.remove(due, 1)() end end
	return code, asked, run
end
local KEYWORD = { discriminator = "done", value = { names = { "keyword.function", "variable" }, token_ranges = { 0, 5, 1, 6, 7, 2 } } }

local function write(code, language)
	local got = {}
	code.write_colored(function() return pages.html(page_of(language), { language = "en", rows = 1, styles = {}, get_code_ranges = code.get_ranges }) end, function(html, failures) got.html, got.failures = html, failures end)
	return got
end

function T.a_static_page_waits_for_its_colors()
	local code, asked, run = colorer()
	local got = write(code, "lua")
	run()
	eq(got.html, nil) eq(#asked, 1) eq(asked[1].what.language, "lua")
	asked[1].told({ discriminator = "not now", error_message = "", retry_after_ms = 5 }) run()
	eq(got.html, nil) eq(#asked, 2)
	asked[2].told(KEYWORD) run()
	eq(got.html:match("<pre>.*</pre>"), '<pre><code class="language-lua"><span data-syntax="syntax_keyword">local</span> a = 1</code></pre>')
	eq(#got.failures, 0)
end

function T.code_that_cannot_be_colored_is_plain_and_named()
	local code, asked, run = colorer()
	local got = write(code, "unknown")
	run() asked[1].told({ discriminator = "failed", error_message = "Why" }) run()
	eq(got.html:match("<pre>.*</pre>"), '<pre><code class="language-unknown">local a = 1</code></pre>')
	eq(got.failures[1].uncolored_reason, "Why")
	got = write(code, nil)
	run()
	eq(got.html:match("<pre>.*</pre>"), "<pre><code>local a = 1</code></pre>") eq(#got.failures, 0) eq(#asked, 1)
end

function T.a_window_gets_them_later()
	local all, kept = support.fonts("C"), keeping.new(nil)
	local person = persons.new(all.list({ assert(all.face(support.BUNDLED)) }), 1, false)
	local code, asked, run = colorer()
	local page = page_of("lua", { color = looks.color("red", 0xffff0000) })
	local trial = trials.new({ person = person, glyphs = support.glyphs(), memory = support.memory, kept = kept, w = 300, h = 100, clock = { now = 0 },
		root = shown.new({ person = person, ui_state = kept, page = function() return page end, get_code_ranges = code.get_ranges }) })
	local function reds()
		local surface, count = trial.surface, 0
		for i = 0, surface.stride * surface.h - 1 do
			local p = surface.px:get(i)
			if math.floor(p / 65536) % 256 > 200 and math.floor(p / 256) % 256 < 60 and p % 256 < 60 then count = count + 1 end
		end
		return count
	end
	trial:settle() eq(reds(), 0)
	run() asked[1].told(KEYWORD) trial:settle()
	assert(reds() > 20, "the keyword isn't red")
end

function T.a_rule_for_code_has_only_a_color()
	assert(not pcall(pages.css, page_of("lua", { weight = 700 })))
	assert(pcall(pages.css, page_of("lua", { color = looks.color("red", 0xffff0000) })))
end

return T
