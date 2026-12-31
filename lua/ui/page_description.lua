-- The content of a UI as data, shown in a window (ui.window_renderer) or as a page (ui.page): what there is and what can be done with it, not where it is or how it looks. `look` names the style
-- rule. Every kind has an equivalent in HTML.
local controls = require("ui.control")
local elements = require("ui.elements")
local text_fields = require("ui.text_field")
local list_boxes = require("ui.list")
local style_sheets = require("ui.style_sheets")
local zoomable_planes = require("ui.zoomable_plane")
local toolbar = require("ui.toolbar")

local M = {}

-- key: identity, unique among siblings. Combined with the keys of the enclosing groups, focus and scroll positions are stored under it. A group with the key "" is transparent: its
-- children count as siblings of what surrounds it, and it can't have a menu.
-- look: a rule applied over that of the kind. states: names defined by the program, for conditions in looks. picture: a name that the program resolves for ui.window_renderer and ui.page.
--: HeadingElement = { discriminator = "heading", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), text = String }
-- live: announced to screen readers when it changes: "status" when convenient, "alert" immediately, for errors. A status must already exist, with the text "", before it has a message.
-- done: progress from 0 to 1. The text is then a progress bar with the name `label` and the value `text`. letters: as those of a Field.
--: TextElement = {
--:   discriminator = "text", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), text = String,
--:   font_family = Optional(String), live_region_politeness = Optional(String), accessible_name = Optional(String), progress = Optional(Number),
--: }
-- label: the alternative text; "" if it adds nothing to the surrounding text.
--: PictureElement = {
--:   discriminator = "picture", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), picture_name = String,
--:   alternative_text = String,
--: }
-- to: an address starting with http:, https:, mailto:, /, # or ?. picture: shown before the text; `lay` in the rule can arrange them as "picture" and "text".
--: LinkElement = {
--:   discriminator = "link", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), text = String,
--:   accessible_name = Optional(String), picture_name = Optional(String), target_url = String,
--: }
-- An item of a menu. checked: "true" or "false" for toggles. line: a separator above it. items: a submenu. opens, keys: as for buttons; keys only work in the menu of a page.
--: MenuItem = {
--:   state_names = Optional(List(String)), shortcuts = Optional(List(String)), key = String, text = String, press = Optional(Function({}, {})),
--:   is_disabled = Optional(Boolean), checked_state = Optional(String), has_separator_above = Optional(Boolean),
--:   list_submenu_items = Optional(Function({}, { List(MenuItem) })), opened_dialog_key = Optional(String),
--: }
-- label: its name, if it isn't the text. off: disabled. keys: shortcuts such as "ctrl+shift+z" that work regardless of focus, unless a text field uses them.
-- menu: opens a menu instead of calling press. opens, closes: the key of the dialog that `press` opens or closes, so that a page can do it without the program. The dialog belongs to the
-- first button that opens it, and returns the focus there.
--: ButtonElement = {
--:   discriminator = "button", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), text = String,
--:   accessible_name = Optional(String), picture_name = Optional(String), press = Optional(Function({}, {})), is_disabled = Optional(Boolean),
--:   shortcuts = Optional(List(String)), list_menu_items = Optional(Function({}, { List(MenuItem) })), opened_dialog_key = Optional(String), closed_dialog_key = Optional(String),
--: }
-- Its editor says whether it is of one line or several. done(how): "enter" (only of one line), "escape", or "left" when the
-- focus goes elsewhere. letters: "fixed", or the name of a family of fonts, if it isn't written in those of everything else (ui.elements' Person);
-- tab: how many spaces a tab goes at most, 8 if nothing is said; hangs: whether wrapped lines are indented like the line they belong to; numbers: whether line numbers are beside it; colors: for what its coloring finds, if not ui.code_colors'.
--: FieldElement = {
--:   discriminator = "field", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), accessible_name = String,
--:   text_field = text_fields.Field, font_family = Optional(String), tab_width = Optional(Number), should_indent_wrapped_lines = Optional(Boolean),
--:   has_line_numbers = Optional(Boolean), display_options = Optional(elements.TextFieldDisplayOptions), highlight_colors = Optional(Map(String, Number)),
--:   is_search_field = Optional(Boolean), on_editing_ended = Optional(Function({ String }, {})),
--: }
-- checked: "true", "false", or "mixed" when it stands for several that differ; set is given what it is to be. label: its name if it isn't the text.
--: CheckboxElement = {
--:   discriminator = "check", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), text = String,
--:   accessible_name = Optional(String), checked_state = String, set_checked = Function({ Boolean }, {}), is_disabled = Optional(Boolean),
--: }
-- One item of source: a dropdown list, or with `spread` in its rule, radio buttons, which are styled as checks in the state "one".
--: SingleChoiceElement = {
--:   discriminator = "one_of", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), accessible_name = String,
--:   item_source = controls.ItemSource, selected_key = Optional(String), set_selected_key = Function({ String }, {}), is_disabled = Optional(Boolean),
--: }
-- A slider for a value from 0 to 1. text: the value in words, such as "1:02 of 3:40". set(value, is_dragged): is_dragged while the pointer moves it, and at the end false.
-- wave: the waveform of what it goes through, drawn in a window where the slider is long enough. live: as ui.toolbar's Slider has it: the value at this moment, which
-- a window draws instead of `value`, anew by itself.
--: SliderElement = {
--:   discriminator = "range", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), accessible_name = String,
--:   value = Number, value_text = String, set_value = Function({ Number, Boolean }, {}), is_disabled = Optional(Boolean), waveform = Optional(toolbar.Waveform),
--:   get_live_value = Optional(Function({}, { Number })),
--: }
-- A share from 0 to 1 that is shown as a bar and can't be changed, such as how full a disk is: ARIA's meter. text: the value in words, such as "62%".
--: MeterElement = {
--:   discriminator = "meter", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), accessible_name = String,
--:   value = Number, value_text = String,
--: }
-- A collapsible section. The content only exists while it's open.
--: DisclosureElement = {
--:   discriminator = "unfold", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), text = String,
--:   is_open = Boolean, set_open = Function({ Boolean }, {}), content = PageElement,
--: }
-- is_navigation: links to elsewhere, a landmark for screen readers. menu: a context menu. It makes the group focusable, so that it can be opened with the keyboard.
--: GroupElement = {
--:   discriminator = "group", is_navigation = Optional(Boolean), key = String, style_rule = Optional(style_sheets.StyleRule),
--:   state_names = Optional(List(String)), accessible_name = Optional(String), children = List(PageElement),
--:   list_menu_items = Optional(Function({}, { List(MenuItem) })),
--: }

