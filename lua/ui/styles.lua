-- Creates the CSS for the style sheet of a page (ui.style_sheets), in a form that is similar to handwritten CSS. ui.window_styles
-- implements the same properties for windows. ui.page uses this module.
local object_fit_css = require("ui.object_fit_css")
local layout_styles = require("ui.lays")
local style_sheets = require("ui.style_sheets")
local control_symbols = require("ui.control_symbols")
local markup = require("ui.markup")
local page_description = require("ui.page_description")
local layout_interface = require("ui.layouts.layout_interface")

local M = {}

local format_rem, format_number, format_percentage = layout_interface.format_rem, layout_interface.format_number, layout_interface.format_percentage



--: local Pictures = object_fit_css.GetPictureResource

local DOWN_POLYGON, RIGHT_POLYGON, LEFT_POLYGON = control_symbols.format_css_polygon(control_symbols.get_symbol("down", false)), control_symbols.format_css_polygon(control_symbols.get_symbol("beside", false)), control_symbols.format_css_polygon(control_symbols.get_symbol("beside", true))
local TICK_POLYGON, DASH_POLYGON = control_symbols.format_css_polygon(control_symbols.get_symbol("tick", false)), control_symbols.format_css_polygon(control_symbols.get_symbol("dash", false))

-- The CSS that is the same for all pages. It only removes differences between browsers and windows, and contains no design. The sizes are
-- those of ui.window_renderer.
-- There is one exception: if a group is as wide as the preferred width of a field inside, the padding of the field is added to the 12em,
-- and Firefox uses the width of 20 letters, because it doesn't support `contain` for fields.
M.BASE_CSS = [[
@layer base {
	*, ::before, ::after { box-sizing: border-box; }
	body, h1, p, pre, td, menu, fieldset, dialog, figure { margin: 0; padding: 0; border: 0; }
	/* Browsers don't agree on what a fieldset does with more height than it needs. */
	fieldset, dialog, menu { align-content: start; }
	fieldset { min-inline-size: auto; }
	html { text-align: left; font-family: system-ui, sans-serif; }
	html:dir(rtl) { text-align: right; }
	h1, p, pre, td, li, a, span, button, input, textarea, select, summary { unicode-bidi: plaintext; }
	h1, button, input, textarea, select { font: inherit; }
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
	h1, p, pre, td, a, span, button, summary { overflow-wrap: break-word; white-space: pre-wrap; }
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
		&:checked::before, &.mixed::before { background: currentcolor; clip-path: ]] .. TICK_POLYGON .. [[; }
		&.mixed::before { clip-path: ]] .. DASH_POLYGON .. [[; }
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
		clip-path: ]] .. DOWN_POLYGON .. [[;
	}
	details:not([open]) > summary::before { clip-path: ]] .. RIGHT_POLYGON .. [[; }
	details:not([open]) > summary:dir(rtl)::before { clip-path: ]] .. LEFT_POLYGON .. [[; }
	details:not([open])::details-content { display: none; }

	menu { list-style: none; }
	li { display: grid; grid-template-columns: 100%; }
	[aria-haspopup="menu"]::after, [aria-checked]::after { margin-inline-start: auto; }
	menu [aria-haspopup="menu"]::after { clip-path: ]] .. RIGHT_POLYGON .. [[; }
	menu [aria-haspopup="menu"]:dir(rtl)::after { clip-path: ]] .. LEFT_POLYGON .. [[; }
	[aria-checked]::after { width: .75em; height: .75em; clip-path: ]] .. TICK_POLYGON .. [[; }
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
}
]]

-- The kinds that can have a rule with their name, in the order of the CSS.
local ELEMENT_KINDS = { "page", "top", "heading", "text", "picture", "link", "button", "field", "check", "box", "one_of", "choices", "range", "meter", "unfold", "summary",
	"group", "table", "row", "cell", "plane", "mark", "draft", "dialog", "menu", "item", "separator" }
--: is(ELEMENT_KINDS, List(String))
local SELECTORS_BY_KIND = { page = "body", top = "header", heading = "h1", text = "p", picture = "img", link = "a", button = "button", field = "input", check = "label",
	box = "label > input", one_of = "select", choices = "fieldset", range = '[type="range"]', meter = '[role="meter"]', unfold = "details", summary = "summary", group = "div", plane = "figure", mark = "figure > span > span", draft = "figure > span > b", table = "table", row = "tr",
	cell = "td", dialog = "dialog", menu = "menu", item = "menu button", separator = 'menu > [role="separator"]' }
--: is(SELECTORS_BY_KIND, Map(String, String))
-- The selectors of some kinds depend on whether the page contains other elements that use the same HTML element.
--: PageFeatures = { has_menus = Boolean, has_checkboxes = Boolean, has_multiline_fields = Boolean, has_planes = Boolean, has_sliders = Boolean }
local function create_selectors_by_kind(page_features)
	--: is(page_features, PageFeatures)
	--: returns(Map(String, String))
	local out = {}
	--: is(out, Map(String, String))
	for kind, element in pairs(SELECTORS_BY_KIND) do out[kind] = element end
	if page_features.has_menus then out.button = "button:where(:not(menu *))" end
	if page_features.has_checkboxes or page_features.has_sliders then out.field = 'input:where(:not([type="checkbox"], [type="radio"], [type="range"]))' end
	if page_features.has_planes then out.picture = "img:where(:not(figure *))" end
	if page_features.has_multiline_fields then out.field = ":is(" .. (out.field or "") .. ", textarea)" end
	return out
end

-- The parts of elements of these kinds that a layout can place besides those from the page description.
local BUTTON_PART_SELECTORS = { picture = "img", text = "span", mark = "&::after" }
--: is(BUTTON_PART_SELECTORS, Map(String, String))
local PART_SELECTORS_BY_KIND = { button = BUTTON_PART_SELECTORS, link = BUTTON_PART_SELECTORS, check = { box = "input", text = "span" }, unfold = { summary = "summary", inside = "&::details-content" },
	choices = { check = "label" } }
--: is(PART_SELECTORS_BY_KIND, Map(String, Map(String, String)))

-- Where the layout of these kinds is defined, if not in the rule itself. For example, `display` in the rule of a dialog would make it
-- visible while it's closed.
local LAYOUT_SELECTORS_BY_KIND = { table = "tbody", dialog = "&:where([open])", menu = "&:where(:popover-open)", button = "&:where(:has(> img))", link = "&:where(:has(> img))" }
--: is(LAYOUT_SELECTORS_BY_KIND, Map(String, String))
-- The kinds whose rule arranges the elements inside.
local KINDS_WITH_LAYOUT = { top = true, group = true, table = true, row = true, menu = true, dialog = true, unfold = true, choices = true, check = true, button = true, link = true }
--: is(KINDS_WITH_LAYOUT, Map(String, Boolean))
-- The kinds that scroll if there isn't enough space for their content, except where the browser does that anyway.
local SCROLLING_KINDS = { plane = true, top = true, group = true, dialog = true, menu = true, table = true }
--: is(SCROLLING_KINDS, Map(String, Boolean))
-- The kinds that always show the focus, as in ui.window_styles.
local ALWAYS_SHOWS_FOCUS = { field = true, item = true }
--: is(ALWAYS_SHOWS_FOCUS, Map(String, Boolean))
-- The kinds that count as focused if an element inside has the focus.
local CONTAINER_KINDS = { plane = true, group = true, table = true, cell = true, dialog = true, unfold = true, choices = true }
--: is(CONTAINER_KINDS, Map(String, Boolean))

