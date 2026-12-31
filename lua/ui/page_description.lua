-- The content of a UI as data, shown in a window (ui.window_renderer) or as a page (ui.page): what there is and what can be done with it, not where it is or how it looks. `look` names the style
-- rule. Every kind has an equivalent in HTML.
local controls = require("ui.control")
local documents = require("documents.document")
local elements = require("ui.elements")
local fields = require("ui.text_field")
local lists = require("ui.list")
local looks = require("ui.style_sheets")
local planes = require("ui.zoomable_plane")
local toolbars = require("ui.toolbar")

local M = {}

-- What every kind of element has, and a dialog.
-- key: identity, unique among siblings. Combined with the keys of the enclosing groups, focus and scroll positions are stored under it. A group with the key "" is transparent: its
-- children count as siblings of what surrounds it, and it can't have a menu.
-- style_rule: a rule applied over that of the kind. states: names defined by the program, for conditions in looks.
--: StyledElement = { key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)) }

-- heading_level: from 1, the highest and the usual one, to 6.
--: Heading = { discriminator = "heading", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), text = String, heading_level = Optional(Number) }
--: extends(Heading, StyledElement)
-- live: announced to screen readers when it changes: "status" when convenient, "alert" immediately, for errors. A status must already exist, with the text "", before it has a message.
-- done: progress from 0 to 1. The text is then a progress bar with the name `label` and the value `text`. letters: as those of a Field.
--: Text = { discriminator = "text", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), text = String, letters = Optional(String), live = Optional(String), label = Optional(String), done = Optional(Number) }
--: extends(Text, StyledElement)
-- picture: a name that the program resolves for ui.window_renderer and ui.page. label: the alternative text; "" if it adds nothing to the surrounding text.
--: Picture = { discriminator = "picture", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), picture = String, label = String }
--: extends(Picture, StyledElement)
-- to: an address starting with http:, https:, mailto:, /, # or ?. picture: shown before the text; `lay` in the rule can arrange them as "picture" and "text".
--: Link = { discriminator = "link", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), text = String, label = Optional(String), picture = Optional(String), target_url = String }
--: extends(Link, StyledElement)
-- An item of a menu. checked: "true" or "false" for toggles. line: a separator above it. items: a submenu. opens, keys: as for buttons; keys only work in the menu of a page.
--: Item = { states = Optional(List(String)), keys = Optional(List(String)), key = String, text = String, press = Optional(Function({}, {})), is_disabled = Optional(Boolean), checked_state = Optional(String), line = Optional(Boolean), items = Optional(Function({}, { List(Item) })), opens = Optional(String) }
-- label: its name, if it isn't the text. off: disabled. keys: shortcuts such as "ctrl+shift+z" that work regardless of focus, unless a text field uses them.
-- menu: opens a menu instead of calling press. opens, closes: the key of the dialog that `press` opens or closes, so that a page can do it without the program. The dialog belongs to the
-- first button that opens it, and returns the focus there.
--: Button = { discriminator = "button", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), text = String, label = Optional(String), picture = Optional(String), press = Optional(Function({}, {})), is_disabled = Optional(Boolean), keys = Optional(List(String)), menu = Optional(Function({}, { List(Item) })), opens = Optional(String), closes = Optional(String) }
--: extends(Button, StyledElement)
-- Its editor says whether it is of one line or several. done(how): "enter" (only of one line), "escape", or "left" when the
-- focus goes elsewhere. letters: "fixed", or the name of a family of fonts, if it isn't written in those of everything else (ui.elements' Person);
-- tab: how many spaces a tab goes at most, 8 if nothing is said; hangs: whether wrapped lines are indented like the line they belong to; numbers: whether line numbers are beside it; colors: for what its coloring finds, if not ui.code_colors'.
--: Field = { discriminator = "field", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), label = String, field = fields.Field, letters = Optional(String), tab = Optional(Number), should_indent_wrapped_lines = Optional(Boolean), numbers = Optional(Boolean), display_options = Optional(elements.TextFieldDisplayOptions), colors = Optional(Map(String, Number)), search = Optional(Boolean), on_editing_ended = Optional(Function({ String }, {})) }
--: extends(Field, StyledElement)
-- checked: "true", "false", or "mixed" when it stands for several that differ; set is given what it is to be. label: its name if it isn't the text.
--: Check = { discriminator = "check", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), text = String, label = Optional(String), checked_state = String, set = Function({ Boolean }, {}), off = Optional(Boolean) }
--: extends(Check, StyledElement)
-- One item of source: a dropdown list, or with `spread` in its rule, radio buttons, which are styled as checks in the state "one".
--: Choose = { discriminator = "one_of", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), label = String, source = controls.Source, value = Optional(String), set = Function({ String }, {}), off = Optional(Boolean) }
--: extends(Choose, StyledElement)
-- A slider for a value from 0 to 1. text: the value in words, such as "1:02 of 3:40". set(value, is_dragged): is_dragged while the pointer moves it, and at the end false.
-- wave: the waveform of what it goes through, drawn in a window where the slider is long enough. live: as ui.toolbar's Slider has it: the value at this moment, which
-- a window draws instead of `value`, anew by itself.
--: Range = { discriminator = "range", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), label = String, value = Number, text = String, set = Function({ Number, Boolean }, {}), off = Optional(Boolean), waveform = Optional(toolbars.Wave), live = Optional(Function({}, { Number })) }
--: extends(Range, StyledElement)
-- A share from 0 to 1 that is shown as a bar and can't be changed, such as how full a disk is: ARIA's meter. text: the value in words, such as "62%".
--: Meter = { discriminator = "meter", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), label = String, value = Number, text = String }
--: extends(Meter, StyledElement)
-- A collapsible section. The content only exists while it's open.
--: Unfold = { discriminator = "unfold", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), text = String, open = Boolean, set = Function({ Boolean }, {}), inside = PageElement }
--: extends(Unfold, StyledElement)
-- is_navigation: links to elsewhere, a landmark for screen readers. menu: a context menu. It makes the group focusable, so that it can be opened with the keyboard.
--: Group = { discriminator = "group", is_navigation = Optional(Boolean), key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), label = Optional(String), children = List(PageElement), menu = Optional(Function({}, { List(Item) })) }
--: extends(Group, StyledElement)