-- A table cell: a text, or anything else but another table. look: its name is that of the cell's place in the arrangement of the row.
--: TableCell = { style_rule = style_sheets.StyleRule, state_names = Optional(List(String)), text = Optional(String), page_element = Optional(PageElement) }
--: TableColumn = { name = String }
-- Any number of rows, by key. As the page's `main` it uses the available height of a window; elsewhere it's as high as its rows, up to the rule's most_h, or 20.
-- like: cells with every look that one in a row can have. A page needs it where the rows aren't known when its style is made (browser_client.sheets); nil: they have no look of their own.
-- row(key, is_unseen): the cells. is_unseen: nobody can see it yet, so what costs something to get can be left out; it's asked for again later. can_drag: in a page, all of a row can be dragged, not only a link or picture in it. shows: identifies the current content if that can change; each has its own scroll position.
-- list: selection and keyboard handling; without it nothing can be selected. keys: shortcuts beyond those of every list. menu(): actions for the selection.
--: TableElement = {
--:   sample_cells = Optional(List(TableCell)), discriminator = "table", key = String, style_rule = Optional(style_sheets.StyleRule),
--:   state_names = Optional(List(String)), row_style_rule = Optional(style_sheets.StyleRule), accessible_name = String, columns = List(TableColumn), item_source = controls.ItemSource,
--:   content_key = Optional(String), create_row_cells = Function({ String, Boolean }, { List(TableCell) }), is_row_draggable = Optional(Boolean),
--:   get_row_state_names = Optional(Function({ String }, { List(String) })), list_box = Optional(list_boxes.ListBox), shortcuts = Optional(List(String)),
--:   list_menu_items = Optional(Function({}, { List(MenuItem) })),
--: }
-- A zoomable surface that scrolls both ways. w, h: its size in whole units, one of which is a logical pixel at 100 %. picture: stretched to fill it. plane: the zoom state, from ui.persistent_state.
-- Its look can't have padding.
-- fills: pictures behind it that fill what is seen of it, however it's scrolled; another list whenever anything of them has changed, also what a name stands for.
-- over: drawn over the picture and below the marks (ui.zoomable_plane). In a page, a script has to be there that draws it.
-- marks: items on the surface, by key, with looks of the kind "mark"; later ones are on top. list: which marks are selected. It must be the same list as that of a table with a row for each
-- mark, because the marks themselves are only accessible with a pointer. Selecting a row scrolls its mark into view, and the other way round.
-- What the user is drawing (plane:give()) is on top of the marks.
-- held: elements of a window at places on the surface (ui.zoomable_plane's Held). A page doesn't show them.
--: PlaneElement = {
--:   discriminator = "plane", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), accessible_name = String, content_width = Number,
--:   content_height = Number, picture_name = Optional(String), background_images = Optional(List(style_sheets.PictureLayer)), plane_view = zoomable_planes.PlaneView,
--:   overlay = Optional(zoomable_planes.PlaneOverlay), placed_elements = Optional(List(zoomable_planes.PlacedElement)),
--:   marks = Optional(List(zoomable_planes.PlaneMark)), list_box = Optional(list_boxes.ListBox), on_press = Optional(Function({ controls.PressEvent }, {})),
--: }
--: extends(PlaneElement, zoomable_planes.PlaneContent)
-- A document from elsewhere, such as HTML, with its own styles and scrolling. As the page's main it fills the page; elsewhere it's as high as its content, up to 20.
-- document: a name that the program resolves for ui.window_renderer (pages.document_element) and ui.page (a frame address, pages.sandboxed_iframe).
--: DocumentElement = {
--:   discriminator = "document", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), document_name = String,
--:   accessible_name = String,
--: }
--: PageElement = OneOf(HeadingElement, TextElement, PictureElement, LinkElement, ButtonElement, FieldElement, CheckboxElement, SingleChoiceElement, SliderElement, MeterElement, DisclosureElement, GroupElement, TableElement, PlaneElement, DocumentElement)