-- Returns what some properties affect. If two sets have something in common, they can't both apply.
local function list_affected_properties(declarations)
	--: is(declarations, style_sheets.ConditionalStyle)
	--: returns(Map(String, Boolean))
	return { layout = declarations.layout ~= nil, padding_inline = (declarations.padding_inline_rem or declarations.padding_inline_start_rem or declarations.padding_inline_end_rem) ~= nil, padding_block = (declarations.padding_block_rem or declarations.padding_top_rem or declarations.padding_bottom_rem) ~= nil,
		min_width = declarations.min_width_rem ~= nil, max_width = declarations.max_width_rem ~= nil, min_height = declarations.min_height_rem ~= nil, max_height = declarations.max_height_rem ~= nil, font_size = declarations.font_size_rem ~= nil,
		font_weight = declarations.font_weight ~= nil, text_color = declarations.text_color ~= nil, text_halo = declarations.text_halo ~= nil, selected_text = (declarations.selected_text_background_color or declarations.selected_text_outline_color) ~= nil, text_align = declarations.text_align ~= nil, background_color = declarations.background_color ~= nil, border_color = declarations.border_color ~= nil,
		corner_radius = declarations.corner_radius_rem ~= nil, outline_color = declarations.outline_color ~= nil, background_layers = declarations.background_layers ~= nil, foreground_layers = declarations.foreground_layers ~= nil, shadows = declarations.shadows ~= nil,
		opacity = declarations.opacity ~= nil, rotation = declarations.rotation_degrees ~= nil, scale = declarations.scale ~= nil, blend_mode = declarations.blend_mode ~= nil, clip_shape = declarations.clip_shape ~= nil }
end

local function do_declarations_conflict(declarations, other_declarations)
	--: is(declarations, style_sheets.ConditionalStyle)
	--: is(other_declarations, style_sheets.ConditionalStyle)
	--: returns(Boolean)
	local affected_properties = list_affected_properties(other_declarations)
	for what, said in pairs(list_affected_properties(declarations)) do
		if said and affected_properties[what] then return true end
	end
	return false
end

-- A condition that is being converted to CSS. has_zero_specificity: write it so that it only has the specificity of the rule itself, so
-- that a later one can take precedence. selector_count: how many of its selectors have specificity.
--: SelectorCondition = { conditional_style = style_sheets.ConditionalStyle, has_zero_specificity = Boolean, selector_count = Number }

local function create_condition(conditional_style)
	--: is(conditional_style, style_sheets.ConditionalStyle)
	--: returns(SelectorCondition)
	local count = 0
	for _, one in ipairs({ conditional_style.is_hovered or false, conditional_style.is_pressed or false, conditional_style.is_selected_or_checked or false, conditional_style.is_focused or false, conditional_style.is_open or false, conditional_style.is_disabled or false, conditional_style.state_name ~= nil }) do
		if one and not conditional_style.ancestor_style_name then count = count + 1 end
	end

	return { conditional_style = conditional_style, has_zero_specificity = false, selector_count = count }
end

-- In CSS, the condition with more selectors takes precedence, but in a style sheet, the later one does. If a later condition would lose,
-- the earlier one gets no specificity. This can make the same necessary for another one, so repeat it.
local function weaken_conflicting_conditions(conditions)
	--: is(conditions, List(SelectorCondition))
	--: returns()
	local changed = true
	while changed do
		changed = false
		for j, later in ipairs(conditions) do
			for i = 1, j - 1 do
				local earlier = conditions[i]
				if earlier and not earlier.has_zero_specificity and earlier.selector_count > (later.has_zero_specificity and 0 or later.selector_count) and do_declarations_conflict(earlier.conditional_style, later.conditional_style) then
					earlier.has_zero_specificity, changed = true, true
				end
			end
		end
	end
end

-- Selectors for selected or checked elements of kinds that don't use the common one.
local SELECTED_SELECTORS_BY_KIND = { mark = ".is-chosen", item = '[aria-checked="true"]', check = ":has(:checked)", box = ":checked" }
--: is(SELECTED_SELECTORS_BY_KIND, Map(String, String))
local DISABLED_SELECTORS_BY_KIND = { item = '[aria-disabled="true"]', check = ":has(:disabled)" }
--: is(DISABLED_SELECTORS_BY_KIND, Map(String, String))
-- What a button or an item opens comes directly after it.
local OPEN_SELECTORS_BY_KIND = { button = ":has(+ :popover-open)", item = ":has(+ :popover-open)", one_of = ":open", unfold = "[open]", summary = ":is([open] > *)" }
--: is(OPEN_SELECTORS_BY_KIND, Map(String, String))
-- For kinds that can't open anything.
local NEVER_MATCHING_SELECTOR = ":not(*)"
-- Selectors for an option of a one_of with should_show_all_options.
local RADIO_SELECTORS_BY_KIND = { check = ':has([type="radio"])', box = '[type="radio"]' }
--: is(RADIO_SELECTORS_BY_KIND, Map(String, String))

local function format_state_selector(conditional_style, kind)
	--: is(conditional_style, style_sheets.ConditionalStyle)
	--: is(kind, String)
	--: returns(String)
	local state = conditional_style.state_name
	return (state and (state == "one" and RADIO_SELECTORS_BY_KIND[kind] or "." .. state) or "") .. (conditional_style.is_disabled and (DISABLED_SELECTORS_BY_KIND[kind] or ':is(:disabled, [aria-disabled="true"])') or "")
		.. (conditional_style.is_open and (OPEN_SELECTORS_BY_KIND[kind] or NEVER_MATCHING_SELECTOR) or "") .. (conditional_style.is_selected_or_checked and (SELECTED_SELECTORS_BY_KIND[kind] or '[aria-selected="true"]') or "") .. (conditional_style.is_hovered and ":hover" or "") .. (conditional_style.is_pressed and ":active" or "")
		.. (conditional_style.is_focused and (CONTAINER_KINDS[kind] and ":focus-within" or ALWAYS_SHOWS_FOCUS[kind] and ":focus" or kind == "check" and ":has(:focus-visible)" or ":focus-visible") or "")
end

