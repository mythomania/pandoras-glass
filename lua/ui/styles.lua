-- The style sheet of a look (ui.style_sheets), as somebody would write it by hand: what ui.window_styles does in a window, said in CSS.
-- Get it from ui.page.
--
--   styles.css(page, pictures, within) -> the style sheet of the look of that page, for what is in it. pictures(name): of the
--     pictures that the look names. within: a selector: only for the page that is in such an element, as one of several in a document (ui.markup's prefix)
--   styles.BASE: what is the same for all pages, to be loaded before that
local filling_css = require("ui.object_fit_css")
local formatted = require("ui.formatted_text_styles")
local lays = require("ui.lays")
local looks = require("ui.style_sheets")
local marks = require("ui.control_symbols")
local markup = require("ui.markup")
local things = require("ui.page_description")
local types = require("ui.layouts.layout_interface")

local M = {}

local rem, plain_number, percent = types.rem, types.number, types.percent



--: local Pictures = filling_css.Pictures

local DOWN, BESIDE, BACK = marks.polygon(marks.get_symbol("down", false)), marks.polygon(marks.get_symbol("beside", false)), marks.polygon(marks.get_symbol("beside", true))
local TICK, DASH = marks.polygon(marks.get_symbol("tick", false)), marks.polygon(marks.get_symbol("dash", false))

-- What browsers do by themselves and a window doesn't is taken away here, and nothing of a look is said. Sizes are those of
-- ui.window_renderer, except where a group is as wide as a field in it would like to be: there, the room around the text of the
-- field comes on top of the 12em, and Firefox takes the width of 20 letters, as it doesn't know `contain` for fields.
local FIXED = "--font-size: var(--code-size, 1); font: var(--code-weight, 400) calc(1em * var(--code-ratio, 1)) var(--code-font, ui-monospace, monospace); font-feature-settings: var(--code-features, normal); font-variation-settings: var(--code-axes, normal); tab-size: 4;"
M.BASE = [[
@layer base {
	*, ::before, ::after { box-sizing: border-box; }
	body, h1, h2, h3, h4, h5, h6, p, pre, td, menu, fieldset, dialog, figure { margin: 0; padding: 0; border: 0; }
	/* Browsers don't agree on what a fieldset does with more height than it needs. */
	fieldset, dialog, menu { align-content: start; }
	fieldset { min-inline-size: auto; }
	html { text-align: left; font-family: system-ui, sans-serif; }
	html:dir(rtl) { text-align: right; }
	h1, h2, h3, h4, h5, h6, p, pre, td, li, a, span, button, input, textarea, select, summary { unicode-bidi: plaintext; }
	h1, h2, h3, h4, h5, h6, button, input, textarea, select { font: inherit; }
	a { color: inherit; text-decoration: none; }
	button, input, textarea, select {
		margin: 0;
		padding: 0;
		border: 0;
		border-radius: 0;
		color: inherit;
		background: none;
		text-align: inherit;
	}
	h1, h2, h3, h4, h5, h6, p, pre, td, a, span, button, summary { overflow-wrap: break-word; white-space: pre-wrap; }
	/* The variables are the fonts of the settings, if the page has any. */
	pre, textarea[data-letters="fixed"] {
		--font-size: var(--code-size, 1);
		font: var(--code-weight, 400) calc(1em * var(--code-ratio, 1)) var(--code-font, ui-monospace, monospace);
		font-feature-settings: var(--code-features, normal);
		font-variation-settings: var(--code-axes, normal);
		tab-size: 4;
	}
	/* An outline isn't possible here, so there are only lines above and below. */
	::selection { background: var(--chosen-text, color-mix(in srgb, currentcolor 25%, transparent)); text-decoration: underline overline 1px var(--chosen-text-line, transparent); }

	/* Who has the keys is always seen (WCAG 2.4.7). A look can show it in another way. */
	:focus-visible, input:not([type="checkbox"], [type="radio"], [type="range"]):focus, textarea:focus, [role^="menuitem"]:focus {
		outline: 2px solid currentcolor;
		outline-offset: -2px;
	}

	header, main, section, aside, nav, div, tbody, tr, menu, fieldset, details, details::details-content, dialog[open], td:has(> *) {
		display: grid;
		grid-template-columns: 100%;
	}
	header { position: sticky; top: 0; z-index: 1; background: inherit; }
	search { display: contents; }

	input, textarea, select {
		flex: 0 1 12em;
		width: 100%;
		min-width: 3em;
		contain: inline-size;
		contain-intrinsic-inline-size: 12em;
	}
	textarea { display: block; height: 10em; overflow: auto; resize: none; }
	iframe { display: block; width: 100%; height: 10em; max-height: 20em; border: 0; }
	:is(body, article):has(> :is(main, section) > :is(textarea, figure, iframe, canvas, :where([role=document]))) { display: grid; grid-template: auto 1fr / 100%; height: 100dvh; }
	:is(main, section) > :is(textarea, figure) { height: auto; }
	:is(main, section) > iframe { height: 100%; max-height: none; }
	/* It's as large as its place, whatever it has in it. All that fingers do there is up to the script. */
	canvas { display: block; width: 100%; height: 100%; min-height: 0; contain: size; touch-action: none; }
	[role=document] { height: 100%; min-height: 0; contain: size; overflow: auto; }
	video { display: block; width: 100%; height: 100%; object-fit: contain; }
	body:has(> header + main + aside) { grid-template: auto minmax(0, 1fr) / minmax(0, 1fr) 22rem; }
	body:has(> aside) > header { grid-column: 1 / -1; }
	aside { overflow: auto; align-content: start; }
	@media (width < 48rem) {
		body:has(> header + main + aside) { grid-template: auto minmax(0, 3fr) minmax(0, 2fr) / 100%; }
	}

	/* What is seen of a plane. Its element says --w and --h, its size, and --wide, how wide it is shown, if that isn't so that all of it is seen. */
	figure {
		display: grid;
		height: 10em;
		overflow: auto;
		container-type: size;
		contain-intrinsic-inline-size: 20rem;
		/* Where it stands is up to ui.zoomable_plane alone. */
		overflow-anchor: none;
		/* Two fingers make it larger, not the page. */
		touch-action: pan-x pan-y;
		-webkit-user-select: none;
		user-select: none;

		> span {
			/* Nothing is positioned, as that would lie over the ring of the plane, and over what is turned beside it. */
			display: grid;
			grid-template: minmax(0, 1fr) / minmax(0, 1fr);
			width: var(--wide, min(var(--w) * 1px, 100cqw, 100cqh * var(--w) / var(--h)));
			aspect-ratio: var(--w) / var(--h);
			margin: auto;
		}
		> span > * { grid-area: 1 / 1; place-self: start left; }
		/* A mark with a text. */
		> span > span { overflow: clip; white-space: pre; }
		> span > img { width: 100%; height: 100%; object-fit: fill; }
		> span > svg { width: 100%; height: 100%; overflow: hidden; pointer-events: none; white-space: pre; text-shadow: none; }
		/* Its tiles, the coarser ones below. The last of a row or column can go beyond its edge. */
		> span > picture { display: grid; width: 100%; height: 100%; overflow: clip; }
		> span > picture > img { grid-area: 1 / 1; place-self: start left; max-width: none; }
	}

	/* --after is the room after its text; the arrow stands before that. */
	select {
		--after: 0px;
		--arrow: linear-gradient(to top right, transparent 50%, currentcolor 0), linear-gradient(to top left, transparent 50%, currentcolor 0);
		--arrow-at: right calc(var(--after) + .3125em) top 50%, right var(--after) top 50%;
		appearance: none;
		padding-inline-end: calc(var(--after) + 1.25em);
		contain-intrinsic-inline-size: 10.75em;
		background-image: var(--arrow);
		background-position: var(--arrow-at);
		background-size: .3125em .375em;
		background-repeat: no-repeat;

		&:dir(rtl) { --arrow-at: left var(--after) top 50%, left calc(var(--after) + .3125em) top 50%; }
	}

	label { display: flex; align-items: center; gap: .5em; }
	[type="checkbox"], [type="radio"] {
		display: grid;
		flex: none;
		width: 1.125em;
		height: 1.125em;
		min-width: 0;
		contain: none;
		appearance: none;

		&::before { content: ""; }
		&:checked::before, &.mixed::before { background: currentcolor; clip-path: ]] .. TICK .. [[; }
		&.mixed::before { clip-path: ]] .. DASH .. [[; }
	}
	[type="radio"]:checked::before { clip-path: circle(25%); }

	[type="range"] { accent-color: currentcolor; cursor: pointer; }
	/* A meter (ui.markup): a bar in the text's color up to the value, --at. */
	[role="meter"] { display: block; block-size: .375em; min-inline-size: 3em; border-radius: .1875em; background: linear-gradient(to right, currentcolor var(--at), color-mix(in srgb, currentcolor 30%, transparent) var(--at)); }
	[role="meter"]:dir(rtl) { background: linear-gradient(to left, currentcolor var(--at), color-mix(in srgb, currentcolor 30%, transparent) var(--at)); }
	/* What moves with the sound: browser_client.audio_element_player sets its shape. On ::before, so that all of the button takes clicks. */
	/* A slider with a waveform (ui.markup): the track is the waveform, in the text's color up to the value. The thumb stays where the colors meet, unseen. */
	[type="range"][data-wave] { appearance: none; background: none; block-size: 1.75em; margin: 0; }
	[type="range"][data-wave]::-webkit-slider-runnable-track { block-size: 100%; background: linear-gradient(to right, currentcolor var(--at), color-mix(in srgb, currentcolor 35%, transparent) var(--at)); clip-path: var(--wave); }
	[type="range"][data-wave]::-moz-range-track { block-size: 100%; background: linear-gradient(to right, currentcolor var(--at), color-mix(in srgb, currentcolor 35%, transparent) var(--at)); clip-path: var(--wave); }
	[type="range"][data-wave]::-webkit-slider-thumb { appearance: none; inline-size: 1px; block-size: 1px; opacity: 0; }
	[type="range"][data-wave]::-moz-range-thumb { inline-size: 1px; block-size: 1px; border: 0; opacity: 0; }
	.bar_levels { position: relative; align-self: stretch; cursor: pointer; }
	.bar_levels::before { content: ""; position: absolute; inset: 15% 0; background: currentcolor; clip-path: var(--levels, inset(50%)); }

	img { display: block; max-width: 100%; height: auto; object-fit: contain; }
	button:has(> span), a:has(> span), summary { display: flex; align-items: center; gap: .5em; }
	/* With a share of the width as its limit, Firefox takes its least width for none at all. */
	:is(button, a) > img { flex: none; max-width: none; }
	summary { list-style: none; }
	summary::before, [aria-haspopup="menu"]::after, [aria-checked]::after {
		content: "";
		/* Being clipped lifts it over what comes later. Where it sticks out, that is still what is pressed. */
		pointer-events: none;
		flex: none;
		width: .625em;
		height: .625em;
		background: currentcolor;
		clip-path: ]] .. DOWN .. [[;
	}
	details:not([open]) > summary::before { clip-path: ]] .. BESIDE .. [[; }
	details:not([open]) > summary:dir(rtl)::before { clip-path: ]] .. BACK .. [[; }
	details:not([open])::details-content { display: none; }

	menu { list-style: none; }
	li { display: grid; grid-template-columns: 100%; }
	[aria-haspopup="menu"]::after, [aria-checked]::after { margin-inline-start: auto; }
	menu [aria-haspopup="menu"]::after { clip-path: ]] .. BESIDE .. [[; }
	menu [aria-haspopup="menu"]:dir(rtl)::after { clip-path: ]] .. BACK .. [[; }
	[aria-checked]::after { width: .75em; height: .75em; clip-path: ]] .. TICK .. [[; }
	[aria-checked="false"]::after { visibility: hidden; }
	[popover] {
		position-area: block-end span-inline-end;
		position-try-fallbacks: flip-block, flip-inline, flip-block flip-inline;
		inset: auto;
		/* Where there isn't room it goes elsewhere, instead of getting narrower. */
		width: max-content;
		min-width: min(anchor-size(width, 0px), var(--most, 100vw));
		max-width: 100vw;
		max-height: 100dvh;
		overflow: auto;
		color: inherit;
		background: none;

		menu & { position-area: inline-end span-block-end; min-width: 0; }
		&:not(:popover-open) { display: none; }
	}

	/* A long press on what has a menu opens that, and not what the browser does with texts and links there. */
	@media (pointer: coarse) {
		:is(table, div):has(+ menu) { -webkit-touch-callout: none; -webkit-user-select: none; user-select: none; }
		input, textarea { -webkit-user-select: text; user-select: text; }
	}

	dialog {
		position: fixed;
		inset: 0;
		margin: auto;
		width: fit-content;
		height: fit-content;
		max-width: 100%;
		max-height: 100%;
		overflow: auto;
		color: inherit;
		background: none;

		&::backdrop { background: none; }
	}

	table, td { display: block; }
	table { flex: 0 1 20rem; max-height: 20rem; overflow: auto; contain: inline-size; contain-intrinsic-inline-size: 20rem; }
	:is(main, section) > table { max-height: none; overflow: visible; contain: none; }
	thead { position: absolute; width: 1px; height: 1px; overflow: hidden; clip-path: inset(50%); }
	tr { cursor: default; }

]] .. formatted.format_sheet(".formatted_text", "color-mix(in srgb, currentcolor 35%, transparent)", FIXED):gsub("([^\n]+)", "\t%1") .. formatted.format_syntax_sheet(".formatted_text"):gsub("([^\n]+)", "\t%1") .. [[
	/* Above, each of these is a text of its own. In code they are parts of a line. */
	.formatted_text pre :is(a, span) { white-space: inherit; unicode-bidi: normal; }
	/* What is said above of the tables and boxes of a UI. A table that is too wide can be scrolled. */
	.formatted_text table { display: block; width: fit-content; max-width: 100%; max-height: none; overflow: auto; contain: none; }
	.formatted_text input { appearance: auto; width: 13px; height: 13px; opacity: 1; }
	.formatted_text input::before { content: none; }
}
]]

-- What has the rule that is named like a kind, in the order in which they are written.
local KINDS = { "page", "top", "heading", "heading_1", "heading_2", "heading_3", "heading_4", "heading_5", "heading_6", "text", "picture", "link", "button", "field", "check", "box", "one_of", "choices", "range", "meter", "unfold", "summary",
	"group", "table", "row", "cell", "plane", "mark", "draft", "dialog", "menu", "item", "separator", "formatted_text" }
--: is(KINDS, List(String))
for _, part in ipairs(formatted.PARTS) do KINDS[#KINDS + 1] = part end
local ELEMENTS = { page = "body", top = "header", heading = "h1", text = "p", picture = "img", link = "a", button = "button", field = "input", check = "label",
	box = "label > input", one_of = "select", choices = "fieldset", range = '[type="range"]', meter = '[role="meter"]', unfold = "details", summary = "summary", group = "div", plane = "figure", mark = "figure > span > span", draft = "figure > span > b", table = "table", row = "tr",
	cell = "td", dialog = "dialog", menu = "menu", item = "menu button", separator = 'menu > [role="separator"]', formatted_text = ".formatted_text" }
--: is(ELEMENTS, Map(String, String))
for i = 1, 6 do ELEMENTS[("heading_%d"):format(i)] = ("h%d"):format(i) end
for _, part in ipairs(formatted.PARTS) do ELEMENTS[part] = ":is(" .. formatted.get_selector(part) .. "):where(.formatted_text *)" end
-- Written with elements that are in formatted texts, too, where they have other rules.
local OUTSIDE = { "group", "table", "row", "cell", "unfold", "summary" }
--: is(OUTSIDE, List(String))
-- What stands for a kind in a page that has things of others that are written with the same element.
-- heading_levels: headings below the first level.
--: Has = { formatted_texts = Boolean, heading_levels = Boolean, menus = Boolean, checks = Boolean, lines = Boolean, planes = Boolean, ranges = Boolean }
local function elements_of(has)
	--: is(has, Has)
	--: returns(Map(String, String))
	local out = {}
	--: is(out, Map(String, String))
	for kind, element in pairs(ELEMENTS) do out[kind] = element end
	if has.menus then out.button = "button:where(:not(menu *))" end
	if has.heading_levels then out.heading = ":is(h1, h2, h3, h4, h5, h6)" end
	if has.formatted_texts then for _, kind in ipairs(OUTSIDE) do out[kind] = (out[kind] or "") .. ":where(:not(.formatted_text, .formatted_text *))" end end
	if has.checks or has.ranges or has.formatted_texts then out.field = 'input:where(:not([type="checkbox"], [type="radio"], [type="range"]))' end
	if has.planes then out.picture = "img:where(:not(figure *))" end
	if has.lines then out.field = ":is(" .. (out.field or "") .. ", textarea)" end
	return out
end

-- What is in things of these kinds beside what the program puts there, for arrangements.
local IN_BUTTON = { picture = "img", text = "span", mark = "&::after" }
--: is(IN_BUTTON, Map(String, String))
local PARTS = { button = IN_BUTTON, link = IN_BUTTON, check = { box = "input", text = "span" }, unfold = { summary = "summary", inside = "&::details-content" },
	choices = { check = "label" } }
--: is(PARTS, Map(String, Map(String, String)))

-- Where the arrangement of these is said, if not in the rule itself: a dialog that isn't open would be seen otherwise.
local ARRANGES = { table = "tbody", dialog = "&:where([open])", menu = "&:where(:popover-open)", button = "&:where(:has(> img))", link = "&:where(:has(> img))" }
--: is(ARRANGES, Map(String, String))
-- Those that have others in them, which their rule arranges.
local HOLDS = { top = true, group = true, table = true, row = true, menu = true, dialog = true, unfold = true, choices = true, check = true, button = true, link = true }
--: is(HOLDS, Map(String, Boolean))
-- Those that scroll if they can't be as high as what is in them, and don't by themselves.
local SCROLLS = { plane = true, top = true, group = true, dialog = true, menu = true, table = true }
--: is(SCROLLS, Map(String, Boolean))
-- Those that show at all times that the keys go there, as in ui.window_styles.
local ALWAYS = { field = true, item = true }
--: is(ALWAYS, Map(String, Boolean))
-- Those that count as active if something in them is.
local AROUND = { plane = true, group = true, table = true, cell = true, dialog = true, unfold = true, choices = true }
--: is(AROUND, Map(String, Boolean))

-- What each word of a look is about. Two that are about the same can't both hold.
local function about(w)
	--: is(w, looks.ConditionalStyle)
	--: returns(Map(String, Boolean))
	return { lay = w.layout ~= nil, across = (w.padding_inline_rem or w.padding_inline_start_rem or w.padding_inline_end_rem) ~= nil, down = (w.padding_block_rem or w.top or w.bottom) ~= nil,
		least_w = w.min_width_rem ~= nil, most_w = w.max_width_rem ~= nil, least_h = w.min_height_rem ~= nil, most_h = w.max_height_rem ~= nil, size = w.size ~= nil,
		weight = w.weight ~= nil, color = w.color ~= nil, halo = w.text_halo ~= nil, selected = (w.selected or w.selected_line) ~= nil, align = w.align ~= nil, fill = w.fill ~= nil, line = w.line ~= nil,
		round = w.corner_radius_rem ~= nil, ring = w.ring ~= nil, behind = w.background_layers ~= nil, front = w.front ~= nil, shadows = w.shadows ~= nil,
		solid = w.solid ~= nil, turned = w.turned ~= nil, scaled = w.scaled ~= nil, blend = w.blend ~= nil, cut = w.clip_shape ~= nil }
end

local function clash(a, b)
	--: is(a, looks.ConditionalStyle)
	--: is(b, looks.ConditionalStyle)
	--: returns(Boolean)
	local other = about(b)
	for what, said in pairs(about(a)) do
		if said and other[what] then return true end
	end
	return false
end

-- A condition on the way to CSS. weak: written so that it counts no more than the rule itself, as a later one has to win.
-- selectors: how many it has that count.
--: Condition = { when = looks.ConditionalStyle, weak = Boolean, selectors = Number }

local function condition_of(w)
	--: is(w, looks.ConditionalStyle)
	--: returns(Condition)
	local count = 0
	for _, one in ipairs({ w.hovered or false, w.pressed or false, w.is_selected_or_checked or false, w.active or false, w.open or false, w.is_disabled or false, w.state ~= nil }) do
		if one and not w.ancestor_style_name then count = count + 1 end
	end

	return { when = w, weak = false, selectors = count }
end

-- In CSS the one with more selectors wins, in a look the later one. So where a later one would lose, the earlier one is made
-- weak; which can be the reason for another.
local function settle(conditions)
	--: is(conditions, List(Condition))
	--: returns()
	local changed = true
	while changed do
		changed = false
		for j, later in ipairs(conditions) do
			for i = 1, j - 1 do
				local earlier = conditions[i]
				if earlier and not earlier.weak and earlier.selectors > (later.weak and 0 or later.selectors) and clash(earlier.when, later.when) then
					earlier.weak, changed = true, true
				end
			end
		end
	end
end

-- How kinds say that something is so, where that isn't as it is for the others.
local CHOSEN = { mark = ".is-chosen", item = '[aria-checked="true"]', check = ":has(:checked)", box = ":checked" }
--: is(CHOSEN, Map(String, String))
local OFF = { item = '[aria-disabled="true"]', check = ":has(:disabled)" }
--: is(OFF, Map(String, String))
-- What a button or an item opens stands right behind it.
local OPEN = { button = ":has(+ :popover-open)", item = ":has(+ :popover-open)", one_of = ":open", unfold = "[open]", summary = ":is([open] > *)" }
--: is(OPEN, Map(String, String))
-- What opens nothing is never open.
local NEVER = ":not(*)"
-- One of several, seen beside the others.
local ONE = { check = ':has([type="radio"])', box = '[type="radio"]' }
--: is(ONE, Map(String, String))

local function state_of(w, kind)
	--: is(w, looks.ConditionalStyle)
	--: is(kind, String)
	--: returns(String)
	local state = w.state
	return (state and (state == "one" and ONE[kind] or "." .. state) or "") .. (w.is_disabled and (OFF[kind] or ':is(:disabled, [aria-disabled="true"])') or "")
		.. (w.open and (OPEN[kind] or NEVER) or "") .. (w.is_selected_or_checked and (CHOSEN[kind] or '[aria-selected="true"]') or "") .. (w.hovered and ":hover" or "") .. (w.pressed and ":active" or "")
		.. (w.active and (AROUND[kind] and ":focus-within" or ALWAYS[kind] and ":focus" or kind == "check" and ":has(:focus-visible)" or ":focus-visible") or "")
end

local function media_of(w)
	--: is(w, looks.ConditionalStyle)
	--: returns(String)
	local all = {}
	--: is(all, List(String))
	if w.above then all[#all + 1] = ("(width >= %s)"):format(rem(w.above)) end
	if w.page_width_below_rem then all[#all + 1] = ("(width < %s)"):format(rem(w.page_width_below_rem)) end
	if w.dark then all[#all + 1] = "(prefers-color-scheme: dark)" end
	if w.still then all[#all + 1] = "(prefers-reduced-motion: reduce)" end
	if w.no_hover then all[#all + 1] = "(hover: none)" end
	return table.concat(all, " and ")
end



-- areas: rules that are also the name of a place, or lie over one (`over` of ui.layouts.grid_areas), each with that place. nested: rules under which some arrangement has places and another hasn't,
-- so that a name of a place counts only in some of them. kinds: of what has a rule. lays: all that can arrange what is in things of a rule.
-- elements: what stands for a kind. layered: something has more than a color behind it; framed: and something a frame.
-- page_layers: how many layers lie behind the page, at most. under: they can be seen behind those of the top.
--: Sheet = { look = looks.Sheet, colors = List(String), known = Map(String, Number), areas = Map(String, String), fits = Map(String, Boolean), nested = Map(String, Boolean), lays = Map(String, List(lays.LayoutStyle)), kinds = Map(String, String), elements = Map(String, String), pictures = Pictures, layered = Boolean, framed = Boolean, page_layers = Number, under = Boolean }

local function selector_of(on, name)
	--: is(on, Sheet)
	--: is(name, String)
	--: returns(String)
	return on.elements[name] or "." .. name
end

-- The things in one of this kind that have this name in an arrangement of it.
local function inner_of(on, kind, name)
	--: is(on, Sheet)
	--: is(kind, String)
	--: is(name, String)
	--: returns(String)
	local parts = PARTS[kind]
	return parts and parts[name] or selector_of(on, name)
end

local function color(on, c)
	--: is(on, Sheet)
	--: is(c, looks.Color)
	--: returns(String)
	if c == looks.INK then return "currentcolor" elseif c == looks.NONE then return "transparent" end
	local known = on.known[c.name]
	if known and known ~= c.value then error("two colors are called " .. c.name, 0) end
	if not known then
		local said = ("--%s: %s"):format(c.name, looks.hex(c.value))
		on.known[c.name], on.colors[#on.colors + 1] = c.value, said
	end
	return "var(--" .. c.name .. ")"
end

local function both(name, a, b)
	--: is(name, String)
	--: is(a, String)
	--: is(b, String)
	--: returns(String)
	return name .. ": " .. (a == b and a or a .. " " .. b)
end

-- The names in the picture of an arrangement, each once.
local function places_of(lay)
	--: is(lay, Optional(lays.LayoutStyle))
	--: returns(List(String))
	local names, seen = {}, {}
	--: is(names, List(String))
	--: is(seen, Map(String, Boolean))
	if not lay or lay.discriminator ~= "places" then return names end
	for _, line in ipairs(lay.lines) do
		for _, name in ipairs(line) do
			-- A point is a place that stays empty.
			if name ~= "." and not seen[name] then names[#names + 1], seen[name] = name, true end
		end
	end
	return names
end

-- What lies over a place, with the name of that place.
local function over_in(lay)
	--: is(lay, Optional(lays.LayoutStyle))
	--: returns(Map(String, String))
	return lay and lay.discriminator == "places" and lay.area_by_overlay_name or {}
end

local function is_share(size)
	--: is(size, Optional(types.Size))
	--: returns(Boolean)
	if size and size.discriminator == "share" then return true else return false end
end
local function is_fit(size)
	--: is(size, Optional(types.Size))
	--: returns(Boolean)
	if size and size.discriminator == "fit" then return true else return false end
end
-- Those in a column that is as wide as what is in it, between two that share the rest.
local function fitted_in(lay)
	--: is(lay, lays.LayoutStyle)
	--: returns(List(String))
	local out = {}
	--: is(out, List(String))
	if lay.discriminator ~= "places" then return out end
	for _, line in ipairs(lay.lines) do
		for i, name in ipairs(line) do
			if name ~= "." and is_share(lay.columns[i - 1]) and is_fit(lay.columns[i]) and is_share(lay.columns[i + 1]) then out[#out + 1] = name end
		end
	end
	return out
end

-- Those that cover several columns of which one is a share. Browsers don't agree on whether the room around what is in them
-- counts for the columns, unless their least width is said.
local function wide_in(lay)
	--: is(lay, Optional(lays.LayoutStyle))
	--: returns(List(String))
	local out = {}
	--: is(out, List(String))
	if not lay or lay.discriminator ~= "places" then return out end
	for _, name in ipairs(places_of(lay)) do
		local from, to, share = nil, 0, false
		--: is(from, Optional(Number))
		for _, line in ipairs(lay.lines) do
			for c, one in ipairs(line) do
				if one == name then from, to = math.min(from or c, c), math.max(to, c) end
			end
		end
		for c = from or 1, to do
			local column = lay.columns[c]
			share = share or column ~= nil and column.discriminator == "share"
		end
		if share and to > (from or 1) then out[#out + 1] = name end
	end
	return out
end

-- What another arrangement of the same things may have said and this one doesn't, which would stay as it is.
local USUAL = { gap = "0", ["align-items"] = "normal", ["grid-template"] = "none", ["grid-template-columns"] = "none" }
--: is(USUAL, Map(String, String))
-- Those that BASE arranges in a line, with a gap.
local LINED = { button = true, link = true, check = true }
--: is(LINED, Map(String, Boolean))

-- lay in CSS, after all the others that a rule can have. base: what holds without a condition, which isn't said again if
-- no other condition can have changed it.
local function arranged(on, lay, name, base)
	--: is(on, Sheet)
	--: is(lay, lays.LayoutStyle)
	--: is(name, String)
	--: is(base, Optional(lays.LayoutStyle))
	--: returns(List(String))
	local own, has, said_before, out, all = lays.layout_from_style(lay).css(), {}, {}, {}, on.lays[name] or {}
	--: is(has, Map(String, Boolean))
	--: is(said_before, Map(String, Boolean))
	--: is(out, List(String))
	for _, line in ipairs(own) do has[line:match("^[^:]*") or ""] = true end
	-- The short form says the columns, too.
	if has["grid-template"] then has["grid-template-columns"] = true end
	for _, other in ipairs(all) do
		for _, line in ipairs(lays.layout_from_style(other).css()) do
			local property = line:match("^[^:]*") or ""
			local usual = USUAL[property]
			if usual and not has[property] and (base or other ~= lay) then out[#out + 1], has[property] = property .. ": " .. usual, true end
		end
	end
	if not base and LINED[on.kinds[name] or name] then
		for _, property in ipairs({ "align-items", "gap" }) do
			if not has[property] then out[#out + 1] = property .. ": " .. (USUAL[property] or "") end
		end
	end
	if base and #all == 2 then
		for _, line in ipairs(lays.layout_from_style(base).css()) do said_before[line] = true end
	end
	for _, line in ipairs(own) do
		if not said_before[line] then out[#out + 1] = line end
	end
	return out
end

local function inset(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("^([^\n]+)", "\t%1"):gsub("\n([^\n]+)", "\n\t%1"))
end

local function block(selector, declarations, blocks)
	--: is(selector, String)
	--: is(declarations, List(String))
	--: is(blocks, List(String))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	if #declarations > 0 then parts[1] = "\t" .. table.concat(declarations, ";\n\t") .. ";" end
	for _, one in ipairs(blocks) do parts[#parts + 1] = inset(one) end
	return selector .. " {\n" .. table.concat(parts, "\n\n") .. "\n}"
end

local function stops_of(on, stops)
	--: is(on, Sheet)
	--: is(stops, List(looks.Stop))
	--: returns(String)
	local out = {}
	--: is(out, List(String))
	for i, stop in ipairs(stops) do out[i] = color(on, stop.color) .. " " .. percent(stop.at) end
	return table.concat(out, ", ")
end

-- A layer, as image, position, size and repeat.
local function layer_of(on, layer)
	--: is(on, Sheet)
	--: is(layer, looks.Layer)
	--: returns(String, String, String, String)
	if layer.discriminator == "linear" then
		return ("%slinear-gradient(%sdeg, %s)"):format(layer.repeats and "repeating-" or "", plain_number(layer.angle), stops_of(on, layer.stops)), "0 0", "auto", "repeat"
	elseif layer.discriminator == "radial" then
		return ("%sradial-gradient(%s %s at %s %s, %s)"):format(layer.repeats and "repeating-" or "", percent(layer.rx), percent(layer.ry), percent(layer.x),
			percent(layer.y), stops_of(on, layer.stops)), "0 0", "auto", "repeat"
	elseif layer.discriminator == "conic" then
		return ("conic-gradient(from %sdeg at %s %s, %s)"):format(plain_number(layer.angle), percent(layer.x), percent(layer.y), stops_of(on, layer.stops)), "0 0", "auto", "repeat"
	elseif looks.is_frame(layer) then error("a picture in nine parts is not a background", 0)
	else return filling_css.filled_with(on.pictures, layer) end
end

-- How many layers a rule has behind it, at most.
local function most_layers(rule)
	--: is(rule, Optional(looks.Rule))
	--: returns(Number)
	if not rule then return 0 end
	local most = #(rule.background_layers or {})
	for _, w in ipairs(rule.conditional_styles or {}) do most = math.max(most, #(w.background_layers or {})) end
	return most
end

local function times(text, count)
	--: is(text, String); is(count, Number)
	--: returns(String)
	local out = ""
	for _ = 1, count do out = out .. text end
	return out
end

-- The image of no layer, its position, size and repeat.
local NOTHING = { "none", "0 0", "auto", "repeat" }

-- What lies behind or in front. Whatever is said first is on top in CSS, and last here.
local function layers_of(on, layers, kind, out)
	--: is(on, Sheet)
	--: is(layers, List(looks.Layer))
	--: is(kind, String)
	--: is(out, List(String))
	--: returns()
	local images, places, sizes, repeats, framed = {}, {}, {}, {}, false
	--: is(images, List(String))
	--: is(places, List(String))
	--: is(sizes, List(String))
	--: is(repeats, List(String))
	if kind == "one_of" then images[1], places[1], sizes[1], repeats[1] = "var(--arrow)", "var(--arrow-at)", ".3125em .375em, .3125em .375em", "no-repeat, no-repeat" end
	for i = #layers, 1, -1 do
		local layer = layers[i]
		if layer and layer.discriminator == "picture" and looks.is_frame(layer) then
			framed = true
			out[#out + 1] = filling_css.frame_of(on.pictures, layer)
		elseif layer then
			local image, place, size, repeated = layer_of(on, layer)
			images[#images + 1], places[#places + 1], sizes[#sizes + 1], repeats[#repeats + 1] = image, place, size, repeated
		end
	end
	if on.framed and not framed and kind ~= "front" then out[#out + 1] = "border-image: none" end
	if #images == 0 then images[1], places[1], sizes[1], repeats[1] = "none", "0 0", "auto", "repeat" end
	local names = { "image", "position", "size", "repeat" }
	for i, all in ipairs({ images, places, sizes, repeats }) do
		local name, said = names[i] or "", table.concat(all, ", ")
		if on.under and kind == "page" then
			-- What the top has behind it takes the place of what it inherits, so it has to say this again.
			out[#out + 1] = ("--page-%s: %s"):format(name, said)
			said = ("var(--page-%s)"):format(name)
		elseif on.under and kind == "top" then said = said .. (", var(--page-%s, %s)"):format(name, NOTHING[i] or "") end
		out[#out + 1] = ("background-%s: %s"):format(name, said)
	end
	if kind == "one_of" then out[#out + 1] = "background-origin: padding-box, padding-box" .. times(", border-box", #images - 1)
	elseif kind ~= "front" then out[#out + 1] = "background-origin: border-box" end
	-- The picture behind the page stands still when it scrolls, as in a window.
	if kind == "page" then out[#out + 1] = "background-attachment: fixed"
	-- The top inherits that. More of them than there are images count for nothing.
	elseif kind == "top" and on.page_layers > 0 then
		out[#out + 1] = "background-attachment: scroll" .. (on.under and times(", scroll", #images - 1) .. times(", fixed", on.page_layers) or "")
	end
end

local function shadows_of(on, shadows)
	--: is(on, Sheet)
	--: is(shadows, List(looks.Shadow))
	--: returns(String)
	local out = {}
	--: is(out, List(String))
	for i = #shadows, 1, -1 do
		local s = shadows[i]
		if s then
			out[#out + 1] = (s.inside and "inset " or "") .. rem(s.x) .. " " .. rem(s.y) .. " " .. rem(s.blur) .. (s.spread and " " .. rem(s.spread) or "") .. " " .. color(on, s.color)
		end
	end
	return #out > 0 and table.concat(out, ", ") or "none"
end

local function cut_of(cut)
	--: is(cut, looks.Cut)
	--: returns(String)
	if cut.discriminator == "round" then return ("inset(0 round %s)"):format(rem(cut.corner_radius_rem))
	elseif cut.discriminator == "ellipse" then return "ellipse(50% 50%)" end
	local out = {}
	--: is(out, List(String))
	for i, p in ipairs(cut.points) do out[i] = percent(p[1]) .. " " .. percent(p[2]) end
	return "polygon(" .. table.concat(out, ", ") .. ")"
end

-- The room at the sides. The arrow of what opens a list stands in it.
local function room_of(w, kind, out)
	--: is(w, looks.ConditionalStyle)
	--: is(kind, String)
	--: is(out, List(String))
	--: returns()
	-- What is in a box that can be ticked fills it.
	if kind == "box" then return end
	-- The width that the page's text gives would count with the room around the picture, and stay when it gets higher.
	if kind == "picture" and (w.padding_inline_rem or w.padding_inline_start_rem or w.padding_inline_end_rem or w.line or w.min_height_rem or w.max_height_rem) then out[#out + 1] = "width: auto" end
	local across, down = w.padding_inline_rem, w.padding_block_rem
	if kind == "one_of" then
		if across then
			out[#out + 1] = "padding-inline-start: " .. rem(across)
			out[#out + 1] = "--after: " .. (across == 0 and "0px" or rem(across))
		end
		if down then out[#out + 1] = "padding-block: " .. rem(down) end
	elseif across and down then out[#out + 1] = both("padding", rem(down), rem(across))
	elseif across then out[#out + 1] = "padding-inline: " .. rem(across)
	elseif down then out[#out + 1] = "padding-block: " .. rem(down) end
	if w.padding_inline_start_rem then out[#out + 1] = "padding-inline-start: " .. rem(w.padding_inline_start_rem) end
	local after, one_of = w.padding_inline_end_rem, kind == "one_of"
	if after then out[#out + 1] = (one_of and "--after: " or "padding-inline-end: ") .. (one_of and after == 0 and "0px" or rem(after)) end
	if w.top then out[#out + 1] = "padding-block-start: " .. rem(w.top) end
	if w.bottom then out[#out + 1] = "padding-block-end: " .. rem(w.bottom) end
end

-- Declarations, and blocks for what is inside. first: whether it is the rule itself, not a condition; name: of the rule.
local function said(on, w, name, kind, first)
	--: is(on, Sheet)
	--: is(w, looks.ConditionalStyle)
	--: is(name, String)
	--: is(kind, String)
	--: is(first, Boolean)
	--: returns(List(String), List(String))
	local out, blocks, lay = {}, {}, w.layout
	--: is(out, List(String))
	--: is(blocks, List(String))
	local gap = lay and lay.discriminator == "down" and formatted.CONTAINERS[kind] and (lay.gap_rem or 0) or nil
	if gap then blocks[1] = "& > * + * {\n\tmargin-top: " .. rem(gap) .. ";\n}" end
	if lay and HOLDS[kind] then
		local rule, places = on.look[name], places_of(lay)
		local css = arranged(on, lay, name, not first and rule and rule.layout or nil)
		local inner = {}
		--: is(inner, List(String))
		if on.nested[name] and #places > 0 then
			for _, one in ipairs(places) do inner[#inner + 1] = inner_of(on, kind, one) .. " {\n\tgrid-area: " .. one .. ";\n}" end
			local over, above = over_in(lay), {}
			--: is(above, List(String))
			for one in pairs(over) do above[#above + 1] = one end
			table.sort(above)
			for _, one in ipairs(above) do inner[#inner + 1] = inner_of(on, kind, one) .. " {\n\tgrid-area: " .. (over[one] or one) .. ";\n}" end
		elseif on.nested[name] then
			local all, seen = {}, {}
			--: is(all, List(String))
			--: is(seen, Map(String, Boolean))
			for _, other in ipairs(on.lays[name] or {}) do
				for _, one in ipairs(places_of(other)) do
					if not seen[one] then all[#all + 1], seen[one] = inner_of(on, kind, one), true end
				end
				local above = {}
				--: is(above, List(String))
				for one in pairs(over_in(other)) do above[#above + 1] = one end
				table.sort(above)
				for _, one in ipairs(above) do
					if not seen[one] then all[#all + 1], seen[one] = inner_of(on, kind, one), true end
				end
			end
			if #all > 0 then inner[#inner + 1] = table.concat(all, ", ") .. " {\n\tgrid-area: auto;\n}" end
		end
		local least, wide = {}, wide_in(lay)
		--: is(least, Map(String, Boolean))
		if not first then
			for _, other in ipairs(on.lays[name] or {}) do
				for _, one in ipairs(wide_in(other)) do least[one] = false end
			end
		end
		for _, one in ipairs(wide) do least[one] = true end
		for _, is_wide in ipairs({ true, false }) do
			local all = {}
			--: is(all, List(String))
			for one, said in pairs(least) do
				local selector = inner_of(on, kind, one)
				if said == is_wide and not selector:find("^&") then all[#all + 1] = selector end
			end
			table.sort(all)
			-- Fields say it themselves.
			if #all > 0 then
				inner[#inner + 1] = (":where(& > :is(%s):not(input, textarea, select)) {\n\tmin-width: %s;\n}"):format(table.concat(all, ", "), is_wide and "0" or "auto")
			end
		end
		-- What a look arranges gives way like any picture.
		local plain = on.look[name]
		if (first or not plain or not plain.layout) and (kind == "button" or kind == "link") then inner[#inner + 1] = ":where(& > img) {\n\tmax-width: 100%;\n}" end
		local place = ARRANGES[kind]
		if place then blocks[1] = block(place, css, inner) else
			for _, line in ipairs(css) do out[#out + 1] = line end
			for _, one in ipairs(inner) do blocks[#blocks + 1] = one end
		end
	end
	-- A small one would be larger than its place on the plane with room around nothing.
	if first and kind == "mark" and (w.padding_inline_rem or w.padding_block_rem or w.padding_inline_start_rem or w.padding_inline_end_rem or w.top or w.bottom) then blocks[#blocks + 1] = "&:empty {\n\tpadding: 0;\n}" end
	local area = on.areas[name]
	if first and area then out[#out + 1] = "grid-area: " .. area end
	room_of(w, kind, out)
	if w.min_width_rem then
		local least = rem(w.min_width_rem)
		-- What is above all else is never wider than the window.
		out[#out + 1] = "min-width: " .. (kind == "dialog" and "min(100%, " .. least .. ")" or kind == "menu" and "min(100vw, " .. least .. ")" or least)
	end
	if w.max_width_rem then
		local most = rem(w.max_width_rem)
		out[#out + 1] = "max-width: " .. (kind == "picture" and "min(100%, " .. most .. ")" or most)
		-- A limit with a percentage doesn't count for the width of the column (CSS Sizing 3, section 5.2.2), so that can be wider than the picture.
		if first and kind == "picture" and on.fits[name] then out[#out + 1] = "justify-self: center" end
		if kind == "menu" then out[#out + 1] = "--most: " .. most end
	end
	if w.min_height_rem then out[#out + 1] = "min-height: " .. rem(w.min_height_rem) end
	if w.max_height_rem then
		local high = "max-height: " .. rem(w.max_height_rem)
		-- What the page is about is as long as it is.
		if kind == "table" then blocks[#blocks + 1] = "&:where(:not(:is(main, section) > *)) {\n\t" .. high .. ";\n}"
		else
			out[#out + 1] = high
			if kind ~= "field" then out[#out + 1] = SCROLLS[kind] and "overflow: auto" or "overflow: clip" end
			if SCROLLS[kind] then out[#out + 1] = "align-content: start" end
		end
	end
	if w.size then out[#out + 1] = "font-size: calc(var(--font-size, 1) * " .. rem(w.size) .. ")" end
	if w.weight then out[#out + 1] = ("font-weight: %d"):format(w.weight) end
	if w.color then out[#out + 1] = "color: " .. color(on, w.color) end
	local halo = w.text_halo
	if halo then
		local one = ("0 0 %sem %s"):format(plain_number(halo.width_em * 1.5), color(on, halo.color))
		-- One of them is too faint.
		out[#out + 1] = "text-shadow: " .. (halo.width_em > 0 and times(one .. ", ", 3) .. one or "none")
	end
	if w.selected then out[#out + 1] = "--chosen-text: " .. color(on, w.selected) end
	if w.selected_line then out[#out + 1] = "--chosen-text-line: " .. color(on, w.selected_line) end
	if w.align then
		-- CSS's own start and end go by the language of each text. The direction counts no more than the rule itself, as
		-- another rule may say something else later.
		out[#out + 1] = "text-align: " .. (w.align == "center" and "center" or w.align == "end" and "right" or "left")
		if w.align ~= "center" then blocks[#blocks + 1] = "&:where(:dir(rtl)) {\n\ttext-align: " .. (w.align == "end" and "left" or "right") .. ";\n}" end
	end
	if w.fill then out[#out + 1] = ((on.layered or kind == "one_of") and "background-color: " or "background: ") .. color(on, w.fill) end
	if w.background_layers or first and on.under and kind == "top" then layers_of(on, w.background_layers or {}, kind, out)
	-- What it inherits from the page would lie over its own color.
	elseif kind == "top" and w.fill and on.page_layers > 0 and not on.under and (first or most_layers(on.look.top) == 0) then out[#out + 1] = "background-image: none" end
	if kind == "top" and w.fill and on.under then out[#out + 1] = "--page-image: none" end
	if w.line then out[#out + 1] = "border: 1px solid " .. color(on, w.line) end
	if w.corner_radius_rem then out[#out + 1] = "border-radius: " .. rem(w.corner_radius_rem) end
	if w.ring == looks.NONE then out[#out + 1] = "outline: none"
	elseif w.ring then
		out[#out + 1] = "outline: 2px solid " .. color(on, w.ring)
		out[#out + 1] = "outline-offset: -2px"
	end
	if w.shadows then out[#out + 1] = "box-shadow: " .. shadows_of(on, w.shadows) end
	if w.solid then out[#out + 1] = "opacity: " .. plain_number(w.solid) end
	if w.turned then out[#out + 1] = "rotate: " .. plain_number(w.turned) .. "deg" end
	if w.scaled then out[#out + 1] = "scale: " .. plain_number(w.scaled) end
	if w.blend then out[#out + 1] = "mix-blend-mode: " .. w.blend:gsub("_", "-") end
	if w.clip_shape then out[#out + 1] = "clip-path: " .. cut_of(w.clip_shape) end
	if w.front then
		if kind ~= "dialog" and kind ~= "menu" then out[#out + 1] = "position: relative" end
		out[#out + 1] = "isolation: isolate"
		local over = { 'content: ""', "position: absolute", "inset: 0", "z-index: 1", "border-radius: inherit", "pointer-events: none" }
		--: is(over, List(String))
		layers_of(on, w.front, "front", over)
		blocks[#blocks + 1] = block("&::before", over, {})
	end
	return out, blocks
end


local function written(on, name, kind, conditions)
	--: is(on, Sheet)
	--: is(name, String)
	--: is(kind, String)
	--: is(conditions, List(Condition))
	--: returns(Optional(String))
	local rule = on.look[name] or {}
	--: is(rule, looks.Rule)
	local declarations, blocks = said(on, looks.get_declarations(rule), name, kind, true)
	for _, c in ipairs(conditions) do
		local w, inner, within = c.when, "", c.when.ancestor_style_name
		local own, more = said(on, w, name, kind, false)
		if within then
			inner = (":where(%s%s) &"):format(selector_of(on, within), state_of(w, ELEMENTS[within] and within or on.kinds[within] or ""))
		else
			local state = state_of(w, kind)
			inner = state == "" and "" or c.weak and ("&:where(%s)"):format(state) or "&" .. state
		end
		local media, text = media_of(w), nil
		if inner ~= "" then
			text = block(inner, own, more)
			if media ~= "" then text = block("@media " .. media, {}, { text }) end
		elseif media ~= "" then text = block("@media " .. media, own, more)
		else
			-- It always holds.
			text = block("&", own, more)
		end
		if #own + #more > 0 then blocks[#blocks + 1] = text end
	end
	if #declarations + #blocks == 0 then return nil end
	return block(selector_of(on, name), declarations, blocks)
end

-- Of how many rows of a table what is in them is looked at, for rules that nothing else has: any row can hold other things.
local ROWS = 100

-- Which rules lie over which kinds, in the order of the description, and what else has to be told apart.
--: Use = { name = String, kinds = List(String) }
local function uses_of(page)
	--: is(page, things.Page)
	--: returns(List(Use), Has)
	local has = { formatted_texts = false, heading_levels = false, menus = false, checks = false, lines = false, planes = false, ranges = false }
	--: is(has, Has)
	local uses, by = {}, {}
	--: is(uses, List(Use))
	--: is(by, Map(String, Use))
	local function use(look, kind)
		--: is(look, Optional(looks.Rule))
		--: is(kind, String)
		--: returns()
		local name = look and look.name
		if not name or ELEMENTS[name] then return end
		local known = by[name]
		if not known then
			known = { name = name, kinds = {} }
			--: is(known, Use)
		end
		for _, one in ipairs(known.kinds) do
			if one == kind then return end
		end
		known.kinds[#known.kinds + 1] = kind
		if not by[name] then uses[#uses + 1], by[name] = known, known end
	end
	local function walk(el)
		--: is(el, things.PageElement)
		--: returns()
		local spread = el.discriminator == "one_of" and things.is_spread(el, page.style_sheet)
		use(el.style_rule, spread and "choices" or el.discriminator)
		if el.discriminator == "group" then
			has.menus = has.menus or el.menu ~= nil
			for _, child in ipairs(el.children) do walk(child) end
		elseif el.discriminator == "table" then
			use(el.row_look, "row")
			has.menus = has.menus or el.menu ~= nil
			local source = el.source
			local function use_cells(cells)
				--: is(cells, List(things.Cell))
				--: returns()
				for _, cell in ipairs(cells) do
					use(cell.style_rule, "cell")
					local inside = cell.page_element
					if inside then walk(inside) end
				end
			end
			for i = 1, math.min(ROWS, source.count()) do
				local id = source.key_at(i)
				if id then use_cells(el.row(id, false)) end
			end
			use_cells(el.like or {})
		elseif el.discriminator == "unfold" then walk(el.inside)
		elseif el.discriminator == "formatted_text" then has.formatted_texts, has.heading_levels = true, true
		elseif el.discriminator == "heading" then has.heading_levels = has.heading_levels or (el.heading_level or 1) > 1
		elseif el.discriminator == "button" then has.menus = has.menus or el.menu ~= nil
		elseif el.discriminator == "plane" then
			has.planes = true
			for _, mark in ipairs(el.marks or {}) do use(mark.style_rule, "mark") end
		elseif el.discriminator == "range" then has.ranges = true
		elseif el.discriminator == "field" then has.lines = has.lines or el.field.edited_text.multiline
		else has.checks = has.checks or spread or el.discriminator == "check" end
	end
	for _, el in ipairs(page.top) do walk(el) end
	walk(page.main)
	local side = page.sidebar
	if side then walk(side) end
	for _, dialog in ipairs(page.dialogs or {}) do
		use(dialog.style_rule, "dialog")
		for _, el in ipairs(dialog.children) do walk(el) end
	end
	return uses, has
end

local function says_ring(rule)
	--: is(rule, Optional(looks.Rule))
	--: returns(Boolean)
	if not rule then return false end
	if rule.ring then return true end
	for _, w in ipairs(rule.conditional_styles or {}) do
		if w.ring then return true end
	end
	return false
end

-- The same look, where what a browser does to show the focus (BASE) is said again if something else in it would hide it, and
-- taken away where the look has another way.
local function with_focus(look, uses)
	--: is(look, looks.Sheet)
	--: is(uses, List(Use))
	--: returns(looks.Sheet)
	local out = {}
	--: is(out, looks.Sheet)
	for name, rule in pairs(look) do out[name] = rule end
	-- ring: what is there instead of what a browser does, if the rule has none
	local function other(name, rule, usual, ring)
		--: is(name, String)
		--: is(rule, looks.Rule)
		--: is(usual, Optional(looks.Shown))
		--: is(ring, Optional(looks.Color))
		--: returns()
		local new = looks.merge_rules(rule, nil)
		new.name = name
		if usual then
			local when = {}
			--: is(when, List(looks.ConditionalStyle))
			for i, w in ipairs(rule.conditional_styles or {}) do when[i] = w end
			table.insert(when, usual.at, usual.when)
			new.conditional_styles = when
		elseif not new.ring then new.ring = ring or looks.NONE end
		out[name] = new
	end
	for kind in pairs(looks.TAKES) do
		local rule = look[kind]
		if rule then
			local usual = looks.focus(kind, rule, nil)
			if not usual then other(kind, rule, nil, nil)
			elseif says_ring(rule) then other(kind, rule, { when = usual.when, at = #(rule.conditional_styles or {}) + 1 }, nil) end
		end
	end
	for _, use in ipairs(uses) do
		local rule, kind = look[use.name], use.kinds[1] or ""
		if rule and looks.TAKES[kind] then
			local usual = looks.focus(kind, look[kind], rule)
			if usual and says_ring(rule) then other(use.name, rule, usual, nil)
			elseif not usual and looks.focus(kind, look[kind], nil) then
				-- What the kind says of the focus was for those that have no way of their own.
				local under = look[kind]
				other(use.name, rule, nil, under and under.ring)
			end
		end
	end
	return out
end

local function has_frame(layers)
	--: is(layers, Optional(List(looks.Layer)))
	--: returns(Boolean)
	local last = layers and layers[#layers]
	return last ~= nil and looks.is_frame(last)
end

-- Whether the page can be seen beside the top, or at its corners.
local function leaves_room(top)
	--: is(top, Optional(looks.Rule))
	--: returns(Boolean)
	if not top then return false end
	if top.max_width_rem or top.corner_radius_rem then return true end
	for _, w in ipairs(top.conditional_styles or {}) do
		if w.max_width_rem or w.corner_radius_rem then return true end
	end
	return false
end

-- What the page is about is scrolled behind the top, also where that doesn't reach.
-- After the selector of the page.
local COVER = [=[
 {
	display: grid;
	grid-template: auto 1fr / 100%;

	&::before {
		content: "";
		grid-area: 1 / 1 / 2 / -1;
		position: sticky;
		top: 0;
		z-index: 1;
		background: inherit;
	}
}

header {
	grid-area: 1 / 1 / 2 / -1;
}]=]

local function no_pictures() return nil end
--: is(no_pictures, Pictures)

function M.css(page, pictures, within)
	--: is(page, things.Page)
	--: is(pictures, Optional(Pictures))
	--: is(within, Optional(String))
	--: returns(String)
	local uses, has = uses_of(page)
	local sheet, used = looks.sheet(page.style_sheet), {}
	--: is(used, Map(String, Boolean))
	for _, use in ipairs(uses) do used[use.name] = true end
	local later = {}
	--: is(later, List(String))
	for name, rule in pairs(sheet) do
		if not ELEMENTS[name] and not used[name] and rule.element_kind then later[#later + 1] = name end
	end
	table.sort(later)
	for _, name in ipairs(later) do
		local rule = sheet[name]
		local kind = rule and rule.element_kind
		if kind then uses[#uses + 1] = { name = name, kinds = { kind } } end
	end
	local look = with_focus(sheet, uses)
	if has.planes and not look.draft then look.draft = looks.DRAFT end
	local on = { look = look, colors = {}, known = {}, areas = {}, fits = {}, nested = {}, lays = {}, kinds = {}, elements = elements_of(has), pictures = pictures or no_pictures,
		layered = false, framed = false, page_layers = most_layers(look.page), under = false }
	--: is(on, Sheet)
	if within then on.elements.page = "&" end
	on.under = on.page_layers > 0 and most_layers(look.top) > 0 and not (look.top and look.top.fill)
	for name, rule in pairs(look) do
		if ELEMENTS[name] then looks.validate_rule(name, rule) end
	end
	for _, use in ipairs(uses) do
		for _, kind in ipairs(use.kinds) do looks.validate_rule(kind, looks.merge_rules(look[kind], look[use.name])) end
	end
	if has.formatted_texts then formatted.validate_sheet(look) end
	local main = page.main
	if main.discriminator == "table" then
		local own = main.style_rule and main.style_rule.name
		looks.validate_rule("main", looks.merge_rules(look.table, own and look[own]))
	else end
	local conditions = {}
	--: is(conditions, Map(String, List(Condition)))
	for name, rule in pairs(look) do
		local all, ways = {}, {}
		--: is(all, List(Condition))
		--: is(ways, List(lays.LayoutStyle))
		local lay = rule.layout
		if lay then ways[1] = lay end
		on.layered, on.framed = on.layered or rule.background_layers ~= nil, on.framed or has_frame(rule.background_layers)
		for _, w in ipairs(rule.conditional_styles or {}) do
			local condition = condition_of(w)
			on.layered, on.framed = on.layered or w.background_layers ~= nil, on.framed or has_frame(w.background_layers)
			if w.usual and ELEMENTS[name] then condition.weak, condition.selectors = true, 1 end
			all[#all + 1] = condition
			if w.layout then ways[#ways + 1] = w.layout end
		end
		conditions[name], on.lays[name] = all, ways
	end
	-- What lies over the rule of a kind can have its arrangements, too.
	for _, use in ipairs(uses) do
		on.kinds[use.name] = use.kinds[1]
		local own = on.lays[use.name] or {}
		for _, kind in ipairs(use.kinds) do
			for _, lay in ipairs(on.lays[kind] or {}) do own[#own + 1] = lay end
		end
	end
	for name, ways in pairs(on.lays) do
		local rule = look[name]
		-- Without one of its own, what is in it stands one below the other.
		local pictures, others = 0, not (rule and rule.layout)
		for _, lay in ipairs(ways) do
			local places = places_of(lay)
			if #places == 0 then others = true end
			for _, one in ipairs(places) do
				pictures = pictures + 1
				-- The rule of a kind holds in every arrangement.
				if ELEMENTS[one] or PARTS[on.kinds[name] or name] then others = true end
			end
		end
		on.nested[name] = others and pictures > 0
	end
	for name, ways in pairs(on.lays) do
		for _, lay in ipairs(on.nested[name] and {} or ways) do
			for _, one in ipairs(places_of(lay)) do on.areas[one] = one end
			for one, under in pairs(over_in(lay)) do on.areas[one] = under end
			for _, one in ipairs(fitted_in(lay)) do on.fits[one] = true end
		end
	end
	for _, all in pairs(conditions) do settle(all) end
	-- A named rule lies over that of a kind, so its conditions win over those, however many selectors they have.
	local changed = true
	while changed do
		changed = false
		for _, use in ipairs(uses) do
			for _, kind in ipairs(use.kinds) do
				for _, c in ipairs(conditions[kind] or {}) do
					for _, later in ipairs(conditions[use.name] or {}) do
						if not c.weak and c.selectors > (later.weak and 0 or later.selectors) and clash(c.when, later.when) then
							c.weak, changed = true, true
						end
					end
				end
				settle(conditions[kind] or {})
			end
		end
	end
	-- But the conditions of the kind win over what it says without one. Those that count too little for that are said again
	-- in it, and so are later ones that have to win over these.
	for _, use in ipairs(uses) do
		local rule = look[use.name] or {}
		--: is(rule, looks.Rule)
		local base, taken = looks.get_declarations(rule), {}
		--: is(taken, List(Condition))
		local has_usual = false
		for _, w in ipairs(rule.conditional_styles or {}) do has_usual = has_usual or w.usual == true end
		for _, kind in ipairs(use.kinds) do
			for _, c in ipairs(conditions[kind] or {}) do
				-- How the focus is shown if nobody says it only wins over what the kind says, if the rule has a way of its own.
				local again = not c.when.usual and (c.weak or c.selectors == 0) and clash(c.when, base)
				if not c.when.usual or not has_usual and looks.focus(kind, page.style_sheet[kind], page.style_sheet[use.name]) then
					for _, before in ipairs(taken) do again = again or clash(c.when, before.when) end
				end
				if again then
					if #use.kinds > 1 then error(use.name .. " lies over several kinds, whose conditions a page can't tell apart", 0) end
					taken[#taken + 1] = condition_of(c.when)
				end
			end
		end
		for _, c in ipairs(conditions[use.name] or {}) do taken[#taken + 1] = c end
		settle(taken)
		conditions[use.name] = taken
	end
	local rules = {}
	--: is(rules, List(String))
	for _, kind in ipairs(KINDS) do
		local all = conditions[kind]
		if all then rules[#rules + 1] = written(on, kind, kind, all) end
	end
	for _, use in ipairs(uses) do rules[#rules + 1] = written(on, use.name, use.kinds[1] or "", conditions[use.name] or {}) end
	if leaves_room(look.top) then rules[#rules + 1] = (within and "&" or "body") .. (page.sidebar and (COVER:gsub("\tgrid%-template: auto 1fr / 100%%;\n", "")) or COVER) end
	if #on.colors > 0 then table.insert(rules, 1, block(within and "&" or ":root", on.colors, {})) end
	-- `:where` doesn't count, so what wins in BASE and in the look stays the same.
	if within then return block(":where(" .. within .. ")", {}, rules) .. "\n" end
	return table.concat(rules, "\n\n") .. "\n"
end

return M