-- A table cell: a text, or anything else but another table. look: its name is that of the cell's place in the arrangement of the row.
--: Cell = { style_rule = looks.Rule, states = Optional(List(String)), text = Optional(String), page_element = Optional(PageElement) }
--: Column = { name = String }
-- Any number of rows, by key. As the page's `main` it uses the available height of a window; elsewhere it's as high as its rows, up to the rule's most_h, or 20.
-- like: cells with every look that one in a row can have. A page needs it where the rows aren't known when its style is made (browser_client.sheets); nil: they have no look of their own.
-- row(key, is_unseen): the cells. is_unseen: nobody can see it yet, so what costs something to get can be left out; it's asked for again later. can_drag: in a page, all of a row can be dragged, not only a link or picture in it. shows: identifies the current content if that can change; each has its own scroll position.
-- list: selection and keyboard handling; without it nothing can be selected. keys: shortcuts beyond those of every list. menu(): actions for the selection.
--: Table = { like = Optional(List(Cell)), discriminator = "table", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), row_look = Optional(looks.Rule), name = String, columns = List(Column), source = controls.Source, content_key = Optional(String), row = Function({ String, Boolean }, { List(Cell) }), can_drag = Optional(Boolean), row_states = Optional(Function({ String }, { List(String) })), list = Optional(lists.ListBox), keys = Optional(List(String)), menu = Optional(Function({}, { List(Item) })) }
--: extends(Table, StyledElement)
-- A zoomable surface that scrolls both ways. w, h: its size in whole units, one of which is a logical pixel at 100 %. picture: stretched to fill it. plane: the zoom state, from ui.persistent_state.
-- Its look can't have padding.
-- fills: pictures behind it that fill what is seen of it, however it's scrolled; another list whenever anything of them has changed, also what a name stands for.
-- over: drawn over the picture and below the marks (ui.zoomable_plane). In a page, a script has to be there that draws it.
-- marks: items on the surface, by key, with looks of the kind "mark"; later ones are on top. list: which marks are selected. It must be the same list as that of a table with a row for each
-- mark, because the marks themselves are only accessible with a pointer. Selecting a row scrolls its mark into view, and the other way round.
-- What the user is drawing (plane:give()) is on top of the marks.
-- held: elements of a window at places on the surface (ui.zoomable_plane's Held). A page doesn't show them.
--: Plane = { discriminator = "plane", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), label = String, w = Number, h = Number, picture = Optional(String), background_images = Optional(List(looks.Picture)), plane = planes.Plane, overlay = Optional(planes.PlaneOverlay), placed_elements = Optional(List(planes.PlacedElement)), marks = Optional(List(planes.PlaneMark)), list = Optional(lists.ListBox), press = Optional(Function({ controls.PressEvent }, {})) }
--: extends(Plane, StyledElement)
--: extends(Plane, planes.On)
-- A document from elsewhere, such as HTML, with its own styles and scrolling. As the page's main it fills the page; elsewhere it's as high as its content, up to 20.
-- document: a name that the program resolves for ui.window_renderer (pages.document_element) and ui.page (a frame address, pages.sandboxed_iframe).
--: Document = { discriminator = "document", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), document = String, label = String }
--: extends(Document, StyledElement)
-- A text with paragraphs, headings, lists and so on, as a part of what is around it: as high as its content, in the look of the page. content_blocks: as readers of documents give them (documents.document).
-- Its rule is about all of it. What is in it has the rules of the kinds heading, text (a paragraph), link and picture, and of ui.formatted_text_styles' PARTS.
-- The address of a picture is a name, as in Picture. Links lead where those of the kind link can, or to "#" and the name of a heading of the same text.
-- What can't be shown yet, such as a formula, is there as it's written, and marked.
--: FormattedText = { discriminator = "formatted_text", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), content_blocks = List(documents.Block) }
--: extends(FormattedText, StyledElement)
--: PageElement = OneOf(Heading, Text, Picture, Link, Button, Field, Check, Choose, Range, Meter, Unfold, Group, Table, Plane, Document, FormattedText)