-- A modal dialog. close(): called for Escape.
--: DialogElement = {
--:   discriminator = "dialog", key = String, style_rule = Optional(style_sheets.StyleRule), state_names = Optional(List(String)), accessible_name = String,
--:   is_open = Boolean, close = Function({}, {}), children = List(PageElement),
--: }

-- look: all rules, by name. top: always visible. main: scrolls if it's longer than the page; a multi-line field, a plane or a document fills the page. side: beside such a main, or below it
-- if the page is narrower than 48 text heights; it scrolls separately. If it only has a table, that fills it and scrolls by itself. menu(): actions for the whole page. Their shortcuts always work. The program that shows the page decides how the menu
-- is opened.
--: Page = {
--:   list_menu_items = Optional(Function({}, { List(MenuItem) })), title = String, style_sheet = style_sheets.StyleSheet, header_elements = List(PageElement), main_element = PageElement,
--:   sidebar = Optional(GroupElement), dialogs = Optional(List(DialogElement)),
--: }


-- page.side, or nil. An error if main can't have one.
function M.get_sidebar(page)
	--: is(page, Page)
	--: returns(Optional(GroupElement))
	local main, sidebar = page.main_element, page.sidebar
	if sidebar and not (main.discriminator == "plane" or main.discriminator == "document" or main.discriminator == "field" and main.text_field:is_multiline()) then
		error("only what fills the page can have something beside it: a plane, a document, or a field of several lines", 0)
	end
	return sidebar
end

-- Whether a link may have this address. Others, such as javascript:, could run code in the page.
function M.is_allowed_link_url(url)
	--: is(url, String)
	--: returns(Boolean)
	return url:find("^[Hh][Tt][Tt][Pp][Ss]?://") ~= nil or url:find("^[Mm][Aa][Ii][Ll][Tt][Oo]:") ~= nil or url:find("^[/?#]") ~= nil
end

-- Whether all options are visible at once.
function M.shows_all_options(element, style_sheet)
	--: is(element, SingleChoiceElement)
	--: is(style_sheet, style_sheets.StyleSheet)
	--: returns(Boolean)
	local rule, kind_rule = element.style_rule, style_sheet.one_of
	return rule ~= nil and rule.should_show_all_options == true or kind_rule ~= nil and kind_rule.should_show_all_options == true
end

return M
