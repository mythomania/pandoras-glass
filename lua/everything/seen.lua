-- What a look (everything.look) means for each thing that is drawn: its sheets and colors.
--
--   seen.new(look, is_blurred, least, font, code_font, is_opacity_set, is_readable) -> Seen. is_readable: the window shows text that has to stay readable over other windows; it's the Seen's `readable`. fade_below: how much of the program's windows under such a window is taken away, 0 to 1. look: a Layer of everything.declared_settings. least: how opaque windows are at least, or nil. The fonts are those of the look. is_blurred: the desktop blurs what is behind the program's own windows, so less is needed to read what is on them
--     Seen: folder(size, wides, is_beside), text(size), data(size), table(size): sheets for things, or letters, of that size. cells: the colors of the cells of a table. unknown, palette, sharing: sheets. picture(behind): "nothing", "color" or "checkerboard"; behind: which of them the look says
--       through: whether clicks on what is empty in the window go to what is behind it. lists: the sort, filter and layout of each kind of list, by the kind's id, as everything.arranging has them. help: what is shown by itself while typing
--       marking, panel: the colors of the marking menu, and of what opens over the content. backdrop: what is done to what lies behind the surfaces
--       colors: of what is drawn without a sheet: the marking menu and the controls. line: of the edge of a window. round: how round, in logical pixels: window, control. window: how opaque it is
--       seen_in(size): the rule for a small picture without a shape of its own, in a folder with things of that size, which is in one with the rule "middle_rounded". checkers: the colors of M.CHECKERS
--
-- Everything is as opaque as the look says, down to nothing. Where letters could then have less contrast than the look wants, something of the paper's color is around them, and what is chosen is opaque, with a line around it (ui.highlight).
local choices = require("text.font_choice")
local code_colors = require("ui.code_colors")
local declared_settings = require("everything.declared_settings")
local effects = require("backdrop.effects")
local highlights = require("ui.highlight")
local kinds = require("backdrop.kind")
local lay_types = require("ui.lays.types")
local lays = require("ui.lays")
local looks = require("ui.looks")
local grid_shown = require("ui.grid_shown")
local markings = require("ui.marking")

local M = {}

local color = looks.color
-- How far what is around letters goes, in parts of their size; times the look's own.
local HALO = 0.14
local floor, max, min = math.floor, math.max, math.min

-- As ui.field_help has it, which isn't for pages.
--: Help = { problems = Boolean, completion = Boolean, explanations = Boolean }
-- What is done to what lies behind each surface; empty where nothing of it is seen.
--: Backdrop = { window = List(kinds.Effect), finder = List(kinds.Effect), menu = List(kinds.Effect), marking = List(kinds.Effect), panel = List(kinds.Effect) }
-- What is behind a transparent picture, if that is another one. file: its path as in the settings. mode: of ui.filling. insets: top, right, bottom, left
--: Background = { file = String, mode = String, scale = Number, insets = Optional(List(Number)) }
-- What the settings say of one kind of list: everything.arranging's Sort, Filter and Layout, each whole.
--: ListLook = {
--:   sort = Map(String, String),
--:   filter = Map(String, String),
--:   layout = Map(String, String),
--: }
-- For a document that lua/pages draws. The sheet is for what is around it. raised: behind code and headings of tables. letters: a factor for their size. own_paper: how opaque the background is that a document brings along itself, 0 to 1: all of it, unless the settings say how opaque windows are.
--: Document = { sheet = looks.Sheet, ink = Number, pale = Number, line = Number, accent = Number, raised = Number, letters = Number, own_paper = Number, halo = Optional({ color = Number, wide = Number }) }
-- opaque: the colors of a control that lies over other text.
-- edit_on_open: whether editing is on as soon as it's opened.
--: Seen = { readable = Boolean, fade_below = Number, edit_on_open = Boolean, picture_background = Optional(Number), opaque = markings.Colors, background = Optional(Background), picture_mode = String, insets = Optional(List(Number)), document = Document, search = Function({ Number }, { looks.Sheet }), folder = Function({ Number, Optional(List(Number)), Optional(Boolean) }, { looks.Sheet }), data = Function({ Number }, { looks.Sheet }), text = Function({ Number }, { looks.Sheet }), table = Function({ Number }, { looks.Sheet }), cells = grid_shown.Colors, unknown = looks.Sheet, font_file = looks.Sheet, palette = looks.Sheet, sharing = looks.Sheet, picture = Function({ String, Optional(Number) }, { looks.Sheet }), behind = String, through = Boolean, lists = Map(String, ListLook), help = Help, editor = declared_settings.TextEditor, hides = Function({ String }, { Boolean }), button_content = String, model = declared_settings.Model, font = Optional(choices.Choice), code_font = Optional(choices.Choice), colors = markings.Colors, marking = markings.Colors, panel = markings.Colors, backdrop = Backdrop, marking_opacity = Number, panel_opacity = Number, line = Number, round = { window = Number, control = Number }, window = Number, seen_in = Function({ Number }, { looks.Rule }), checkers = { one = Number, other = Number } }

-- How large a thing in a folder is, in heights of the text.
M.SIDE = 8
-- The picture of a sheet that has two by two squares of a checkerboard; how wide one is, in heights of the text.
M.CHECKERS = "checkers"
local SQUARE = 0.5
-- Logical pixels, and heights of the text for what is in a list; times the look's own.
local WINDOW, CONTROL, ITEM, INNER = 9, 6, 0.5, 0.25
-- The small picture before a name in a list, in heights of the text.
local ICON = 1.5
-- What the rows of a window leave free for the scroll bar, in heights of the usual text.
local BAR = 0.875
-- How wide the names of a list are at least, before its columns go below them.
local NAME = 11

-- Colors -----------------------------------------------------------------------------------------------------