local function format_media_query(conditional_style)
	--: is(conditional_style, style_sheets.ConditionalStyle)
	--: returns(String)
	local all = {}
	--: is(all, List(String))
	if conditional_style.page_width_from_rem then all[#all + 1] = ("(width >= %s)"):format(format_rem(conditional_style.page_width_from_rem)) end
	if conditional_style.page_width_below_rem then all[#all + 1] = ("(width < %s)"):format(format_rem(conditional_style.page_width_below_rem)) end
	if conditional_style.prefers_dark_colors then all[#all + 1] = "(prefers-color-scheme: dark)" end
	if conditional_style.prefers_reduced_motion then all[#all + 1] = "(prefers-reduced-motion: reduce)" end
	if conditional_style.has_no_hover then all[#all + 1] = "(hover: none)" end
	return table.concat(all, " and ")
end



-- area_by_style_name: the grid area of rules whose name is an area, or that overlay one (`over` in ui.layouts.grid_areas).
-- has_nested_areas_by_name: the rules in which only some of the layouts have areas, so that the name of an area only applies to these.
-- layout_styles_by_name: all layouts that elements with a rule can have. selectors_by_kind: from create_selectors_by_kind().
-- has_background_layers: an element has more than a color as its background. has_nine_patch_layers: one of these is a nine-patch picture.
-- max_page_layer_count: the largest number of background layers of the page. can_page_show_through_header: they can be visible behind those
-- of the header.
--: CssWriterState = {
--:   style_sheet = style_sheets.StyleSheet, color_declarations = List(String), color_values_by_name = Map(String, Number), area_by_style_name = Map(String, String), is_centered_by_name = Map(String, Boolean),
--:   has_nested_areas_by_name = Map(String, Boolean), layout_styles_by_name = Map(String, List(layout_styles.LayoutStyle)), kind_by_style_name = Map(String, String),
--:   selectors_by_kind = Map(String, String), get_picture_resource = Pictures, has_background_layers = Boolean, has_nine_patch_layers = Boolean, max_page_layer_count = Number, can_page_show_through_header = Boolean,
--: }

local function get_selector(state, name)
	--: is(state, CssWriterState)
	--: is(name, String)
	--: returns(String)
	return state.selectors_by_kind[name] or "." .. name
end

-- Returns the selector for the elements with a name in a layout of a kind.
local function get_part_selector(state, kind, name)
	--: is(state, CssWriterState)
	--: is(kind, String)
	--: is(name, String)
	--: returns(String)
	local parts = PART_SELECTORS_BY_KIND[kind]
	return parts and parts[name] or get_selector(state, name)
end

local function format_color(state, given_color)
	--: is(state, CssWriterState)
	--: is(given_color, style_sheets.Color)
	--: returns(String)
	if given_color == style_sheets.INK then return "currentcolor" elseif given_color == style_sheets.NONE then return "transparent" end
	local known = state.color_values_by_name[given_color.name]
	if known and known ~= given_color.value then error("two colors are called " .. given_color.name, 0) end
	if not known then
		local said = ("--%s: %s"):format(given_color.name, style_sheets.format_hex_color(given_color.value))
		state.color_values_by_name[given_color.name], state.color_declarations[#state.color_declarations + 1] = given_color.value, said
	end
	return "var(--" .. given_color.name .. ")"
end

local function format_pair_declaration(property, first_value, second_value)
	--: is(property, String)
	--: is(first_value, String)
	--: is(second_value, String)
	--: returns(String)
	return property .. ": " .. (first_value == second_value and first_value or first_value .. " " .. second_value)
end

-- Returns the names of the areas of a layout, each once.
local function list_area_names(layout_style)
	--: is(layout_style, Optional(layout_styles.LayoutStyle))
	--: returns(List(String))
	local names, seen = {}, {}
	--: is(names, List(String))
	--: is(seen, Map(String, Boolean))
	if not layout_style or layout_style.discriminator ~= "places" then return names end
	for _, line in ipairs(layout_style.area_names_by_row) do
		for _, name in ipairs(line) do
			-- A point stands for an empty area.
			if name ~= "." and not seen[name] then names[#names + 1], seen[name] = name, true end
		end
	end
	return names
end

-- Returns the names of the elements that overlay an area, with the name of the area.
local function get_overlay_areas(layout_style)
	--: is(layout_style, Optional(layout_styles.LayoutStyle))
	--: returns(Map(String, String))
	return layout_style and layout_style.discriminator == "places" and layout_style.area_by_overlay_name or {}
end

local function is_flexible_column(column_size)
	--: is(column_size, Optional(layout_interface.ColumnSize))
	--: returns(Boolean)
	if column_size and column_size.discriminator == "share" then return true else return false end
end
local function is_content_sized_column(column_size)
	--: is(column_size, Optional(layout_interface.ColumnSize))
	--: returns(Boolean)
	if column_size and column_size.discriminator == "fit" then return true else return false end
end
-- Returns the areas in a column that is as wide as its content, between two columns that share the remaining space.
local function list_centered_area_names(layout_style)
	--: is(layout_style, layout_styles.LayoutStyle)
	--: returns(List(String))
	local out = {}
	--: is(out, List(String))
	if layout_style.discriminator ~= "places" then return out end
	for _, line in ipairs(layout_style.area_names_by_row) do
		for i, name in ipairs(line) do
			if name ~= "." and is_flexible_column(layout_style.columns[i - 1]) and is_content_sized_column(layout_style.columns[i]) and is_flexible_column(layout_style.columns[i + 1]) then out[#out + 1] = name end
		end
	end
	return out
end

-- Returns the areas that span several columns, at least one of which shares the remaining space. Browsers disagree on whether the padding
-- of their content counts for the width of the columns, unless their minimum width is set.
local function list_spanning_area_names(layout_style)
	--: is(layout_style, Optional(layout_styles.LayoutStyle))
	--: returns(List(String))
	local out = {}
	--: is(out, List(String))
	if not layout_style or layout_style.discriminator ~= "places" then return out end
	for _, name in ipairs(list_area_names(layout_style)) do
		local from, to, share = nil, 0, false
		--: is(from, Optional(Number))
		for _, line in ipairs(layout_style.area_names_by_row) do
			for c, one in ipairs(line) do
				if one == name then from, to = math.min(from or c, c), math.max(to, c) end
			end
		end
		for c = from or 1, to do
			local column = layout_style.columns[c]
			share = share or column ~= nil and column.discriminator == "share"
		end
		if share and to > (from or 1) then out[#out + 1] = name end
	end
	return out
end

-- Another layout of the same elements can set these properties. If this one doesn't set them, it has to reset them.
local DEFAULT_LAYOUT_VALUES = { gap = "0", ["align-items"] = "normal", ["grid-template"] = "none", ["grid-template-columns"] = "none" }
--: is(DEFAULT_LAYOUT_VALUES, Map(String, String))
-- The kinds that BASE_CSS arranges in a line with a gap.
local KINDS_WITH_FLEX_LAYOUT = { button = true, link = true, check = true }
--: is(KINDS_WITH_FLEX_LAYOUT, Map(String, Boolean))

-- Returns the CSS for a layout. base_layout_style: the layout without conditions. What is the same there is left out if no other condition
-- can have changed it.
local function create_layout_declarations(state, layout_style, style_name, base_layout_style)
	--: is(state, CssWriterState)
	--: is(layout_style, layout_styles.LayoutStyle)
	--: is(style_name, String)
	--: is(base_layout_style, Optional(layout_styles.LayoutStyle))
	--: returns(List(String))
	local own, has, said_before, out, all = layout_styles.get_layout(layout_style).create_css_declarations(), {}, {}, {}, state.layout_styles_by_name[style_name] or {}
	--: is(has, Map(String, Boolean))
	--: is(said_before, Map(String, Boolean))
	--: is(out, List(String))
	for _, line in ipairs(own) do has[line:match("^[^:]*") or ""] = true end
	-- The shorthand property includes the columns.
	if has["grid-template"] then has["grid-template-columns"] = true end
	for _, other in ipairs(all) do
		for _, line in ipairs(layout_styles.get_layout(other).create_css_declarations()) do
			local property = line:match("^[^:]*") or ""
			local usual = DEFAULT_LAYOUT_VALUES[property]
			if usual and not has[property] and (base_layout_style or other ~= layout_style) then out[#out + 1], has[property] = property .. ": " .. usual, true end
		end
	end
	if not base_layout_style and KINDS_WITH_FLEX_LAYOUT[state.kind_by_style_name[style_name] or style_name] then
		for _, property in ipairs({ "align-items", "gap" }) do
			if not has[property] then out[#out + 1] = property .. ": " .. (DEFAULT_LAYOUT_VALUES[property] or "") end
		end
	end
	if base_layout_style and #all == 2 then
		for _, line in ipairs(layout_styles.get_layout(base_layout_style).create_css_declarations()) do said_before[line] = true end
	end
	for _, line in ipairs(own) do
		if not said_before[line] then out[#out + 1] = line end
	end
	return out
end

local function indent_lines(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("^([^\n]+)", "\t%1"):gsub("\n([^\n]+)", "\n\t%1"))
end

local function format_css_rule(selector, declarations, blocks)
	--: is(selector, String)
	--: is(declarations, List(String))
	--: is(blocks, List(String))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	if #declarations > 0 then parts[1] = "\t" .. table.concat(declarations, ";\n\t") .. ";" end
	for _, block in ipairs(blocks) do parts[#parts + 1] = indent_lines(block) end
	return selector .. " {\n" .. table.concat(parts, "\n\n") .. "\n}"
end

local function format_gradient_stops(state, gradient_stops)
	--: is(state, CssWriterState)
	--: is(gradient_stops, List(style_sheets.GradientStop))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for i, stop in ipairs(gradient_stops) do parts[i] = format_color(state, stop.color) .. " " .. format_percentage(stop.offset) end
	return table.concat(parts, ", ")
end

-- Returns a background layer as image, position, size and repeat.
local function format_background_layer(state, layer)
	--: is(state, CssWriterState)
	--: is(layer, style_sheets.BackgroundLayer)
	--: returns(String, String, String, String)
	if layer.discriminator == "linear" then
		return ("%slinear-gradient(%sdeg, %s)"):format(layer.is_repeating and "repeating-" or "", format_number(layer.angle_degrees), format_gradient_stops(state, layer.stops)), "0 0", "auto", "repeat"
	elseif layer.discriminator == "radial" then
		return ("%sradial-gradient(%s %s at %s %s, %s)"):format(layer.is_repeating and "repeating-" or "", format_percentage(layer.radius_x), format_percentage(layer.radius_y), format_percentage(layer.center_x),
			format_percentage(layer.center_y), format_gradient_stops(state, layer.stops)), "0 0", "auto", "repeat"
	elseif layer.discriminator == "conic" then
		return ("conic-gradient(from %sdeg at %s %s, %s)"):format(format_number(layer.angle_degrees), format_percentage(layer.center_x), format_percentage(layer.center_y), format_gradient_stops(state, layer.stops)), "0 0", "auto", "repeat"
	elseif style_sheets.is_nine_patch_layer(layer) then error("a picture in nine parts is not a background", 0)
	else return object_fit_css.get_background_values(state.get_picture_resource, layer) end
end

-- Returns the largest number of background layers that a rule can have.
local function count_max_background_layers(rule)
	--: is(rule, Optional(style_sheets.StyleRule))
	--: returns(Number)
	if not rule then return 0 end
	local most = #(rule.background_layers or {})
	for _, w in ipairs(rule.conditional_styles or {}) do most = math.max(most, #(w.background_layers or {})) end
	return most
end

local function repeat_text(text, count)
	--: is(text, String); is(count, Number)
	--: returns(String)
	local out = ""
	for _ = 1, count do out = out .. text end
	return out
end

-- The image, position, size and repeat of an empty layer.
local EMPTY_BACKGROUND_VALUES = { "none", "0 0", "auto", "repeat" }

-- Adds the layers of the background or the foreground. In CSS, the first one is on top. In a style sheet, it's the last one.
local function add_layer_declarations(state, layers, kind, declarations)
	--: is(state, CssWriterState)
	--: is(layers, List(style_sheets.BackgroundLayer))
	--: is(kind, String)
	--: is(declarations, List(String))
	--: returns()
	local images, places, sizes, repeats, framed = {}, {}, {}, {}, false
	--: is(images, List(String))
	--: is(places, List(String))
	--: is(sizes, List(String))
	--: is(repeats, List(String))
	if kind == "one_of" then images[1], places[1], sizes[1], repeats[1] = "var(--arrow)", "var(--arrow-at)", ".3125em .375em, .3125em .375em", "no-repeat, no-repeat" end
	for i = #layers, 1, -1 do
		local layer = layers[i]
		if layer and layer.discriminator == "picture" and style_sheets.is_nine_patch_layer(layer) then
			framed = true
			declarations[#declarations + 1] = object_fit_css.create_border_image_declaration(state.get_picture_resource, layer)
		elseif layer then
			local image, place, size, repeated = format_background_layer(state, layer)
			images[#images + 1], places[#places + 1], sizes[#sizes + 1], repeats[#repeats + 1] = image, place, size, repeated
		end
	end
	if state.has_nine_patch_layers and not framed and kind ~= "front" then declarations[#declarations + 1] = "border-image: none" end
	if #images == 0 then images[1], places[1], sizes[1], repeats[1] = "none", "0 0", "auto", "repeat" end
	local names = { "image", "position", "size", "repeat" }
	for i, all in ipairs({ images, places, sizes, repeats }) do
		local name, said = names[i] or "", table.concat(all, ", ")
		if state.can_page_show_through_header and kind == "page" then
			-- The background of the header replaces the inherited one, so it has to include that.
			declarations[#declarations + 1] = ("--page-%s: %s"):format(name, said)
			said = ("var(--page-%s)"):format(name)
		elseif state.can_page_show_through_header and kind == "top" then said = said .. (", var(--page-%s, %s)"):format(name, EMPTY_BACKGROUND_VALUES[i] or "") end
		declarations[#declarations + 1] = ("background-%s: %s"):format(name, said)
	end
	if kind == "one_of" then declarations[#declarations + 1] = "background-origin: padding-box, padding-box" .. repeat_text(", border-box", #images - 1)
	elseif kind ~= "front" then declarations[#declarations + 1] = "background-origin: border-box" end
	-- The background picture of the page doesn't scroll with the page, as in a window.
	if kind == "page" then declarations[#declarations + 1] = "background-attachment: fixed"
	-- The header inherits these. CSS ignores values for which there is no image.
	elseif kind == "top" and state.max_page_layer_count > 0 then
		declarations[#declarations + 1] = "background-attachment: scroll" .. (state.can_page_show_through_header and repeat_text(", scroll", #images - 1) .. repeat_text(", fixed", state.max_page_layer_count) or "")
	end
end

local function format_shadows(state, shadows)
	--: is(state, CssWriterState)
	--: is(shadows, List(style_sheets.Shadow))
	--: returns(String)
	local parts = {}
	--: is(parts, List(String))
	for i = #shadows, 1, -1 do
		local s = shadows[i]
		if s then
			parts[#parts + 1] = (s.is_inset and "inset " or "") .. format_rem(s.offset_x_rem) .. " " .. format_rem(s.offset_y_rem) .. " " .. format_rem(s.blur_radius_rem) .. (s.spread_rem and " " .. format_rem(s.spread_rem) or "") .. " " .. format_color(state, s.color)
		end
	end
	return #parts > 0 and table.concat(parts, ", ") or "none"
end

local function format_clip_path(clip_shape)
	--: is(clip_shape, style_sheets.ClipShape)
	--: returns(String)
	if clip_shape.discriminator == "round" then return ("inset(0 round %s)"):format(format_rem(clip_shape.corner_radius_rem))
	elseif clip_shape.discriminator == "ellipse" then return "ellipse(50% 50%)" end
	local parts = {}
	--: is(parts, List(String))
	for i, point in ipairs(clip_shape.points) do parts[i] = format_percentage(point[1]) .. " " .. format_percentage(point[2]) end
	return "polygon(" .. table.concat(parts, ", ") .. ")"
end

-- Adds the padding at the sides. The arrow of a select button is inside of the padding.
local function add_padding_declarations(style_declarations, kind, declarations)
	--: is(style_declarations, style_sheets.ConditionalStyle)
	--: is(kind, String)
	--: is(declarations, List(String))
	--: returns()
	-- The symbol of a checkbox fills its box.
	if kind == "box" then return end
	-- A width that depends on the text of the page would include the padding of the picture, and wouldn't change with its height.
	if kind == "picture" and (style_declarations.padding_inline_rem or style_declarations.padding_inline_start_rem or style_declarations.padding_inline_end_rem or style_declarations.border_color or style_declarations.min_height_rem or style_declarations.max_height_rem) then declarations[#declarations + 1] = "width: auto" end
	local across, padding_block_rem = style_declarations.padding_inline_rem, style_declarations.padding_block_rem
	if kind == "one_of" then
		if across then
			declarations[#declarations + 1] = "padding-inline-start: " .. format_rem(across)
			declarations[#declarations + 1] = "--after: " .. (across == 0 and "0px" or format_rem(across))
		end
		if padding_block_rem then declarations[#declarations + 1] = "padding-block: " .. format_rem(padding_block_rem) end
	elseif across and padding_block_rem then declarations[#declarations + 1] = format_pair_declaration("padding", format_rem(padding_block_rem), format_rem(across))
	elseif across then declarations[#declarations + 1] = "padding-inline: " .. format_rem(across)
	elseif padding_block_rem then declarations[#declarations + 1] = "padding-block: " .. format_rem(padding_block_rem) end
	if style_declarations.padding_inline_start_rem then declarations[#declarations + 1] = "padding-inline-start: " .. format_rem(style_declarations.padding_inline_start_rem) end
	local padding_inline_end_rem, one_of = style_declarations.padding_inline_end_rem, kind == "one_of"
	if padding_inline_end_rem then declarations[#declarations + 1] = (one_of and "--after: " or "padding-inline-end: ") .. (one_of and padding_inline_end_rem == 0 and "0px" or format_rem(padding_inline_end_rem)) end
	if style_declarations.padding_top_rem then declarations[#declarations + 1] = "padding-block-start: " .. format_rem(style_declarations.padding_top_rem) end
	if style_declarations.padding_bottom_rem then declarations[#declarations + 1] = "padding-block-end: " .. format_rem(style_declarations.padding_bottom_rem) end
end

-- Returns the declarations of a rule or a condition, and the nested blocks for the elements inside. is_unconditional: these are the
-- properties of the rule itself.
local function create_declarations(state, style_declarations, style_name, kind, is_unconditional)
	--: is(state, CssWriterState)
	--: is(style_declarations, style_sheets.ConditionalStyle)
	--: is(style_name, String)
	--: is(kind, String)
	--: is(is_unconditional, Boolean)
	--: returns(List(String), List(String))
	local out, blocks, layout = {}, {}, style_declarations.layout
	--: is(out, List(String))
	--: is(blocks, List(String))
	if layout and KINDS_WITH_LAYOUT[kind] then
		local rule, places = state.style_sheet[style_name], list_area_names(layout)
		local css = create_layout_declarations(state, layout, style_name, not is_unconditional and rule and rule.layout or nil)
		local inner = {}
		--: is(inner, List(String))
		if state.has_nested_areas_by_name[style_name] and #places > 0 then
			for _, one in ipairs(places) do inner[#inner + 1] = get_part_selector(state, kind, one) .. " {\n\tgrid-area: " .. one .. ";\n}" end
			local overlay_areas, above = get_overlay_areas(layout), {}
			--: is(above, List(String))
			for one in pairs(overlay_areas) do above[#above + 1] = one end
			table.sort(above)
			for _, one in ipairs(above) do inner[#inner + 1] = get_part_selector(state, kind, one) .. " {\n\tgrid-area: " .. (overlay_areas[one] or one) .. ";\n}" end
		elseif state.has_nested_areas_by_name[style_name] then
			local all, seen = {}, {}
			--: is(all, List(String))
			--: is(seen, Map(String, Boolean))
			for _, other in ipairs(state.layout_styles_by_name[style_name] or {}) do
				for _, one in ipairs(list_area_names(other)) do
					if not seen[one] then all[#all + 1], seen[one] = get_part_selector(state, kind, one), true end
				end
				local above = {}
				--: is(above, List(String))
				for one in pairs(get_overlay_areas(other)) do above[#above + 1] = one end
				table.sort(above)
				for _, one in ipairs(above) do
					if not seen[one] then all[#all + 1], seen[one] = get_part_selector(state, kind, one), true end
				end
			end
			if #all > 0 then inner[#inner + 1] = table.concat(all, ", ") .. " {\n\tgrid-area: auto;\n}" end
		end
		local least, spanning_area_names = {}, list_spanning_area_names(layout)
		--: is(least, Map(String, Boolean))
		if not is_unconditional then
			for _, other in ipairs(state.layout_styles_by_name[style_name] or {}) do
				for _, one in ipairs(list_spanning_area_names(other)) do least[one] = false end
			end
		end
		for _, one in ipairs(spanning_area_names) do least[one] = true end
		for _, is_wide in ipairs({ true, false }) do
			local all = {}
			--: is(all, List(String))
			for one, said in pairs(least) do
				local selector = get_part_selector(state, kind, one)
				if said == is_wide and not selector:find("^&") then all[#all + 1] = selector end
			end
			table.sort(all)
			-- Fields define this themselves.
			if #all > 0 then
				inner[#inner + 1] = (":where(& > :is(%s):not(input, textarea, select)) {\n\tmin-width: %s;\n}"):format(table.concat(all, ", "), is_wide and "0" or "auto")
			end
		end
		-- A layout with areas shrinks like any picture.
		local plain = state.style_sheet[style_name]
		if (is_unconditional or not plain or not plain.layout) and (kind == "button" or kind == "link") then inner[#inner + 1] = ":where(& > img) {\n\tmax-width: 100%;\n}" end
		local place = LAYOUT_SELECTORS_BY_KIND[kind]
		if place then blocks[1] = format_css_rule(place, css, inner) else
			for _, line in ipairs(css) do out[#out + 1] = line end
			for _, one in ipairs(inner) do blocks[#blocks + 1] = one end
		end
	end
	-- A mark can be smaller than its padding, and would then be larger than its area on the plane.
	if is_unconditional and kind == "mark" and (style_declarations.padding_inline_rem or style_declarations.padding_block_rem or style_declarations.padding_inline_start_rem or style_declarations.padding_inline_end_rem or style_declarations.padding_top_rem or style_declarations.padding_bottom_rem) then blocks[#blocks + 1] = "&:empty {\n\tpadding: 0;\n}" end
	local area = state.area_by_style_name[style_name]
	if is_unconditional and area then out[#out + 1] = "grid-area: " .. area end
	add_padding_declarations(style_declarations, kind, out)
	if style_declarations.min_width_rem then
		local least = format_rem(style_declarations.min_width_rem)
		-- Popups are never wider than the window.
		out[#out + 1] = "min-width: " .. (kind == "dialog" and "min(100%, " .. least .. ")" or kind == "menu" and "min(100vw, " .. least .. ")" or least)
	end
	if style_declarations.max_width_rem then
		local most = format_rem(style_declarations.max_width_rem)
		out[#out + 1] = "max-width: " .. (kind == "picture" and "min(100%, " .. most .. ")" or most)
		-- A maximum width as a percentage doesn't affect the width of the column (CSS Sizing 3, section 5.2.2), so the column can be wider
		-- than the picture.
		if is_unconditional and kind == "picture" and state.is_centered_by_name[style_name] then out[#out + 1] = "justify-self: center" end
		if kind == "menu" then out[#out + 1] = "--most: " .. most end
	end
	if style_declarations.min_height_rem then out[#out + 1] = "min-height: " .. format_rem(style_declarations.min_height_rem) end
	if style_declarations.max_height_rem then
		local high = "max-height: " .. format_rem(style_declarations.max_height_rem)
		-- A table that is the main element of the page has no maximum height.
		if kind == "table" then blocks[#blocks + 1] = "&:where(:not(:is(main, section) > *)) {\n\t" .. high .. ";\n}"
		else
			out[#out + 1] = high
			if kind ~= "field" then out[#out + 1] = SCROLLING_KINDS[kind] and "overflow: auto" or "overflow: clip" end
			if SCROLLING_KINDS[kind] then out[#out + 1] = "align-content: start" end
		end
	end
	if style_declarations.font_size_rem then out[#out + 1] = "font-size: calc(var(--font-size, 1) * " .. format_rem(style_declarations.font_size_rem) .. ")" end
	if style_declarations.font_weight then out[#out + 1] = ("font-weight: %d"):format(style_declarations.font_weight) end
	if style_declarations.text_color then out[#out + 1] = "color: " .. format_color(state, style_declarations.text_color) end
	local halo = style_declarations.text_halo
	if halo then
		local one = ("0 0 %sem %s"):format(format_number(halo.width_em * 1.5), format_color(state, halo.color))
		-- A single shadow is too faint.
		out[#out + 1] = "text-shadow: " .. (halo.width_em > 0 and repeat_text(one .. ", ", 3) .. one or "none")
	end
	if style_declarations.selected_text_background_color then out[#out + 1] = "--chosen-text: " .. format_color(state, style_declarations.selected_text_background_color) end
	if style_declarations.selected_text_outline_color then out[#out + 1] = "--chosen-text-line: " .. format_color(state, style_declarations.selected_text_outline_color) end
	if style_declarations.text_align then
		-- In CSS, `start` and `end` depend on the language of each text. The direction has the same specificity as the rule itself, because
		-- another rule can change it later.
		out[#out + 1] = "text-align: " .. (style_declarations.text_align == "center" and "center" or style_declarations.text_align == "end" and "right" or "left")
		if style_declarations.text_align ~= "center" then blocks[#blocks + 1] = "&:where(:dir(rtl)) {\n\ttext-align: " .. (style_declarations.text_align == "end" and "left" or "right") .. ";\n}" end
	end
	if style_declarations.background_color then out[#out + 1] = ((state.has_background_layers or kind == "one_of") and "background-color: " or "background: ") .. format_color(state, style_declarations.background_color) end
	if style_declarations.background_layers or is_unconditional and state.can_page_show_through_header and kind == "top" then add_layer_declarations(state, style_declarations.background_layers or {}, kind, out)
	-- The background layers inherited from the page would cover the color of the header.
	elseif kind == "top" and style_declarations.background_color and state.max_page_layer_count > 0 and not state.can_page_show_through_header and (is_unconditional or count_max_background_layers(state.style_sheet.top) == 0) then out[#out + 1] = "background-image: none" end
	if kind == "top" and style_declarations.background_color and state.can_page_show_through_header then out[#out + 1] = "--page-image: none" end
	if style_declarations.border_color then out[#out + 1] = "border: 1px solid " .. format_color(state, style_declarations.border_color) end
	if style_declarations.corner_radius_rem then out[#out + 1] = "border-radius: " .. format_rem(style_declarations.corner_radius_rem) end
	if style_declarations.outline_color == style_sheets.NONE then out[#out + 1] = "outline: none"
	elseif style_declarations.outline_color then
		out[#out + 1] = "outline: 2px solid " .. format_color(state, style_declarations.outline_color)
		out[#out + 1] = "outline-offset: -2px"
	end
	if style_declarations.shadows then out[#out + 1] = "box-shadow: " .. format_shadows(state, style_declarations.shadows) end
	if style_declarations.opacity then out[#out + 1] = "opacity: " .. format_number(style_declarations.opacity) end
	if style_declarations.rotation_degrees then out[#out + 1] = "rotate: " .. format_number(style_declarations.rotation_degrees) .. "deg" end
	if style_declarations.scale then out[#out + 1] = "scale: " .. format_number(style_declarations.scale) end
	if style_declarations.blend_mode then out[#out + 1] = "mix-blend-mode: " .. style_declarations.blend_mode:gsub("_", "-") end
	if style_declarations.clip_shape then out[#out + 1] = "clip-path: " .. format_clip_path(style_declarations.clip_shape) end
	if style_declarations.foreground_layers then
		if kind ~= "dialog" and kind ~= "menu" then out[#out + 1] = "position: relative" end
		out[#out + 1] = "isolation: isolate"
		local over = { 'content: ""', "position: absolute", "inset: 0", "z-index: 1", "border-radius: inherit", "pointer-events: none" }
		--: is(over, List(String))
		add_layer_declarations(state, style_declarations.foreground_layers, "front", over)
		blocks[#blocks + 1] = format_css_rule("&::before", over, {})
	end
	return out, blocks
end


local function format_style_rule(writer_state, style_name, kind, conditions)
	--: is(writer_state, CssWriterState)
	--: is(style_name, String)
	--: is(kind, String)
	--: is(conditions, List(SelectorCondition))
	--: returns(Optional(String))
	local rule = writer_state.style_sheet[style_name] or {}
	--: is(rule, style_sheets.StyleRule)
	local declarations, blocks = create_declarations(writer_state, style_sheets.get_declarations(rule), style_name, kind, true)
	for _, condition in ipairs(conditions) do
		local width, inner, ancestor_style_name = condition.conditional_style, "", condition.conditional_style.ancestor_style_name
		local own, more = create_declarations(writer_state, width, style_name, kind, false)
		if ancestor_style_name then
			inner = (":where(%s%s) &"):format(get_selector(writer_state, ancestor_style_name), format_state_selector(width, SELECTORS_BY_KIND[ancestor_style_name] and ancestor_style_name or writer_state.kind_by_style_name[ancestor_style_name] or ""))
		else
			local state = format_state_selector(width, kind)
			inner = state == "" and "" or condition.has_zero_specificity and ("&:where(%s)"):format(state) or "&" .. state
		end
		local media, text = format_media_query(width), nil
		if inner ~= "" then
			text = format_css_rule(inner, own, more)
			if media ~= "" then text = format_css_rule("@media " .. media, {}, { text }) end
		elseif media ~= "" then text = format_css_rule("@media " .. media, own, more)
		else
			-- This condition is always met.
			text = format_css_rule("&", own, more)
		end
		if #own + #more > 0 then blocks[#blocks + 1] = text end
	end
	if #declarations + #blocks == 0 then return nil end
	return format_css_rule(get_selector(writer_state, style_name), declarations, blocks)
end

-- Rows of a table can contain any elements. Only this many are searched for rules that nothing else uses.
local MAX_EXAMINED_TABLE_ROWS = 100

-- The name of a rule and the kinds of the elements that use it, in the order of the description.
--: StyleUse = { name = String, element_kinds = List(String) }
local function collect_style_uses(page)
	--: is(page, page_description.Page)
	--: returns(List(StyleUse), PageFeatures)
	local has = { has_menus = false, has_checkboxes = false, has_multiline_fields = false, has_planes = false, has_sliders = false }
	--: is(has, PageFeatures)
	local uses, by = {}, {}
	--: is(uses, List(StyleUse))
	--: is(by, Map(String, StyleUse))
	local function use(style_rule, kind)
		--: is(style_rule, Optional(style_sheets.StyleRule))
		--: is(kind, String)
		--: returns()
		local name = style_rule and style_rule.name
		if not name or SELECTORS_BY_KIND[name] then return end
		local style_use = by[name]
		if not style_use then
			style_use = { name = name, element_kinds = {} }
			--: is(style_use, StyleUse)
		end
		for _, element_kind in ipairs(style_use.element_kinds) do
			if element_kind == kind then return end
		end
		style_use.element_kinds[#style_use.element_kinds + 1] = kind
		if not by[name] then uses[#uses + 1], by[name] = style_use, style_use end
	end
	local function walk(page_element)
		--: is(page_element, page_description.PageElement)
		--: returns()
		local spread = page_element.discriminator == "one_of" and page_description.shows_all_options(page_element, page.style_sheet)
		use(page_element.style_rule, spread and "choices" or page_element.discriminator)
		if page_element.discriminator == "group" then
			has.has_menus = has.has_menus or page_element.list_menu_items ~= nil
			for _, child in ipairs(page_element.children) do walk(child) end
		elseif page_element.discriminator == "table" then
			use(page_element.row_style_rule, "row")
			has.has_menus = has.has_menus or page_element.list_menu_items ~= nil
			local source = page_element.item_source
			local function use_cells(cells)
				--: is(cells, List(page_description.TableCell))
				--: returns()
				for _, cell in ipairs(cells) do
					use(cell.style_rule, "cell")
					local inside = cell.page_element
					if inside then walk(inside) end
				end
			end
			for i = 1, math.min(MAX_EXAMINED_TABLE_ROWS, source.count_items()) do
				local id = source.find_key_at(i)
				if id then use_cells(page_element.create_row_cells(id, false)) end
			end
			use_cells(page_element.sample_cells or {})
		elseif page_element.discriminator == "unfold" then walk(page_element.content)
		elseif page_element.discriminator == "button" then has.has_menus = has.has_menus or page_element.list_menu_items ~= nil
		elseif page_element.discriminator == "plane" then
			has.has_planes = true
			for _, mark in ipairs(page_element.marks or {}) do use(mark.style_rule, "mark") end
		elseif page_element.discriminator == "range" then has.has_sliders = true
		elseif page_element.discriminator == "field" then has.has_multiline_fields = has.has_multiline_fields or page_element.text_field.edited_text.multiline
		else has.has_checkboxes = has.has_checkboxes or spread or page_element.discriminator == "check" end
	end
	for _, header_element in ipairs(page.header_elements) do walk(header_element) end
	walk(page.main_element)
	local side = page.sidebar
	if side then walk(side) end
	for _, dialog in ipairs(page.dialogs or {}) do
		use(dialog.style_rule, "dialog")
		for _, el in ipairs(dialog.children) do walk(el) end
	end
	return uses, has
end

local function has_outline_color(rule)
	--: is(rule, Optional(style_sheets.StyleRule))
	--: returns(Boolean)
	if not rule then return false end
	if rule.outline_color then return true end
	for _, w in ipairs(rule.conditional_styles or {}) do
		if w.outline_color then return true end
	end
	return false
end

-- Returns a copy of the style sheet for the focus indicators of browsers (BASE_CSS). Repeats the indicator if another outline would hide
-- it, and removes it where the style sheet defines another one.
local function add_focus_styles(style_sheet, style_uses)
	--: is(style_sheet, style_sheets.StyleSheet)
	--: is(style_uses, List(StyleUse))
	--: returns(style_sheets.StyleSheet)
	local out = {}
	--: is(out, style_sheets.StyleSheet)
	for name, rule in pairs(style_sheet) do out[name] = rule end
	-- ring: the outline that replaces that of the browser, if the rule has none.
	local function other(name, rule, usual, ring)
		--: is(name, String)
		--: is(rule, style_sheets.StyleRule)
		--: is(usual, Optional(style_sheets.DefaultFocusStyle))
		--: is(ring, Optional(style_sheets.Color))
		--: returns()
		local new = style_sheets.merge_rules(rule, nil)
		new.name = name
		if usual then
			local when = {}
			--: is(when, List(style_sheets.ConditionalStyle))
			for i, w in ipairs(rule.conditional_styles or {}) do when[i] = w end
			table.insert(when, usual.condition_index, usual.conditional_style)
			new.conditional_styles = when
		elseif not new.outline_color then new.outline_color = ring or style_sheets.NONE end
		out[name] = new
	end
	for kind in pairs(style_sheets.FOCUSABLE_KINDS) do
		local rule = style_sheet[kind]
		if rule then
			local usual = style_sheets.create_default_focus_style(kind, rule, nil)
			if not usual then other(kind, rule, nil, nil)
			elseif has_outline_color(rule) then other(kind, rule, { conditional_style = usual.conditional_style, condition_index = #(rule.conditional_styles or {}) + 1 }, nil) end
		end
	end
	for _, use in ipairs(style_uses) do
		local rule, kind = style_sheet[use.name], use.element_kinds[1] or ""
		if rule and style_sheets.FOCUSABLE_KINDS[kind] then
			local usual = style_sheets.create_default_focus_style(kind, style_sheet[kind], rule)
			if usual and has_outline_color(rule) then other(use.name, rule, usual, nil)
			elseif not usual and style_sheets.create_default_focus_style(kind, style_sheet[kind], nil) then
				-- The focus style of the kind is only for elements whose rule doesn't define one.
				local under = style_sheet[kind]
				other(use.name, rule, nil, under and under.outline_color)
			end
		end
	end
	return out
end

local function has_nine_patch_layer(layers)
	--: is(layers, Optional(List(style_sheets.BackgroundLayer)))
	--: returns(Boolean)
	local last = layers and layers[#layers]
	return last ~= nil and style_sheets.is_nine_patch_layer(last)
end

-- Returns whether the page can be visible beside the header, or at its corners.
local function can_page_show_beside_header(header_style_rule)
	--: is(header_style_rule, Optional(style_sheets.StyleRule))
	--: returns(Boolean)
	if not header_style_rule then return false end
	if header_style_rule.max_width_rem or header_style_rule.corner_radius_rem then return true end
	for _, w in ipairs(header_style_rule.conditional_styles or {}) do
		if w.max_width_rem or w.corner_radius_rem then return true end
	end
	return false
end

-- The content of the page scrolls behind the header, even where the header is narrower than the page.
-- Comes after the selector of the page.
local HEADER_COVER_CSS = [=[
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

local function find_no_picture() return nil end
--: is(find_no_picture, Pictures)

-- Returns the CSS for the elements of a page.
-- get_picture_resource: returns the resource for a picture that the style sheet names.
-- container_selector: limits the CSS to a page inside of this element, if the document contains several pages.
function M.create_css(page, get_picture_resource, container_selector)
	--: is(page, page_description.Page)
	--: is(get_picture_resource, Optional(Pictures))
	--: is(container_selector, Optional(String))
	--: returns(String)
	local uses, has = collect_style_uses(page)
	local sheet, used = style_sheets.create_style_sheet(page.style_sheet), {}
	--: is(used, Map(String, Boolean))
	for _, use in ipairs(uses) do used[use.name] = true end
	local later = {}
	--: is(later, List(String))
	for name, rule in pairs(sheet) do
		if not SELECTORS_BY_KIND[name] and not used[name] and rule.element_kind then later[#later + 1] = name end
	end
	table.sort(later)
	for _, name in ipairs(later) do
		local rule = sheet[name]
		local kind = rule and rule.element_kind
		if kind then uses[#uses + 1] = { name = name, element_kinds = { kind } } end
	end
	local focus_styles = add_focus_styles(sheet, uses)
	if has.has_planes and not focus_styles.draft then focus_styles.draft = style_sheets.DRAFT end
	local writer_state = { style_sheet = focus_styles, color_declarations = {}, color_values_by_name = {}, area_by_style_name = {}, is_centered_by_name = {}, has_nested_areas_by_name = {}, layout_styles_by_name = {}, kind_by_style_name = {}, selectors_by_kind = create_selectors_by_kind(has), get_picture_resource = get_picture_resource or find_no_picture,
		has_background_layers = false, has_nine_patch_layers = false, max_page_layer_count = count_max_background_layers(focus_styles.page), can_page_show_through_header = false }
	--: is(writer_state, CssWriterState)
	if container_selector then writer_state.selectors_by_kind.page = "&" end
	writer_state.can_page_show_through_header = writer_state.max_page_layer_count > 0 and count_max_background_layers(focus_styles.top) > 0 and not (focus_styles.top and focus_styles.top.background_color)
	for name, rule in pairs(focus_styles) do
		if SELECTORS_BY_KIND[name] then style_sheets.validate_rule(name, rule) end
	end
	for _, use in ipairs(uses) do
		for _, kind in ipairs(use.element_kinds) do style_sheets.validate_rule(kind, style_sheets.merge_rules(focus_styles[kind], focus_styles[use.name])) end
	end
	local main = page.main_element
	if main.discriminator == "table" then
		local own = main.style_rule and main.style_rule.name
		style_sheets.validate_rule("main", style_sheets.merge_rules(focus_styles.table, own and focus_styles[own]))
	else end
	local conditions = {}
	--: is(conditions, Map(String, List(SelectorCondition)))
	for name, rule in pairs(focus_styles) do
		local all, ways = {}, {}
		--: is(all, List(SelectorCondition))
		--: is(ways, List(layout_styles.LayoutStyle))
		local layout = rule.layout
		if layout then ways[1] = layout end
		writer_state.has_background_layers, writer_state.has_nine_patch_layers = writer_state.has_background_layers or rule.background_layers ~= nil, writer_state.has_nine_patch_layers or has_nine_patch_layer(rule.background_layers)
		for _, w in ipairs(rule.conditional_styles or {}) do
			local condition = create_condition(w)
			writer_state.has_background_layers, writer_state.has_nine_patch_layers = writer_state.has_background_layers or w.background_layers ~= nil, writer_state.has_nine_patch_layers or has_nine_patch_layer(w.background_layers)
			if w.is_default_focus_style and SELECTORS_BY_KIND[name] then condition.has_zero_specificity, condition.selector_count = true, 1 end
			all[#all + 1] = condition
			if w.layout then ways[#ways + 1] = w.layout end
		end
		conditions[name], writer_state.layout_styles_by_name[name] = all, ways
	end
	-- Rules that elements use in addition to that of their kind can have layouts too.
	for _, use in ipairs(uses) do
		writer_state.kind_by_style_name[use.name] = use.element_kinds[1]
		local own = writer_state.layout_styles_by_name[use.name] or {}
		for _, kind in ipairs(use.element_kinds) do
			for _, lay in ipairs(writer_state.layout_styles_by_name[kind] or {}) do own[#own + 1] = lay end
		end
	end
	for name, ways in pairs(writer_state.layout_styles_by_name) do
		local rule = focus_styles[name]
		-- Without a layout, the elements are placed below each other.
		local pictures, others = 0, not (rule and rule.layout)
		for _, lay in ipairs(ways) do
			local places = list_area_names(lay)
			if #places == 0 then others = true end
			for _, one in ipairs(places) do
				pictures = pictures + 1
				-- The rule of a kind applies in every layout.
				if SELECTORS_BY_KIND[one] or PART_SELECTORS_BY_KIND[writer_state.kind_by_style_name[name] or name] then others = true end
			end
		end
		writer_state.has_nested_areas_by_name[name] = others and pictures > 0
	end
	for name, ways in pairs(writer_state.layout_styles_by_name) do
		for _, lay in ipairs(writer_state.has_nested_areas_by_name[name] and {} or ways) do
			for _, one in ipairs(list_area_names(lay)) do writer_state.area_by_style_name[one] = one end
			for one, under in pairs(get_overlay_areas(lay)) do writer_state.area_by_style_name[one] = under end
			for _, one in ipairs(list_centered_area_names(lay)) do writer_state.is_centered_by_name[one] = true end
		end
	end
	for _, all in pairs(conditions) do weaken_conflicting_conditions(all) end
	-- A rule that an element names takes precedence over that of its kind, so its conditions do too, regardless of their number of
	-- selectors.
	local changed = true
	while changed do
		changed = false
		for _, use in ipairs(uses) do
			for _, kind in ipairs(use.element_kinds) do
				for _, c in ipairs(conditions[kind] or {}) do
					for _, later in ipairs(conditions[use.name] or {}) do
						if not c.has_zero_specificity and c.selector_count > (later.has_zero_specificity and 0 or later.selector_count) and do_declarations_conflict(c.conditional_style, later.conditional_style) then
							c.has_zero_specificity, changed = true, true
						end
					end
				end
				weaken_conflicting_conditions(conditions[kind] or {})
			end
		end
	end
	-- The conditions of the kind take precedence over the unconditional properties of the rule that the element names. Those with a
	-- specificity that is too low for that are repeated in that rule, together with later ones that have to take precedence over them.
	for _, use in ipairs(uses) do
		local rule = focus_styles[use.name] or {}
		--: is(rule, style_sheets.StyleRule)
		local base, selector_conditions = style_sheets.get_declarations(rule), {}
		--: is(selector_conditions, List(SelectorCondition))
		local has_usual = false
		for _, w in ipairs(rule.conditional_styles or {}) do has_usual = has_usual or w.is_default_focus_style == true end
		for _, kind in ipairs(use.element_kinds) do
			for _, c in ipairs(conditions[kind] or {}) do
				-- The default focus indicator only takes precedence over the properties of the kind if the rule doesn't define an
				-- indicator.
				local again = not c.conditional_style.is_default_focus_style and (c.has_zero_specificity or c.selector_count == 0) and do_declarations_conflict(c.conditional_style, base)
				if not c.conditional_style.is_default_focus_style or not has_usual and style_sheets.create_default_focus_style(kind, page.style_sheet[kind], page.style_sheet[use.name]) then
					for _, previous_selector_condition in ipairs(selector_conditions) do again = again or do_declarations_conflict(c.conditional_style, previous_selector_condition.conditional_style) end
				end
				if again then
					if #use.element_kinds > 1 then error(use.name .. " lies over several kinds, whose conditions a page can't tell apart", 0) end
					selector_conditions[#selector_conditions + 1] = create_condition(c.conditional_style)
				end
			end
		end
		for _, c in ipairs(conditions[use.name] or {}) do selector_conditions[#selector_conditions + 1] = c end
		weaken_conflicting_conditions(selector_conditions)
		conditions[use.name] = selector_conditions
	end
	local rules = {}
	--: is(rules, List(String))
	for _, kind in ipairs(ELEMENT_KINDS) do
		local all = conditions[kind]
		if all then rules[#rules + 1] = format_style_rule(writer_state, kind, kind, all) end
	end
	for _, use in ipairs(uses) do rules[#rules + 1] = format_style_rule(writer_state, use.name, use.element_kinds[1] or "", conditions[use.name] or {}) end
	if can_page_show_beside_header(focus_styles.top) then rules[#rules + 1] = (container_selector and "&" or "body") .. (page.sidebar and (HEADER_COVER_CSS:gsub("\tgrid%-template: auto 1fr / 100%%;\n", "")) or HEADER_COVER_CSS) end
	if #writer_state.color_declarations > 0 then table.insert(rules, 1, format_css_rule(container_selector and "&" or ":root", writer_state.color_declarations, {})) end
	-- `:where` has no specificity, so the order of precedence within BASE_CSS and the style sheet stays the same.
	if container_selector then return format_css_rule(":where(" .. container_selector .. ")", {}, rules) .. "\n" end
	return table.concat(rules, "\n\n") .. "\n"
end

return M