-- A modal dialog. close(): called for Escape.
--: Dialog = { discriminator = "dialog", key = String, style_rule = Optional(looks.Rule), states = Optional(List(String)), name = String, open = Boolean, close = Function({}, {}), children = List(PageElement) }
--: extends(Dialog, StyledElement)

-- look: all rules, by name. top: always visible. main: scrolls if it's longer than the page; a multi-line field, a plane or a document fills the page. side: beside such a main, or below it
-- if the page is narrower than 48 text heights; it scrolls separately. If it only has a table, that fills it and scrolls by itself. menu(): actions for the whole page. Their shortcuts always work. The program that shows the page decides how the menu
-- is opened.
--: Page = { menu = Optional(Function({}, { List(Item) })), title = String, style_sheet = looks.Sheet, top = List(PageElement), main = PageElement, sidebar = Optional(Group), dialogs = Optional(List(Dialog)) }


-- page.side, or nil. An error if main can't have one.
function M.side_of(page)
	--: is(page, Page)
	--: returns(Optional(Group))
	local main, side = page.main, page.sidebar
	if side and not (main.discriminator == "plane" or main.discriminator == "document" or main.discriminator == "field" and main.field:has_lines()) then
		error("only what fills the page can have something beside it: a plane, a document, or a field of several lines", 0)
	end
	return side
end

-- Whether a link may have this address. Others, such as javascript:, could run code in the page.
function M.is_address(to)
	--: is(to, String)
	--: returns(Boolean)
	return to:find("^[Hh][Tt][Tt][Pp][Ss]?://") ~= nil or to:find("^[Mm][Aa][Ii][Ll][Tt][Oo]:") ~= nil or to:find("^[/?#]") ~= nil
end

-- Whether all options are visible at once.
function M.is_spread(el, sheet)
	--: is(el, Choose)
	--: is(sheet, looks.Sheet)
	--: returns(Boolean)
	local own, all = el.style_rule, sheet.one_of
	return own ~= nil and own.spread == true or all ~= nil and all.spread == true
end

return M