local function parts(value)
	--: is(value, Number)
	return floor(value / 2 ^ 16) % 256, floor(value / 2 ^ 8) % 256, value % 256
end
--: is_function(parts, { Number }, { Number, Number, Number })
-- That part of one, and the rest of the other.
local function mixed(one, other, part)
	--: is(one, Number); is(other, Number); is(part, Number)
	local r, g, b = parts(one)
	local x, y, z = parts(other)
	local function mix(p, q) return floor(p * part + q * (1 - part) + 0.5) end
	--: is_function(mix, { Number, Number }, { Number })
	return 0xff000000 + mix(r, x) * 2 ^ 16 + mix(g, y) * 2 ^ 8 + mix(b, z)
end
--: is_function(mixed, { Number, Number, Number }, { Number })
local function thin(value, part)
	--: is(value, Number); is(part, Number)
	return floor(255 * part + 0.5) * 2 ^ 24 + value % 2 ^ 24
end
--: is_function(thin, { Number, Number }, { Number })

local contrast = highlights.contrast

-- The darkest and the lightest that can be behind.
local BEHIND = { 0xff000000, 0xffffffff } --: is(BEHIND, List(Number))
-- What is marked has this much of another color over it: under the pointer, and chosen.
local OVER, SOFT = 0.07, 0.24

-- The least contrast of ink with paper of that opacity, also where it's marked.
local function worst(ink, paper, opacity, mark)
	--: is(ink, Number); is(paper, Number); is(opacity, Number); is(mark, Number)
	local least = 21
	for _, behind in ipairs(BEHIND) do
		local ground = mixed(paper, behind, opacity)
		least = min(least, contrast(ink, ground), contrast(ink, mixed(mark, ground, SOFT)))
	end
	return least
end
--: is_function(worst, { Number, Number, Number, Number }, { Number })


-- Sheets -------------------------------------------------------------------------------------------------------

-- Whether the settings hide what stands beside a window with this id (everything.shipped's `beside`, and the choosers and toolbars of ways).
local function hidden_by(controls)
	--: is(controls, declared_settings.WindowControls)
	local shows = {
		name = controls.title.value, handle = controls.move_handle.value, copy_path = controls.copy_path_button.value, info = controls.metadata_button.value, actions = controls.action_buttons.value, more = controls.menu_button.value,
		tools = controls.editing_tools.value, changes = controls.unsaved_changes_buttons.value, player = controls.playback_controls.value, speed = controls.playback_speed.value, sound_track = controls.audio_track.value,
		subtitles = controls.subtitles.value, filter = controls.list_filter.value, filter_rows = controls.table_filter.value, sort = controls.sort_order.value, layout = controls.list_layout.value,
	} --: is(shows, Map(String, Boolean))
	return function(id) return shows[id] == false end
end
--: is_function(hidden_by, { declared_settings.WindowControls }, { Function({ String }, { Boolean }) })

-- The settings of each kind of list as everything.arranging has them, by the kind's id.
local function arranged(look)
	--: is(look, declared_settings.Layer)
	local out = {} --: is(out, Map(String, ListLook))
	for id, list in pairs(look.lists) do
		local filter, text, position = {}, list.filter_words.value, list.folder_position --: is(filter, Map(String, String))
		if text and text ~= "" then filter.text = text end
		for group, one in pairs(list.filters) do
			local chosen = one.value
			if chosen and #chosen > 0 then filter[group] = table.concat(chosen, " ") end
		end
		out[id] = { sort = { by = list.sort_by.value, direction = list.direction.value, names = list.name_order.value, folders = position and position.value or "mixed" }, filter = filter,
			layout = { as = list.view.value, tiles = table.concat(list.tile_details.value, " "), list = table.concat(list.columns.value, " "), hover = tostring(list.hover_previews.value), preview = tostring(list.side_preview.value), preview_wide = tostring(list.side_preview_width_pixels.value) } }
	end
	return out
end
--: is_function(arranged, { declared_settings.Layer }, { Map(String, ListLook) })

function M.new(look, is_blurred, least, font, code_font, is_opacity_set, is_readable)
	--: is(look, declared_settings.Layer); is(is_blurred, Boolean); is(least, Optional(Number)); is(font, choices.Choice); is(code_font, choices.Choice); is(is_opacity_set, Boolean); is(is_readable, Boolean)
	local colors, scale = look.colors, look.background_picture.scale.value
	local path = look.background_picture.path.value
	local background = path and path ~= "" and { file = path, mode = look.background_picture.scaling_mode.value, scale = scale, insets = look.background_picture.nine_patch_edges_pixels.value } or nil --: is(background, Optional(Background))
	local paper, ink, pale, line, accent = colors.background.value, colors.text.value, colors.secondary_text.value, colors.border.value, colors.accent.value
	local letters, round, space, outlined = look.text_scale.value, look.corner_radius_scale.value, look.spacing_scale.value, look.text_outline_scale.value
	local opacity_of = look.opacity
	local window, finder, menu, marking, panel = max(opacity_of.window.value, least or 0), opacity_of.search_window.value, opacity_of.menu.value, opacity_of.marking_menu.value, opacity_of.panel.value
	local small, edge = max(opacity_of.folder_item.value, least or 0), opacity_of.border.value
	-- What is done to what lies behind each surface. Nothing is seen of it through an opaque one. If the settings don't say, windows are blurred, unless nothing at all is behind the letters.
	local under = look.backdrop_effects
	local function under_window(done, opacity)
		--: is(done, Optional(List(kinds.Effect))); is(opacity, Number)
		return opacity >= 1 and {} or done or opacity > 0 and effects.usual() or {}
	end
	--: is_function(under_window, { Optional(List(kinds.Effect)), Number }, { List(kinds.Effect) })
	local backdrop = { window = under_window(under.window.value, window), finder = under_window(under.search_window.value, finder), menu = menu < 1 and under.menu.value or {}, marking = marking < 1 and under.marking_menu.value or {},
		panel = panel < 1 and under.panel.value or {} } --: is(backdrop, Backdrop)
	-- Whether so little paper is behind the letters that what is behind a window decides how they are seen.
	local function is_clear(opacity, done)
		--: is(opacity, Number); is(done, List(kinds.Effect))
		local contrasts = look.minimum_text_contrast
		local wanted = is_blurred and effects.is_blurred(done) and contrasts.blurred_backdrop.value or contrasts.unblurred_backdrop.value
		return min(worst(ink, paper, opacity, accent), worst(pale, paper, opacity, accent)) < wanted
	end
	--: is_function(is_clear, { Number, List(kinds.Effect) }, { Boolean })
	local function halo_at(opacity, done)
		--: is(opacity, Number); is(done, List(kinds.Effect))
		return outlined or is_clear(opacity, done) and 1 or 0
	end
	--: is_function(halo_at, { Number, List(kinds.Effect) }, { Number })
	-- What marks something: under the pointer, and chosen. Without a paper it has to be seen over anything.
	local function marks_at(halo)
		--: is(halo, Number)
		if halo == 0 then return color("soft", thin(accent, SOFT)), color("over", thin(ink, OVER)), nil end
		return color("soft", thin(accent, 0.45)), color("over", thin(accent, 0.2)), { { x = 0, y = 0, blur = 0, spread = 0.0625, color = color("around", paper) } }
	end
	--: is_function(marks_at, { Number }, { looks.Color, looks.Color, Optional(List(looks.Shadow)) })
	local window_halo, finder_halo = halo_at(min(window, small), backdrop.window), halo_at(finder, backdrop.finder)
	-- What is selected has to be recognized over anything there, and by more than an edge of the paper's color, which can be behind it just as well.
	local window_clear, finder_clear = is_clear(min(window, small), backdrop.window), is_clear(finder, backdrop.finder)
	local selected = highlights.of(ink, paper, accent)
	local selected_line = color("selected-line", selected.edge)
	local function chosen_at(clear, soft)
		--: is(clear, Boolean); is(soft, looks.Color)
		if not clear then return soft, nil end
		return color("chosen", selected.fill), { { x = 0, y = 0, blur = 0, spread = 0.0625, color = selected_line } }
	end
	--: is_function(chosen_at, { Boolean, looks.Color }, { looks.Color, Optional(List(looks.Shadow)) })
	-- Behind selected text.
	local function selected_at(clear)
		--: is(clear, Boolean)
		return color("selected", clear and selected.fill or thin(accent, 0.35))
	end
	--: is_function(selected_at, { Boolean }, { looks.Color })
	local function halo_of(wide) return { color = color("halo", paper), wide = HALO * wide } end
	--: is_function(halo_of, { Number }, { looks.Halo })
	local window_edge, finder_edge = halo_of(window_halo), halo_of(finder_halo)

	local inked, lined, accented = color("ink", ink), color("line", thin(line, 0.8 * edge)), color("accent", accent)
	-- For what is destructive, which has less contrast than the text and may need an outline sooner.
	local danger = colors.danger.value
	local function danger_halo(opacity, done, halo)
		--: is(opacity, Number); is(done, List(kinds.Effect)); is(halo, Number)
		local contrasts = look.minimum_text_contrast
		local wanted = is_blurred and effects.is_blurred(done) and contrasts.blurred_backdrop.value or contrasts.unblurred_backdrop.value
		return halo > 0 and halo or worst(danger, paper, opacity, accent) < wanted and 1 or 0
	end
	--: is_function(danger_halo, { Number, List(kinds.Effect), Number }, { Number })
	local function colors_at(opacity)
		--: is(opacity, Number)
		local for_danger = danger_halo(opacity, {}, halo_at(opacity, {}))
		local clear, halo = is_clear(opacity, {}), halo_at(opacity, {})
		return { fill = thin(paper, opacity), line = thin(mixed(line, ink, 0.75), edge), ink = ink, pale = pale, danger = danger, danger_halo = for_danger > 0 and { color = paper, wide = HALO * for_danger } or nil,
			active = clear and selected.fill or thin(mixed(accent, paper, SOFT), opacity), active_line = clear and selected.edge or nil, marked = clear and selected.fill or thin(ink, 0.25), marked_line = clear and selected.edge or nil, round = CONTROL * round,
			halo = halo > 0 and { color = paper, wide = HALO * halo } or nil }
	end
	--: is_function(colors_at, { Number }, { markings.Colors })
	local soft, over, around = marks_at(window_halo)
	local chosen, chosen_around = chosen_at(window_clear, soft)
	local ground, palest = color("ground", thin(paper, window)), color("pale", pale)
	local sheet_fill, tint = color("sheet", thin(paper, small)), min(1, small * 2)
	local found_soft, found_over = marks_at(finder_halo)
	local found, found_around = chosen_at(finder_clear, found_soft)
	-- A tint on something that can be pressed goes with the paper; its line stays.
	local pressed = { fill = window > 0 and over or looks.NONE, line = lined } --: is(pressed, { fill = looks.Color, line = looks.Color })

	-- What the search bar is made of (ui.search), in a sheet of its own for each place as a rule belongs to one.
	local function with_search(rules)
		--: is(rules, looks.Sheet)
		rules.search_field = { of = "field", fill = color("field", thin(paper, 0.5)), line = lined, across = 0.375, down = 0.125, round = 0.375 * round, selected = selected_at(window_clear), selected_line = window_clear and selected_line or nil }
		rules.search_button = { of = "button", fill = pressed.fill, line = pressed.line, across = 0.5, down = 0.125, round = 0.375 * round, when = { { hovered = true, fill = soft }, { off = true, color = palest } } }
		rules.search_check = { of = "check", size = 0.875, down = 0.125 }
		rules.search_note = { of = "text", size = 0.875, down = 0.1875 }
		rules.both = rules.both or { lay = { kind = "across", gap = 0.375 } }
		rules.box = rules.box or { line = lined, round = 0.1875 * round }
		return rules
	end
	--: is_function(with_search, { looks.Sheet }, { looks.Sheet })
	-- Sheets are kept, as a rule that is another table is another rule.
	local texts, datas, folders, pictures, grids = {}, {}, {}, {}, {} --: is(grids, Map(Number, looks.Sheet))
	--: is(datas, Map(Number, looks.Sheet)); is(texts, Map(Number, looks.Sheet)); is(folders, Map(String, looks.Sheet)); is(pictures, Map(String, looks.Sheet))
	local function text(size)
		--: is(size, Number)
		local known = texts[size] or looks.sheet(with_search({ page = { fill = ground, color = inked, halo = window_edge, size = letters, across = 1.25 * space, down = space }, top = { bottom = 0.375 }, trouble = { size = 0.875 },
			choice = { fill = pressed.fill, line = pressed.line, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft } } }, field = { selected = selected_at(window_clear), selected_line = window_clear and selected_line or nil, size = letters * size, when = { { active = true, ring = looks.NONE } } } }))
		texts[size] = known
		return known
	end
	--: is_function(text, { Number }, { looks.Sheet })
	-- What is in a file with data: a line for each entry, whose name is further in for each level.
	local function data(size)
		--: is(size, Number)
		local known = datas[size] or looks.sheet(with_search({
			page = { fill = ground, color = inked, halo = window_edge, size = letters * size, across = 0.5 * space, down = 0.5 * space },
			top = { across = 0.5, bottom = 0.375 },
			path = { size = 0.875, color = palest }, trouble = { size = 0.875 }, field = { selected = selected_at(window_clear), selected_line = window_clear and selected_line or nil, across = 0.25 },
			choice = { fill = pressed.fill, line = pressed.line, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft } } },
			table = { when = { { active = true, ring = looks.NONE } } },
			-- Of a graph: the nodes that are selected.
			plane = { when = { { active = true, ring = looks.NONE } } }, mark = { round = 0.5, when = { { chosen = true, ring = accented } } },
			row = { lay = { kind = "places", columns = { { kind = "share", of = 2 }, { kind = "share", of = 3 } }, lines = { { "name", "value" }, { "comment", "comment" }, { ".", "note" } } }, across = 0.5, down = 0.1875, round = 0.375 * round,
				when = { { hovered = true, fill = over }, { chosen = true, fill = chosen, shadows = chosen_around }, { active = true, ring = accented } } },
			font = { lay = { kind = "places", gap = 0.75, columns = { { kind = "share", of = 1 }, { kind = "fit" } }, lines = { { "one_of", "check" } } } },
			["in"] = { lay = { kind = "places", gap = 0.375, columns = { { kind = "fixed", size = 0.625 }, { kind = "share", of = 1 } }, lines = { { "mark", "said" } } } },
			color = { lay = { kind = "places", gap = 0.375, columns = { { kind = "fixed", size = 0.75 }, { kind = "share", of = 1 }, { kind = "fit" } }, lines = { { "mark", "said", "button" } } } },
			-- Triangles, as only what the row says of itself is read to those who can't see it.
			closed = { least_h = 0.625, most_h = 0.625, fill = palest, cut = { kind = "points", points = { { 0.2, 0 }, { 0.9, 0.5 }, { 0.2, 1 } } } },
			open = { least_h = 0.625, most_h = 0.625, fill = palest, cut = { kind = "points", points = { { 0, 0.2 }, { 1, 0.2 }, { 0.5, 0.9 } } } },
			box = { line = lined, round = 0.1875 * round },
			-- As high in every font.
			menu = { fill = color("solid", paper), line = lined, round = INNER * round, down = 0.25, shadows = around }, item = { across = 0.625, least_h = 1.75, most_h = 1.75, when = { { active = true, fill = soft } } },
			said = {}, swatch = { least_h = 0.75, most_h = 0.75, line = lined, round = 0.1875 * round }, number = { color = palest }, value = { before = 0.75 }, comment = { color = palest }, note = { before = 0.75, color = palest, size = 0.875 }, much = { before = 0.75, color = palest }, wrong = { before = 0.75, size = 0.875 },
		}))
		datas[size] = known
		return known
	end
	--: is_function(data, { Number }, { looks.Sheet })
	local smalls = {} --: is(smalls, Map(Number, looks.Rule))
	local function seen_in(size)
		--: is(size, Number)
		local side = M.SIDE * size
		local known = smalls[size]
		if known then return known end
		local new = { name = "rounded", of = "picture", most_h = side, most_w = side, cut = round > 0 and { kind = "round", round = INNER * round } or nil } --: is(new, looks.Rule)
		smalls[size] = new
		return new
	end
	--: is_function(seen_in, { Number }, { looks.Rule })
	-- What opens over something else is solid.
	local over_all = { fill = color("solid", paper), line = lined, round = INNER * round, down = 0.25, shadows = around } --: is(over_all, looks.Rule)
	local item = { across = 0.625, down = 0.25, when = { { active = true, fill = soft } } } --: is(item, looks.Rule)
	-- What is around the cells of a table, which are drawn in `cells`.
	local destructive = { state = "destructive", color = color("danger", danger), halo = halo_of(danger_halo(min(window, small), backdrop.window, window_halo)) } --: is(destructive, looks.When)
	local function table_(size)
		--: is(size, Number)
		local button = { fill = pressed.fill, line = pressed.line, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft }, destructive, { active = true, ring = accented } } } --: is(button, looks.Rule)
		local known = grids[size] or looks.sheet(with_search({
			page = { fill = ground, color = inked, halo = window_edge, size = letters * size, across = 0.375 * space, down = 0.375 * space },
			top = { across = 0.375, bottom = 0.375 }, trouble = { size = 0.875 }, both = { lay = { kind = "across", gap = 0.375 } }, note = { color = palest, size = 0.875 },
			choice = button, button = button, field = { fill = color("field", thin(paper, 0.5)), line = lined, across = 0.375, down = 0.125, round = 0.375 * round },
			menu = over_all, item = item,
		}))
		grids[size] = known
		return known
	end
	--: is_function(table_, { Number }, { looks.Sheet })
	-- Finding and replacing in files: what is typed and chosen above, the matches in a list, and the text of the one that is selected.
	local searches = {} --: is(searches, Map(Number, looks.Sheet))
	local function search(size)
		--: is(size, Number)
		-- A rule for each place, as something is laid by the name of its rule.
		local function label() return { size = 0.875, down = 0.1875 } end
		--: is_function(label, {}, { looks.Rule })
		local function input()
			return { fill = color("field", thin(paper, 0.5)), line = lined, across = 0.375, down = 0.125, round = 0.375 * round, selected = selected_at(window_clear), selected_line = window_clear and selected_line or nil }
		end
		--: is_function(input, {}, { looks.Rule })
		local known = searches[size] or looks.sheet({
			find_label = label(), replace_label = label(), include_label = label(), exclude_label = label(), find = input(), replace = input(), include = input(), exclude = input(),
			page = { fill = ground, color = inked, halo = window_edge, size = letters * size, across = 0.625 * space, down = 0.625 * space },
			top = { bottom = 0.5, lay = { kind = "down", gap = 0.5 } },
			typed = { lay = { kind = "places", gap = 0.375, columns = { { kind = "fit" }, { kind = "share", of = 1 }, { kind = "fit" }, { kind = "share", of = 1 } },
				lines = { { "find_label", "find", "find", "find" }, { "replace_label", "replace", "replace", "replace" }, { "include_label", "include", "exclude_label", "exclude" } } } },
			status = { size = 0.875, down = 0.3125 },
			field = { selected = selected_at(window_clear), selected_line = window_clear and selected_line or nil },
			options = { lay = { kind = "across", gap = 0.75 } }, check = { size = 0.875 }, box = { line = lined, round = 0.1875 * round },
			choice = { fill = pressed.fill, line = pressed.line, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft }, { off = true, color = palest } } },
			row = { across = 0.375, down = 0.125, round = 0.375 * round, when = { { hovered = true, fill = over }, { chosen = true, fill = chosen, shadows = chosen_around }, { active = true, ring = accented } } },
		})
		searches[size] = known
		return known
	end
	--: is_function(search, { Number }, { looks.Sheet })
	local cells = { chosen = window_clear and selected or nil, ink = ink, ground = 0, solid = paper, accent = accent, halo = window_halo > 0 and { color = paper, wide = HALO * window_halo } or nil } --: is(cells, grid_shown.Colors)
	-- wides: of the list's columns after the name, in heights of the text; nil: as tiles.
	-- is_beside: for what is said of several chosen things beside the list, with tiles of this size.
	local function folder(size, wides, is_beside)
		--: is(size, Number); is(wides, Optional(List(Number))); is(is_beside, Optional(Boolean))
		local side, key = M.SIDE * size, tostring(size) .. (wides and " " .. table.concat(wides, " ") or "") .. (is_beside and " beside" or "")
		local known = folders[key]
		if known then return known end
		local rows = { { hovered = true, fill = over }, { chosen = true, fill = chosen, shadows = chosen_around }, { state = "cut", solid = 0.4 }, { state = "held", solid = 0.4 }, { state = "away", solid = 0 }, { state = "over", ring = accented, fill = soft, shadows = around }, { active = true, ring = accented, shadows = around }, { chosen = true, active = true, shadows = chosen_around } } --: is(rows, List(looks.When))
		local table_lay, row_lay, head_lay = { kind = "tiles", gap = 0.5 * space, least = side + 1 }, { kind = "down", gap = 0.375, to_start = true }, nil
		--: is(table_lay, Optional(lays.Lay)); is(row_lay, lays.Lay); is(head_lay, Optional(lays.Lay))
		-- Where the columns have no room, what they say is on a second line.
		local narrow, row_below, head_below = 0, nil, nil --: is(row_below, Optional(lays.Lay)); is(head_below, Optional(lays.Lay))
		if wides then
			local columns, line, head = { { kind = "fixed", size = ICON }, { kind = "share", of = 1 } }, { "icon", "title" }, { ".", "head_title" }
			--: is(columns, List(lay_types.Size)); is(line, List(String)); is(head, List(String))
			for i, wide in ipairs(wides) do
				columns[#columns + 1] = { kind = "fixed", size = wide }
				line[#line + 1], head[#head + 1] = "part_" .. i, "head_" .. i
				narrow = narrow + wide + 0.75
			end
			if #wides > 0 then
				local shares, first, second, head_first, head_second = { { kind = "fixed", size = ICON } }, { "icon" }, { "icon" }, { "." }, { "." }
				--: is(shares, List(lay_types.Size)); is(first, List(String)); is(second, List(String)); is(head_first, List(String)); is(head_second, List(String))
				for i, wide in ipairs(wides) do
					shares[#shares + 1] = { kind = "share", of = wide }
					first[#first + 1], second[#second + 1], head_first[#head_first + 1], head_second[#head_second + 1] = "title", "part_" .. i, "head_title", "head_" .. i
				end
				narrow = (narrow + ICON + NAME) * size
				row_below, head_below = { kind = "places", gap = 0.5, columns = shares, lines = { first, second } }, { kind = "places", gap = 0.5, columns = shares, lines = { head_first, head_second } }
				rows[#rows + 1] = { below = narrow, lay = row_below }
			end
			table_lay, row_lay = nil, { kind = "places", gap = 0.75, columns = columns, lines = { line } }
			head_lay = { kind = "places", gap = 0.75, columns = columns, lines = { head } }
		end
		local status_marks = code_colors.marks(ink)
		local rules = {
			page = { fill = ground, color = inked, halo = window_edge, size = letters, across = 0.5 * space, down = 0.5 * space },
			table = { lay = table_lay, down = 0.25, when = { { active = true, ring = looks.NONE }, { state = "over", fill = soft } } },
			row = { lay = row_lay, across = 0.5, down = wides and 0.1875 or 0.5, round = ITEM * round, when = rows },
			-- `of`, as a page writes its style sheet before it knows what is in the rows.
			small = { of = "cell", least_h = side, most_h = side },
			middle = { of = "group", least_h = side, lay = { kind = "places", columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { ".", "seen", "." } } } },
			seen = { of = "picture", most_h = side, most_w = side },
			rounded = seen_in(size),
			middle_rounded = { of = "group", least_h = side, lay = { kind = "places", columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { ".", "rounded", "." } } } },
			words = { of = "cell", fill = sheet_fill, line = lined, round = INNER * round, across = 0.5, down = 0.375, size = 0.75, least_h = side, most_h = side },
			card = { of = "cell", fill = sheet_fill, line = lined, round = INNER * round, least_h = side, most_h = side },
			-- Something that others are in.
			place = { of = "cell", fill = color("place", thin(accent, 0.2 * tint)), line = color("place-line", thin(accent, 0.5 * edge)), round = INNER * round, across = 0.5, down = 0.375, size = 0.75, least_h = side, most_h = side },
			other = { of = "cell", fill = color("other", thin(ink, OVER * tint)), line = lined, round = INNER * round, color = palest, align = "center", down = side / 2 - 0.75, least_h = side, most_h = side },
			title = { of = "cell", align = wides and "start" or "center", size = 0.875, least_w = wides and 1 or nil },
			note = { of = "cell", align = "center", size = 0.75, color = palest },
			nothing = { color = palest, across = 1, down = 1 },
			-- A row's control keeps its room while it isn't seen, so that nothing moves when the pointer comes. It's seen while the keys are on it, wherever it's hidden otherwise.
			control = { of = "button", size = 0.75, across = 0.375, down = 0.0625, round = INNER * round, solid = 0, when = { { within = "row", hovered = true, solid = 1 }, { within = "row", chosen = true, solid = 1 }, { state = "on", solid = 1 }, { hovered = true, fill = over }, { active = true, ring = accented, solid = 1 } } },
			extras = { of = "cell", least_h = 1.375 },
			extras_group = { of = "group", lay = { kind = "places", gap = 0.375, columns = { { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { "control", "progress" } } } },
			progress = { of = "range" },
			title_group = { of = "group", lay = { kind = "down", gap = 0.125 } },
			-- A sign before a name (list_view's Feed.sign), such as how a file stands in its repository: in the colors of the marks beside changed lines of a text.
			signed = { of = "group", lay = wides and { kind = "places", gap = 0.25, columns = { { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { "sign", "signed_name" } }, over = { signed_link = "signed_name" } }
				or { kind = "places", gap = 0.25, columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { ".", "sign", "signed_name", "." } }, over = { signed_link = "signed_name" } } },
			sign = { of = "text", when = { { state = "conflicted", color = color("danger", danger) }, { state = "changed", color = color("status-changed", status_marks.changed) }, { state = "new", color = color("status-new", status_marks.added) }, { state = "ignored", color = palest } } },
			signed_name = { of = "text", align = wides and "start" or "center" },
			signed_link = { of = "link", align = wides and "start" or "center" },
			-- The layout "squares" (everything.squares). "target": where going in leads, which looks as under the pointer.
			squares = { of = "plane", when = { { active = true, ring = looks.NONE } } },
			square_inside = { of = "mark", fill = color("place", thin(accent, 0.2 * tint)), line = color("place-line", thin(accent, 0.5 * edge)), round = 0.25 * round, size = 0.6875, across = 0.25, down = 0.0625, when = { { state = "target", fill = soft }, { chosen = true, fill = chosen, shadows = chosen_around } } },
			square = { of = "mark", fill = color("other", thin(ink, OVER * tint)), line = lined, round = 0.25 * round, size = 0.6875, across = 0.25, down = 0.0625, when = { { state = "target", fill = soft }, { chosen = true, fill = chosen, shadows = chosen_around } } },
			square_more = { of = "mark", line = lined, round = 0.25 * round, size = 0.6875, color = palest, across = 0.25, down = 0.0625 },
		} --: is(rules, looks.Sheet)
		if is_beside then
			-- What is said of several chosen things beside their list (everything.side_preview): their previews as tiles without names, then what they have together, then what can be done with them.
			rules.page = { fill = ground, color = inked, halo = window_edge, size = letters, across = 0.75 * space, down = 0.75 * space }
			rules.table = { lay = { kind = "tiles", gap = 0.25 * space, least = side }, most_h = 3 * side + 1.5, when = { { active = true, ring = looks.NONE } } }
			rules.row = { lay = row_lay }
			rules.several = { of = "group", lay = { kind = "down", gap = 0.75, to_start = true } }
			rules.facts = { of = "group", lay = { kind = "down", gap = 0.1875, to_start = true } }
			rules.count = { of = "text", size = 1.125 }
			rules.kinds = { of = "text", size = 0.875, color = palest }
			rules.fact = { of = "group", lay = { kind = "places", gap = 0.75, columns = { { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { "fact_label", "fact_text" } } } }
			rules.fact_label = { of = "text", size = 0.875, color = palest }
			rules.fact_text = { of = "text", size = 0.875 }
			rules.unread = { of = "group", lay = { kind = "across", gap = 0.5 } }
			rules.actions = { of = "group", lay = { kind = "across", gap = 0.375 } }
			rules.action = { of = "button", size = 0.875, fill = pressed.fill, line = pressed.line, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft }, destructive, { active = true, ring = accented } } }
		end
		if wides and head_lay then
			rules.icon = { of = "cell", least_h = ICON, most_h = ICON }
			rules.icon_middle = { of = "group", least_h = ICON, lay = { kind = "places", columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { ".", "icon_seen", "." } }, over = { icon_over = "icon_seen", icon_going = "icon_seen" } } }
			rules.icon_seen = { of = "picture", most_h = ICON, most_w = ICON }
			-- A row's control over its picture. Its plate is this opaque whatever the look says of surfaces, as any picture can be under the sign. It hides most of
			-- the picture, so it's seen while the pointer is over the row, and for what is on but doesn't go (a paused file); what goes has the mark instead.
			local plate = color("plate", thin(paper, 0.8))
			rules.icon_over = { of = "button", size = 0.75, across = 0.375, down = 0.0625, round = INNER * round, fill = plate, solid = 0, when = { { state = "on", solid = 1 }, { state = "going", solid = 0 }, { within = "row", hovered = true, solid = 1 }, { hovered = true, fill = color("plate-over", thin(mixed(ink, paper, OVER), 0.9)) }, { active = true, ring = accented, solid = 1 } } }
			-- The mark of what goes: three bars of 2 pixels on a plate of their own, 10 pixels wide and high, at the lower corner of the picture where a line ends. It
			-- gives way to the control.
			rules.icon_going = { of = "group", least_h = ICON, lay = { kind = "places", to_end = true, columns = { { kind = "share", of = 1 }, { kind = "fit" } }, lines = { { ".", "icon_going_sign" } } }, when = { { within = "row", hovered = true, solid = 0 } } }
			rules.icon_going_sign = { of = "group", fill = plate, round = 0.125 * round, across = 0.0625, down = 0.0625, lay = { kind = "places", gap = 0.0625, columns = { { kind = "fit" }, { kind = "fit" }, { kind = "fit" } }, lines = { { "icon_going_low", "icon_going_high", "icon_going_middle" } } } }
			rules.icon_going_low = { of = "group", fill = inked, least_w = 0.125, least_h = 0.25 }
			rules.icon_going_high = { of = "group", fill = inked, least_w = 0.125, least_h = 0.5 }
			rules.icon_going_middle = { of = "group", fill = inked, least_w = 0.125, least_h = 0.375 }
			rules.icon_place = { of = "group", fill = color("place", thin(accent, 0.2 * tint)), line = color("place-line", thin(accent, 0.5 * edge)), round = INNER * round, least_h = ICON }
			rules.icon_control = { of = "group", fill = color("other", thin(ink, OVER * tint)), line = lined, round = INNER * round, least_h = ICON, lay = { kind = "places", columns = { { kind = "share", of = 1 }, { kind = "fit" }, { kind = "share", of = 1 } }, lines = { { ".", "control", "." } } } }
			rules.icon_other = { of = "group", fill = color("other", thin(ink, OVER * tint)), line = lined, round = INNER * round, least_h = ICON }
			rules.head = { of = "group", lay = head_lay, before = 0.5, after = 0.5 + BAR, down = 0.125, when = head_below and { { below = narrow, lay = head_below } } or nil }
			rules.head_title = { of = "button", size = 0.8125, color = palest, down = 0.125, round = INNER * round, when = { { hovered = true, fill = over }, { active = true, ring = accented } } }
			for i in ipairs(wides) do
				rules["part_" .. i] = { of = "cell", size = 0.8125, color = palest }
				rules["head_" .. i] = { of = "button", size = 0.8125, color = palest, down = 0.125, round = INNER * round, when = { { hovered = true, fill = over }, { active = true, ring = accented } } }
			end
		end
		known = looks.sheet(rules)
		folders[key] = known
		return known
	end
	--: is_function(folder, { Number, Optional(List(Number)), Optional(Boolean) }, { looks.Sheet })
	-- “mark”: what goes when it's cropped. “draft”: what stays.
	-- trying: a color instead of the one that is set.
	local own_behind = colors.picture_background.value
	local function picture(behind, trying)
		--: is(behind, String); is(trying, Optional(Number))
		local filled = trying or own_behind or paper
		-- What is written on it is in the usual color, which may be hard to read on another ground.
		local is_hard = behind == "color" and contrast(ink, mixed(filled, paper, floor(filled / 2 ^ 24) % 256 / 255)) < 4.5
		local page = { color = inked, halo = halo_of(outlined or (behind == "nothing" or is_hard) and 1 or 0), size = letters } --: is(page, looks.Rule)
		if behind == "color" then page.fill = color("behind", filled)
		elseif behind == "checkerboard" then page.behind = { { kind = "picture", picture = M.CHECKERS, mode = "tile", wide = SQUARE * 2 } } end
		local outline = look.crop_tool.outline_scale.value
		local known = not trying and pictures[behind] or looks.sheet({ page = page, trouble = { size = 0.875 }, both = { lay = { kind = "across", gap = 0.375 } },
			choice = { fill = pressed.fill, line = pressed.line, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft } } },
			plane = { when = { { active = true, ring = looks.NONE } } }, mark = { fill = color("cut", thin(colors.crop_shade.value, look.crop_tool.shade_opacity.value)) },
			draft = { name = "kept", shadows = outline > 0 and { { x = 0, y = 0, blur = 0, spread = 0.125 * outline, color = color("kept-around", paper) }, { x = 0, y = 0, blur = 0, spread = 0.0625 * outline, color = color("kept-line", ink) } } or nil } })
		if not trying then pictures[behind] = known end
		return known
	end
	--: is_function(picture, { String, Optional(Number) }, { looks.Sheet })
	local own_button = { fill = pressed.fill, line = pressed.line, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft }, { active = true, ring = accented } } } --: is(own_button, looks.Rule)
	local document = { ink = ink, pale = pale, line = thin(line, max(0.5, 0.8 * edge)), accent = accent, raised = thin(ink, 0.08), letters = letters, own_paper = is_opacity_set and window or 1, halo = window_halo > 0 and { color = paper, wide = HALO * window_halo } or nil,
		sheet = looks.sheet(with_search({ page = { fill = ground, color = inked, halo = window_edge, size = letters }, top = { across = 1.25 * space }, trouble = { size = 0.875, down = 0.375 }, search_bar = { lay = { kind = "across", gap = 0.5 }, down = 0.5 },
			choice = { fill = pressed.fill, line = pressed.line, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft } } },
			-- Instead of the document: why it isn't there, and buttons that change that.
			says = { across = 1, down = 0.75, lay = { kind = "down", gap = 0.625 } }, buttons = { lay = { kind = "across", gap = 0.375 } } })) } --: is(document, Document)
	return {
		readable = is_readable, fade_below = look.stacking.fade_below.value, edit_on_open = look.edit_on_open.value, document = document, search = search, folder = folder, data = data, table = table_, cells = cells, seen_in = seen_in, text = text, picture = picture, picture_background = own_behind, behind = look.transparent_picture_background.value, background = background, picture_mode = look.picture.scaling_mode.value, insets = look.picture.nine_patch_edges_pixels.value, through = look.click_through_empty_space.value,
		lists = arranged(look), font = font, code_font = code_font, editor = look.text_editor, hides = hidden_by(look.window_controls), button_content = look.button_content.value, model = look.model, help = { problems = look.typing_help.problem_markers.value, completion = look.typing_help.completion_suggestions.value, explanations = look.typing_help.hover_explanations.value },
		font_file = looks.sheet({ page = { fill = ground, color = inked, halo = window_edge, size = letters }, top = { across = 1, down = 0.75, lay = { kind = "down", gap = 0.25 } }, heading = { size = 1.25 }, about = { of = "text", color = palest, size = 0.875 },
			buttons = { of = "group", lay = { kind = "across", gap = 0.375 } }, choice = { of = "button", fill = pressed.fill, line = pressed.line, across = 0.625, down = 0.25, round = 0.375 * round, when = { { hovered = true, fill = soft }, { active = true, ring = accented } } },
			field = { fill = color("field", thin(paper, 0.5)), line = lined, across = 0.5, down = 0.3125, round = 0.375 * round, selected = selected_at(window_clear), selected_line = window_clear and selected_line or nil } }),
		unknown = looks.sheet({ page = { fill = ground, color = inked, halo = window_edge, size = letters, across = 1, down = 1 }, text = {} }),
		sharing = looks.sheet({
			page = { fill = ground, color = inked, halo = window_edge, size = letters, across = 1.25 * space, down = 1.25 * space },
			everything = { lay = { kind = "down", gap = 0.75 * space } }, heading = { size = 1.125 },
			button = own_button, choice = own_button, box = { line = lined, round = 0.1875 * round }, about = { color = palest, size = 0.875 },
			scan = { lay = { kind = "down", gap = 0.5 * space } }, address = { color = palest, size = 0.875 },
			actions = { lay = { kind = "across", gap = 0.5 * space } }, device = { lay = { kind = "down", gap = 0.25 * space } },
			menu = over_all, item = item,
		}),
		palette = looks.sheet({
			page = { fill = color("ground", thin(paper, finder)), color = inked, halo = finder_edge, size = letters },
			top = { across = 0.75, down = 0.75 },
			words = { selected = selected_at(finder_clear), selected_line = finder_clear and selected_line or nil, size = 1.25, across = 0.25, down = 0.25, when = { { active = true, ring = looks.NONE } } },
			table = { across = 0.5, bottom = 0.5, when = { { active = true, ring = looks.NONE } } },
			row = { lay = { kind = "places", gap = 0.75, columns = { { kind = "fixed", size = 2.25 }, { kind = "fit" }, { kind = "share", of = 1 }, { kind = "fit" } }, lines = { { "small", "label", "note", "hint" } } }, across = 0.5, down = 0.25, round = 0.375 * round,
				when = { { hovered = true, fill = found_over }, { chosen = true, fill = found, shadows = found_around } } },
			small = { least_h = 1.75, most_h = 1.75 }, seen = { most_h = 1.75, most_w = 2.25 },
			label = { down = 0.125, when = { { state = "destructive", color = color("danger", danger), halo = halo_of(danger_halo(finder, backdrop.finder, finder_halo)) } } }, note = { down = 0.125, color = palest }, hint = { down = 0.125, color = palest }, key = { color = palest, line = lined, across = 0.375, round = 0.1875 * round, when = { { hovered = true, fill = soft } } },
			nothing = { color = palest, across = 1, down = 0.5 },
			help = { color = palest, size = 0.875, across = 0.3 },
		}),
		colors = colors_at(menu), marking = colors_at(marking), panel = colors_at(panel), opaque = colors_at(1), backdrop = backdrop, marking_opacity = marking, panel_opacity = panel,
		line = thin(mixed(line, ink, 0.75), edge), round = { window = WINDOW * round, control = CONTROL * round }, window = window, checkers = { one = mixed(paper, ink, 0.92), other = mixed(paper, ink, 0.75) },
	}
end
--: is_function(M.new, { declared_settings.Layer, Boolean, Optional(Number), choices.Choice, choices.Choice, Boolean, Boolean }, { Seen })

return M
