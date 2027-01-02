-- Provides the accessible objects of windows (ui.accessibility_tree) over AT-SPI, the protocol of screen readers on Linux, which uses a
-- D-Bus connection of its own. The interfaces are described in the `xml` folder of at-spi2-core. Roles and states are mapped as in the Core
-- Accessibility API Mappings of the W3C.
--
-- Requests can arrive at any time while a window is idle, and are answered on demand. report_changes() only checks objects that were
-- requested before, and sends events for their changes.
local scroll_bars = require("ui.bar")
local change_tracking = require("object_store.change_tracking")
local dbus = require("dbus.polled_connection")
local text_edit = require("text.edit")
local editor = require("text.editor")
local controls = require("ui.control")
local text_fields = require("ui.text_field")
local accessibility_trees = require("ui.accessibility_tree")
local text_segmentation = require("unicode.segmentation")
local element_trees = require("ui.element_tree")
local text_field_renderer = require("ui.text_field_renderer")
local piece_tree = require("text.piece_tree")
local utf8 = require("unicode.utf8")
local dbus_value = require("dbus.variant_values")

local M = {}

local floor, max, min = math.floor, math.max, math.min

local ACCESSIBLE_PATH_PREFIX = "/org/a11y/atspi/accessible/"
local ROOT_PATH, NULL_PATH, CACHE_PATH = ACCESSIBLE_PATH_PREFIX .. "root", "/org/a11y/atspi/null", "/org/a11y/atspi/cache"
local REGISTRY_NAME, REGISTRY_PATH = "org.a11y.atspi.Registry", "/org/a11y/atspi/registry"
local INTERFACE_PREFIX, PROPERTIES_INTERFACE = "org.a11y.atspi.", "org.freedesktop.DBus.Properties"

-- The AT-SPI role for each ARIA role. number: its value in AtspiRole.
--: AtspiRole = { number = Number, name = String }
local ATSPI_ROLES_BY_ARIA_ROLE = {
	alert = { number = 2, name = "alert" }, status = { number = 54, name = "status bar" }, alertdialog = { number = 16, name = "dialog" }, application = { number = 78, name = "embedded" },
	button = { number = 43, name = "button" }, checkbox = { number = 7, name = "check box" },
	columnheader = { number = 57, name = "table column header" }, combobox = { number = 11, name = "combo box" }, dialog = { number = 16, name = "dialog" },
	cell = { number = 56, name = "table cell" }, grid = { number = 55, name = "table" },
	treegrid = { number = 66, name = "tree table" },
	gridcell = { number = 56, name = "table cell" }, row = { number = 90, name = "table row" },
	table = { number = 55, name = "table" }, group = { number = 39, name = "panel" }, heading = { number = 83, name = "heading" }, img = { number = 27, name = "image" },
	listbox = { number = 98, name = "list box" }, menu = { number = 33, name = "menu" }, meter = { number = 103, name = "level bar" },
	menuitem = { number = 35, name = "menu item" }, menuitemcheckbox = { number = 8, name = "check menu item" },
	menuitemradio = { number = 45, name = "radio menu item" }, option = { number = 32, name = "list item" },
	password = { number = 40, name = "password text" }, radio = { number = 44, name = "radio button" }, radiogroup = { number = 39, name = "panel" },
	link = { number = 88, name = "link" }, deletion = { number = 125, name = "content deletion" }, insertion = { number = 126, name = "content insertion" },
	progressbar = { number = 42, name = "progress bar" }, scrollbar = { number = 48, name = "scroll bar" }, separator = { number = 50, name = "separator" },
	terminal = { number = 60, name = "terminal" }, slider = { number = 51, name = "slider" }, text = { number = 29, name = "label" }, textbox = { number = 79, name = "entry" },
	["title bar"] = { number = 104, name = "title bar" }, window = { number = 23, name = "frame" },
}
--: is(ATSPI_ROLES_BY_ARIA_ROLE, Map(String, AtspiRole))
local UNKNOWN_ROLE = { number = 67, name = "unknown" }
-- The roles whose `value_text` is a number from 0 to 1 that the user can't change.
local ROLES_WITH_READ_ONLY_VALUE = { progressbar = true, meter = true } --: is(ROLES_WITH_READ_ONLY_VALUE, Set(String))
--: is(UNKNOWN_ROLE, AtspiRole)

-- Bits of AtspiStateType.
local ACTIVE, CHECKED, COLLAPSED, EDITABLE, ENABLED, EXPANDABLE, EXPANDED = 1, 4, 5, 7, 8, 9, 10
local FOCUSABLE, FOCUSED, HORIZONTAL, MODAL, MULTI_LINE, MULTISELECTABLE, SELECTABLE, SELECTED = 11, 12, 14, 16, 17, 18, 22, 23
local SENSITIVE, SHOWING, SINGLE_LINE, VERTICAL, VISIBLE, MANAGES, INDETERMINATE = 24, 25, 26, 29, 30, 31, 32
local SELECTABLE_TEXT, CHECKABLE, HAS_POPUP, READ_ONLY = 38, 41, 42, 43
-- The states whose changes are sent as events.
local REPORTED_STATE_NAMES = { [CHECKED] = "checked", [ENABLED] = "enabled", [EXPANDED] = "expanded", [SELECTED] = "selected",
	[SENSITIVE] = "sensitive", [SHOWING] = "showing", [INDETERMINATE] = "indeterminate" }
--: is(REPORTED_STATE_NAMES, Map(Number, String))

--: StateSet = Map(Number, Boolean)
-- What was last reported about an object. child_ids: nil if they haven't been requested.
--: ReportedObject = { name = String, value = Optional(String), reported_states = StateSet, child_ids = Optional(List(String)), child_count = Number }
-- content: that of the focused field. The caret and the other end of the selection are counted in code points.
--: ReportedText = { id = String, content = piece_tree.PieceTree, caret_code_point = Number, anchor_code_point = Number }
-- The selection of the view with this id. It's cached because clients request the selected items one by one, and there can be 100,000.
-- was_change_reported: an event was sent for a change since then.
--: CachedSelection = { id = String, selected_keys = List(String), change_reader = change_tracking.ChangeReader, was_change_reported = Boolean }
--: ServedWindow = {
--:   number = Number, element_tree = element_trees.UI, title = String, accessibility_tree = accessibility_trees.AccessibilityTree, reported_objects = Map(String, ReportedObject), reported_focused_id = Optional(String),
--:   was_reported_active = Boolean, reported_text = Optional(ReportedText), cached_selection = Optional(CachedSelection), announcements_by_path = Map(String, String),
--: }
--: ServedObject = { window = ServedWindow, id = String, accessible_object = accessibility_trees.AccessibleObject }
--: Values = List(dbus_value.Value)
--: MethodReply = { String, Values }

local AtspiServer = {}
AtspiServer.__index = AtspiServer

-- Object paths -------------------------------------------------------------------------------

local function format_object_path(window, id)
	--: is(window, ServedWindow)
	--: is(id, String)
	--: returns(String)
	if id == "" then return ACCESSIBLE_PATH_PREFIX .. window.number end
	return ACCESSIBLE_PATH_PREFIX .. window.number .. "/" .. id:gsub("[^A-Za-z0-9]", function(character) return ("_%02x"):format(character:byte() or 0) end)
end

local function find_object(self, path)
	--: is(self, AtspiServer)
	--: is(path, String)
	--: returns(Optional(ServedObject))
	if path:sub(1, #ACCESSIBLE_PATH_PREFIX) ~= ACCESSIBLE_PATH_PREFIX then return nil end
	local window_number, escaped_id = path:sub(#ACCESSIBLE_PATH_PREFIX + 1):match("^(%d+)/?([A-Za-z0-9_]*)$")
	local window = window_number and self.windows_by_number[tonumber(window_number) or 0]
	if not window or not escaped_id then return nil end
	-- A client that has just selected something must see the result.
	window.element_tree:update()
	local id = escaped_id:gsub("_(%x%x)", function(code) return string.char(tonumber(code, 16) or 0) end)
	local about = window.accessibility_tree:describe_object(id)
	return about and { window = window, id = id, accessible_object = about }
end

local function create_object_reference(self, path)
	--: is(self, AtspiServer)
	--: is(path, Optional(String))
	--: returns(dbus_value.ItemsValue)
	return dbus_value.items({ dbus_value.text(path and self.connection.unique_dbus_connection_name or ""), dbus_value.text(path or NULL_PATH) })
end

local function get_atspi_role(control)
	--: is(control, controls.ControlProperties)
	--: returns(AtspiRole)
	if control.text_field and control.text_field.edited_text.password then return ATSPI_ROLES_BY_ARIA_ROLE.password or UNKNOWN_ROLE end
	return ATSPI_ROLES_BY_ARIA_ROLE[control.role] or UNKNOWN_ROLE
end

local function get_object_name(object)
	--: is(object, ServedObject)
	--: returns(String)
	if object.id == "" then return object.window.title end
	return object.accessible_object.control.name or ""
end

-- Returns whether it's an item of a list or table.
local function is_item_role(control)
	--: is(control, controls.ControlProperties)
	--: returns(Boolean)
	return control.role == "option" or control.role == "row"
end

local function is_table_role(control)
	--: is(control, controls.ControlProperties)
	--: returns(Boolean)
	return control.role == "grid" or control.role == "treegrid" or control.role == "table"
end

local function is_cell_role(control)
	--: is(control, controls.ControlProperties)
	--: returns(Boolean)
	return control.role == "gridcell" or control.role == "cell"
end

local function compute_states(object)
	--: is(object, ServedObject)
	--: returns(StateSet)
	local about, states = object.accessible_object, { [VISIBLE] = true }
	--: is(states, StateSet)
	local control = about.control
	if not control.is_disabled then states[ENABLED], states[SENSITIVE] = true, true end
	if about.box then states[SHOWING] = true end
	if control.is_focusable or is_item_role(control) then states[FOCUSABLE] = true end
	if about.is_focused then states[FOCUSED] = true end
	if is_item_role(control) then states[SELECTABLE] = true end
	if control.is_selected then states[SELECTED] = true end
	if control.checked_state then states[CHECKABLE] = true end
	if control.checked_state == "true" then states[CHECKED] = true elseif control.checked_state == "mixed" then states[INDETERMINATE] = true end
	if control.is_expanded ~= nil then states[EXPANDABLE], states[control.is_expanded and EXPANDED or COLLAPSED] = true, true end
	if control.popup_role then states[HAS_POPUP] = true end
	if control.is_modal then states[MODAL] = true end
	if control.text_field then
		states[control.text_field.edited_text.can_change and EDITABLE or READ_ONLY], states[SELECTABLE_TEXT], states[control.text_field.edited_text.multiline and MULTI_LINE or SINGLE_LINE] = true, true, true
	end
	if about.are_children_virtual then states[MANAGES] = true end
	if control.item_selection and control.item_selection.is_multiple then states[MULTISELECTABLE] = true end
	if control.role == "scrollbar" then states[control.is_horizontal and HORIZONTAL or VERTICAL] = true end
	if object.id == "" and object.window.element_tree.tree_state.is_window_active then states[ACTIVE] = true end
	return states
end

-- Text ----------------------------------------------------------------------------------------

-- The displayed text of a field. AT-SPI counts in code points.
--: FieldText = { edited_text = text_edit.Text, text_editor = editor.TextEditor, field = text_fields.Field, content = piece_tree.PieceTree, code_point_count = Number }

local function get_field_text(object)
	--: is(object, ServedObject)
	--: returns(Optional(FieldText))
	local field = object.accessible_object.control.text_field
	if not field then return nil end
	local text_editor = text_field_renderer.get_editor(field)
	local content = text_editor.edited_text.content
	return { edited_text = text_editor.edited_text, text_editor = text_editor, field = field, content = content, code_point_count = piece_tree.count_code_points_before(content, content.byte_count) }
end

local PASSWORD_CHARACTER = "•"

-- Returns the index from 0 of the code point at a byte offset.
local function code_point_from_byte(field_text, byte_offset)
	--: is(field_text, FieldText)
	--: is(byte_offset, Number)
	--: returns(Number)
	return piece_tree.count_code_points_before(field_text.content, byte_offset)
end

local function byte_from_code_point(field_text, code_point_index)
	--: is(field_text, FieldText); is(code_point_index, Number)
	--: returns(Number)
	return piece_tree.get_code_point_start(field_text.content, code_point_index)
end

local function get_text_between(field_text, start_index, end_index)
	--: is(field_text, FieldText)
	--: is(start_index, Number)
	--: is(end_index, Number)
	--: returns(String)
	local count = field_text.code_point_count
	if end_index < 0 then end_index = count end
	start_index, end_index = max(0, min(start_index, count)), max(0, min(end_index, count))
	if end_index <= start_index then return "" end
	if field_text.edited_text.password then return PASSWORD_CHARACTER:rep(end_index - start_index) end
	return piece_tree.get_text_range(field_text.content, byte_from_code_point(field_text, start_index), byte_from_code_point(field_text, end_index))
end

-- How many code points around a position are searched for word boundaries. A paragraph can be as long as the whole text.
local MAX_WORD_SEARCH_CODE_POINTS = 2000

-- Returns the range from the start of the word at a position to the start of the next word. Words are defined as in UAX #29.
local function find_word_range(field_text, code_point_index, min_index, max_index)
	--: is(field_text, FieldText)
	--: is(code_point_index, Number)
	--: is(min_index, Number)
	--: is(max_index, Number)
	--: returns(Number, Number)
	min_index, max_index = max(min_index, code_point_index - MAX_WORD_SEARCH_CODE_POINTS), min(max_index, code_point_index + MAX_WORD_SEARCH_CODE_POINTS)
	local points = utf8.decode_lossy(piece_tree.get_text_range(field_text.content, byte_from_code_point(field_text, min_index), byte_from_code_point(field_text, max_index)))
	local breaks = text_segmentation.find_word_boundaries(points)
	local word_start, next_word_start, is_at_word_break = min_index, max_index, true
	for i, point in ipairs(points) do
		if is_at_word_break and text_segmentation.is_letter_or_number(point) then
			if min_index + i - 1 > code_point_index then
				next_word_start = min_index + i - 1
				break
			end
			word_start = min_index + i - 1
		end
		is_at_word_break = breaks[i] == true
	end
	return word_start, next_word_start
end

-- How many bytes are searched at once for the start of a line.
local LINE_SEARCH_CHUNK_BYTES = 65536
-- Returns the byte range of the line at an offset, including its "\n".
local function find_paragraph_range(field_text, byte_offset)
	--: is(field_text, FieldText); is(byte_offset, Number)
	--: returns(Number, Number)
	local content, search_end = field_text.content, byte_offset
	local paragraph_start = 0
	while search_end > 0 do
		local start = max(0, search_end - LINE_SEARCH_CHUNK_BYTES)
		local line_break_end = piece_tree.get_text_range(content, start, search_end):match(".*()\n")
		if line_break_end then
			paragraph_start = start + line_break_end
			break
		end
		search_end = start
	end
	local line_break_offset = piece_tree.search(content, "\n", byte_offset)
	return paragraph_start, line_break_offset and line_break_offset + 1 or content.byte_count
end

-- unit: "char", "word", "line" or "paragraph". Returns a range of code points.
local function find_text_unit_range(field_text, code_point_index, unit)
	--: is(field_text, FieldText)
	--: is(code_point_index, Number)
	--: is(unit, String)
	--: returns(Number, Number)
	local count = field_text.code_point_count
	code_point_index = max(0, min(code_point_index, count))
	if unit == "char" then return code_point_index, min(count, code_point_index + 1) end
	if field_text.edited_text.password then return 0, count end
	if unit == "line" then
		local text_layout, byte_offset = field_text.text_editor.displayed_text, byte_from_code_point(field_text, code_point_index)
		local line, next_line = text_layout:get_line_at(byte_offset, "down"), text_layout:get_line_relative_to(byte_offset, "down", 1)
		return code_point_from_byte(field_text, line.start_byte), next_line and code_point_from_byte(field_text, next_line.start_byte) or count
	end
	local start_byte, end_byte = find_paragraph_range(field_text, byte_from_code_point(field_text, code_point_index))
	local start_index, end_index = code_point_from_byte(field_text, start_byte), code_point_from_byte(field_text, end_byte)
	if unit == "paragraph" then return start_index, end_index end
	return find_word_range(field_text, code_point_index, start_index, end_index)
end

local TEXT_UNITS_BY_GRANULARITY = { [0] = "char", [1] = "word", [2] = "paragraph", [3] = "line", [4] = "paragraph" }
--: is(TEXT_UNITS_BY_GRANULARITY, Map(Number, String))
-- By AtspiTextBoundaryType.
local TEXT_UNITS_BY_BOUNDARY_TYPE = { [0] = "char", [1] = "word", [2] = "word", [3] = "paragraph", [4] = "paragraph", [5] = "line", [6] = "line" }
--: is(TEXT_UNITS_BY_BOUNDARY_TYPE, Map(Number, String))

local function select_code_points(field_text, anchor, caret)
	--: is(field_text, FieldText)
	--: is(anchor, Number)
	--: is(caret, Number)
	--: returns(Boolean)
	field_text.edited_text:select(byte_from_code_point(field_text, anchor), byte_from_code_point(field_text, caret), nil)
	field_text.field:record_change()
	return true
end

-- Replies ---------------------------------------------------------------------------------------

local function get_number_argument(args, i)
	--: is(args, Values)
	--: is(i, Number)
	--: returns(Number)
	return dbus_value.as_number(args[i]) or 0
end

-- sig: the D-Bus signature of the values.
local function create_reply(sig, values)
	--: is(sig, String)
	--: is(values, Values)
	--: returns(MethodReply)
	return { sig, values }
end

local function create_string_reply(text)
	--: is(text, String)
	--: returns(MethodReply)
	return { "s", { dbus_value.text(text) } }
end
local function create_boolean_reply(value)
	--: is(value, Boolean)
	--: returns(MethodReply)
	return { "b", { dbus_value.flag(value) } }
end
local function create_number_reply(signature, numbers)
	--: is(signature, String)
	--: is(numbers, List(Number))
	--: returns(MethodReply)
	local values = {}
	--: is(values, Values)
	for i, number in ipairs(numbers) do values[i] = dbus_value.number(floor(number + 0.5)) end
	return { signature, values }
end
local function create_string_list_reply(strings)
	--: is(strings, List(String))
	--: returns(MethodReply)
	local values = {}
	--: is(values, Values)
	for i, text in ipairs(strings) do values[i] = dbus_value.text(text) end
	return { "as", { dbus_value.items(values) } }
end
local function create_string_map(map)
	--: is(map, Map(String, String))
	--: returns(dbus_value.ItemsValue)
	local values = {}
	--: is(values, Values)
	for key, value in pairs(map) do values[#values + 1] = dbus_value.items({ dbus_value.text(key), dbus_value.text(value) }) end
	return dbus_value.items(values)
end
local function create_text_range_reply(field_text, start_index, end_index)
	--: is(field_text, FieldText)
	--: is(start_index, Number)
	--: is(end_index, Number)
	--: returns(MethodReply)
	return { "sii", { dbus_value.text(get_text_between(field_text, start_index, end_index)), dbus_value.number(start_index), dbus_value.number(end_index) } }
end

local function list_interfaces(object)
	--: is(object, ServedObject)
	--: returns(List(String))
	local control, interface_names = object.accessible_object.control, { INTERFACE_PREFIX .. "Accessible", INTERFACE_PREFIX .. "Component" }
	if control.press then interface_names[#interface_names + 1] = INTERFACE_PREFIX .. "Action" end
	if control.text_field then
		interface_names[#interface_names + 1] = INTERFACE_PREFIX .. "Text"
		if control.text_field.edited_text.can_change then interface_names[#interface_names + 1] = INTERFACE_PREFIX .. "EditableText" end
	end
	if control.wheel_scroll_bar or ROLES_WITH_READ_ONLY_VALUE[control.role] then interface_names[#interface_names + 1] = INTERFACE_PREFIX .. "Value" end
	if control.item_selection then interface_names[#interface_names + 1] = INTERFACE_PREFIX .. "Selection" end
	if is_table_role(control) then interface_names[#interface_names + 1] = INTERFACE_PREFIX .. "Table" end
	if is_cell_role(control) then interface_names[#interface_names + 1] = INTERFACE_PREFIX .. "TableCell" end
	return interface_names
end

-- Records that an object was requested, so that report_changes() checks it. Returns nil for an item that has no element at the moment,
-- which isn't checked.
local function start_reporting_changes(object)
	--: is(object, ServedObject)
	--: returns(Optional(ReportedObject))
	local window, id = object.window, object.id
	local reported_object = window.reported_objects[id]
	if reported_object or id ~= "" and not window.element_tree.tree_state.nodes_by_path[id] then return reported_object end
	reported_object = { name = get_object_name(object), value = ROLES_WITH_READ_ONLY_VALUE[object.accessible_object.control.role] and object.accessible_object.control.value_text or nil, reported_states = compute_states(object), child_ids = nil, child_count = 0 }
	--: is(reported_object, ReportedObject)
	window.reported_objects[id] = reported_object
	return reported_object
end

local function list_child_ids(object)
	--: is(object, ServedObject)
	--: returns(List(String))
	local child_ids = {}
	--: is(child_ids, List(String))
	for i = 1, object.accessible_object.child_count do child_ids[#child_ids + 1] = object.window.accessibility_tree:get_child_id(object.id, i) end
	return child_ids
end

-- The maximum number of children per reply, because a list can have 100,000 items. The protocol allows applications to refuse such
-- requests.
local MAX_CHILDREN_PER_REPLY = 1000

local ACCESSIBLE_METHODS = {
	GetRole = function(_, served_object) return create_number_reply("u", { get_atspi_role(served_object.accessible_object.control).number }) end,
	GetRoleName = function(_, served_object) return create_string_reply(get_atspi_role(served_object.accessible_object.control).name) end,
	GetLocalizedRoleName = function(_, served_object) return create_string_reply(get_atspi_role(served_object.accessible_object.control).name) end,
	GetState = function(_, served_object)
		start_reporting_changes(served_object)
		local low_bits, high_bits = 0, 0
		for bit in pairs(compute_states(served_object)) do
			if bit < 32 then low_bits = low_bits + 2 ^ bit else high_bits = high_bits + 2 ^ (bit - 32) end
		end
		return create_reply("au", { dbus_value.items({ dbus_value.number(low_bits), dbus_value.number(high_bits) }) })
	end,
	GetAttributes = function(_, served_object)
		local attributes = { toolkit = "pdog" }
		--: is(attributes, Map(String, String))
		if served_object.accessible_object.control.role == "combobox" then
			attributes.valuetext = served_object.accessible_object.control.value_text or ""
		elseif is_item_role(served_object.accessible_object.control) then
			local parent_id, index = served_object.window.accessibility_tree:get_parent_id(served_object.id)
			local about = parent_id and served_object.window.accessibility_tree:describe_object(parent_id)
			attributes.posinset, attributes.setsize = tostring(index), tostring(about and about.child_count or 0)
			local level = served_object.accessible_object.control.tree_position
			if level then attributes.level, attributes.posinset, attributes.setsize = tostring(level.depth), tostring(level.sibling_index), tostring(level.sibling_count) end
		-- Without this attribute, Orca reads every item of a list to count them.
		elseif served_object.accessible_object.are_children_virtual then attributes.setsize = tostring(served_object.accessible_object.child_count) end
		return create_reply("a{ss}", { create_string_map(attributes) })
	end,
	GetApplication = function(self) return create_reply("(so)", { create_object_reference(self, ROOT_PATH) }) end,
	GetInterfaces = function(_, served_object) return create_string_list_reply(list_interfaces(served_object)) end,
	GetRelationSet = function() return create_reply("a(ua(so))", { dbus_value.items({}) }) end,
	GetIndexInParent = function(_, served_object)
		local _, index = served_object.window.accessibility_tree:get_parent_id(served_object.id)
		return create_number_reply("i", { served_object.id == "" and served_object.window.number - 1 or index - 1 })
	end,
	GetChildAtIndex = function(self, served_object, args)
		local id = served_object.window.accessibility_tree:get_child_id(served_object.id, get_number_argument(args, 1) + 1)
		return create_reply("(so)", { create_object_reference(self, id and format_object_path(served_object.window, id)) })
	end,
	GetChildren = function(self, served_object)
		if served_object.accessible_object.child_count > MAX_CHILDREN_PER_REPLY then return nil end
		local reported_object, child_ids, values = start_reporting_changes(served_object), list_child_ids(served_object), {}
		--: is(values, Values)
		if reported_object then reported_object.child_ids, reported_object.child_count = child_ids, served_object.accessible_object.child_count end
		for i, id in ipairs(child_ids) do values[i] = create_object_reference(self, format_object_path(served_object.window, id)) end
		return create_reply("a(so)", { dbus_value.items(values) })
	end,
}
--: is(ACCESSIBLE_METHODS, Map(String, Function({ AtspiServer, ServedObject, Values }, { Optional(MethodReply) })))

-- Wayland doesn't tell windows their position, so all coordinates are relative to the window, or to the parent for coordinate type 2.
local function get_coordinate_origin(served_object, coordinate_type)
	--: is(served_object, ServedObject)
	--: is(coordinate_type, Number)
	--: returns(Number, Number)
	local parent_id = coordinate_type == 2 and served_object.window.accessibility_tree:get_parent_id(served_object.id) or nil
	local about = parent_id and served_object.window.accessibility_tree:describe_object(parent_id)
	local box = about and about.box
	return box and box.x or 0, box and box.y or 0
end

local function compute_extents(served_object, coordinate_type)
	--: is(served_object, ServedObject)
	--: is(coordinate_type, Number)
	--: returns(List(Number))
	local box, x, y = served_object.accessible_object.box, get_coordinate_origin(served_object, coordinate_type)
	if not box then return { 0, 0, 0, 0 } end
	return { box.x - x, box.y - y, box.width, box.height }
end

local COMPONENT_METHODS = {
	GetExtents = function(_, served_object, args) return create_reply("(iiii)", { dbus_value.items(create_number_reply("", compute_extents(served_object, get_number_argument(args, 1)))[2]) }) end,
	GetPosition = function(_, served_object, args)
		local extents = compute_extents(served_object, get_number_argument(args, 1))
		return create_number_reply("ii", { extents[1] or 0, extents[2] or 0 })
	end,
	GetSize = function(_, served_object)
		local extents = compute_extents(served_object, 0)
		return create_number_reply("ii", { extents[3] or 0, extents[4] or 0 })
	end,
	Contains = function(_, served_object, args)
		local extents, x, y = compute_extents(served_object, get_number_argument(args, 3)), get_number_argument(args, 1), get_number_argument(args, 2)
		local left, top = extents[1] or 0, extents[2] or 0
		return create_boolean_reply(x >= left and y >= top and x < left + (extents[3] or 0) and y < top + (extents[4] or 0))
	end,
	GetAccessibleAtPoint = function(self, served_object, args)
		local x, y = get_coordinate_origin(served_object, get_number_argument(args, 3))
		return create_reply("(so)", { create_object_reference(self, format_object_path(served_object.window, served_object.window.accessibility_tree:find_id_at(get_number_argument(args, 1) + x, get_number_argument(args, 2) + y))) })
	end,
	-- AtspiComponentLayer: 7 for a window, 3 for the elements inside.
	GetLayer = function(_, served_object) return create_number_reply("u", { served_object.id == "" and 7 or 3 }) end,
	GetMDIZOrder = function() return create_number_reply("n", { 0 }) end,
	GetAlpha = function() return create_reply("d", { dbus_value.number(1) }) end,
	GrabFocus = function(_, served_object) return create_boolean_reply(served_object.window.accessibility_tree:set_focus(served_object.id)) end,
	ScrollTo = function(_, served_object) return create_boolean_reply(served_object.window.accessibility_tree:scroll_into_view(served_object.id)) end,
}
--: is(COMPONENT_METHODS, Map(String, Function({ AtspiServer, ServedObject, Values }, { Optional(MethodReply) })))

local ACTION_METHODS = {
	GetName = function() return create_string_reply("click") end,
	GetLocalizedName = function() return create_string_reply("click") end,
	GetDescription = function() return create_string_reply("") end,
	GetKeyBinding = function() return create_string_reply("") end,
	GetActions = function() return create_reply("a(sss)", { dbus_value.items({ dbus_value.items({ dbus_value.text("click"), dbus_value.text(""), dbus_value.text("") }) }) }) end,
	DoAction = function(_, served_object, args) return create_boolean_reply(get_number_argument(args, 1) == 0 and served_object.window.accessibility_tree:press_object(served_object.id)) end,
}
--: is(ACTION_METHODS, Map(String, Function({ AtspiServer, ServedObject, Values }, { Optional(MethodReply) })))

local function get_selected_range(field_text)
	--: is(field_text, FieldText)
	--: returns(Number, Number)
	local anchor, caret = code_point_from_byte(field_text, field_text.edited_text.anchor), code_point_from_byte(field_text, field_text.edited_text.caret)
	return min(anchor, caret), max(anchor, caret)
end

-- Returns the bounding box in the window of the code points from start_index up to but not including end_index. All values are 0 if the
-- field isn't visible.
local function compute_text_range_box(served_object, field_text, start_index, end_index)
	--: is(served_object, ServedObject)
	--: is(field_text, FieldText)
	--: is(start_index, Number)
	--: is(end_index, Number)
	--: returns(List(Number))
	local node = served_object.window.element_tree.tree_state.nodes_by_path[served_object.id]
	if not node or not served_object.accessible_object.box then return { 0, 0, 0, 0 } end
	local x0, y0, _, h0 = field_text.text_editor.displayed_text:get_caret_rectangle(byte_from_code_point(field_text, start_index), "down")
	local x1, y1, _, h1 = field_text.text_editor.displayed_text:get_caret_rectangle(byte_from_code_point(field_text, end_index), "up")
	if y1 ~= y0 then x0, x1 = 0, node.width end
	return { node.drawn_x - element_trees.get_hidden_start_width(node) + min(x0, x1), node.drawn_y + y0, math.abs(x1 - x0), y1 + h1 - y0 }
end

local TEXT_METHODS = {
	GetText = function(_, field_text, args) return create_string_reply(get_text_between(field_text, get_number_argument(args, 1), get_number_argument(args, 2))) end,
	GetStringAtOffset = function(_, field_text, args)
		return create_text_range_reply(field_text, find_text_unit_range(field_text, get_number_argument(args, 1), TEXT_UNITS_BY_GRANULARITY[get_number_argument(args, 2)] or "char"))
	end,
	GetTextAtOffset = function(_, field_text, args)
		return create_text_range_reply(field_text, find_text_unit_range(field_text, get_number_argument(args, 1), TEXT_UNITS_BY_BOUNDARY_TYPE[get_number_argument(args, 2)] or "char"))
	end,
	GetTextBeforeOffset = function(_, field_text, args)
		local unit = TEXT_UNITS_BY_BOUNDARY_TYPE[get_number_argument(args, 2)] or "char"
		local unit_start = find_text_unit_range(field_text, get_number_argument(args, 1), unit)
		if unit_start <= 0 then return create_text_range_reply(field_text, 0, 0) end
		return create_text_range_reply(field_text, find_text_unit_range(field_text, unit_start - 1, unit))
	end,
	GetTextAfterOffset = function(_, field_text, args)
		local unit = TEXT_UNITS_BY_BOUNDARY_TYPE[get_number_argument(args, 2)] or "char"
		local _, unit_end = find_text_unit_range(field_text, get_number_argument(args, 1), unit)
		if unit_end >= field_text.code_point_count then return create_text_range_reply(field_text, unit_end, unit_end) end
		return create_text_range_reply(field_text, find_text_unit_range(field_text, unit_end, unit))
	end,
	GetCharacterAtOffset = function(_, field_text, args)
		local code_point_index = get_number_argument(args, 1)
		return create_number_reply("i", { field_text.edited_text.password and 0x2022 or code_point_index >= 0 and utf8.decode_lossy(get_text_between(field_text, code_point_index, code_point_index + 1))[1] or 0 })
	end,
	SetCaretOffset = function(_, field_text, args) return create_boolean_reply(select_code_points(field_text, get_number_argument(args, 1), get_number_argument(args, 1))) end,
	GetNSelections = function(_, field_text) return create_number_reply("i", { field_text.edited_text.anchor ~= field_text.edited_text.caret and 1 or 0 }) end,
	GetSelection = function(_, field_text) return create_number_reply("ii", { get_selected_range(field_text) }) end,
	AddSelection = function(_, field_text, args) return create_boolean_reply(select_code_points(field_text, get_number_argument(args, 1), get_number_argument(args, 2))) end,
	SetSelection = function(_, field_text, args) return create_boolean_reply(select_code_points(field_text, get_number_argument(args, 2), get_number_argument(args, 3))) end,
	RemoveSelection = function(_, field_text)
		local caret = code_point_from_byte(field_text, field_text.edited_text.caret)
		return create_boolean_reply(select_code_points(field_text, caret, caret))
	end,
	GetAttributes = function(_, field_text) return create_reply("a{ss}ii", { create_string_map({}), dbus_value.number(0), dbus_value.number(field_text.code_point_count) }) end,
	GetAttributeRun = function(_, field_text) return create_reply("a{ss}ii", { create_string_map({}), dbus_value.number(0), dbus_value.number(field_text.code_point_count) }) end,
	GetAttributeValue = function() return create_string_reply("") end,
	GetDefaultAttributes = function() return create_reply("a{ss}", { create_string_map({}) }) end,
	GetDefaultAttributeSet = function() return create_reply("a{ss}", { create_string_map({}) }) end,
	GetCharacterExtents = function(served_object, field_text, args)
		return create_number_reply("iiii", compute_text_range_box(served_object, field_text, get_number_argument(args, 1), get_number_argument(args, 1) + 1))
	end,
	GetRangeExtents = function(served_object, field_text, args) return create_number_reply("iiii", compute_text_range_box(served_object, field_text, get_number_argument(args, 1), get_number_argument(args, 2))) end,
	GetOffsetAtPoint = function(served_object, field_text, args)
		local node = served_object.window.element_tree.tree_state.nodes_by_path[served_object.id]
		if not node then return create_number_reply("i", { -1 }) end
		return create_number_reply("i", { code_point_from_byte(field_text, (field_text.text_editor:get_position_at(get_number_argument(args, 1) - node.drawn_x + element_trees.get_hidden_start_width(node), get_number_argument(args, 2) - node.drawn_y))) })
	end,
	ScrollSubstringTo = function(served_object) return create_boolean_reply(served_object.window.accessibility_tree:scroll_into_view(served_object.id)) end,
}
--: is(TEXT_METHODS, Map(String, Function({ ServedObject, FieldText, Values }, { Optional(MethodReply) })))

local function finish_edit(field_text)
	--: is(field_text, FieldText)
	--: returns(MethodReply)
	field_text.field:record_change()
	return create_boolean_reply(true)
end

local EDITABLE_TEXT_METHODS = {
	SetTextContents = function(_, field_text, args)
		if not field_text.edited_text.can_change then return create_boolean_reply(false) end
		field_text.edited_text:set_text(dbus_value.as_text(args[1]) or "")
		return finish_edit(field_text)
	end,
	InsertText = function(_, field_text, args)
		if not field_text.edited_text.can_change then return create_boolean_reply(false) end
		select_code_points(field_text, get_number_argument(args, 1), get_number_argument(args, 1))
		field_text.edited_text:paste(dbus_value.as_text(args[2]) or "")
		return finish_edit(field_text)
	end,
	DeleteText = function(_, field_text, args)
		if not field_text.edited_text.can_change then return create_boolean_reply(false) end
		select_code_points(field_text, get_number_argument(args, 1), get_number_argument(args, 2))
		if field_text.edited_text.anchor ~= field_text.edited_text.caret then field_text.text_editor:delete_text(-1, "char") end
		return finish_edit(field_text)
	end,
}
--: is(EDITABLE_TEXT_METHODS, Map(String, Function({ ServedObject, FieldText, Values }, { Optional(MethodReply) })))

local function get_selected_keys(served_object)
	--: is(served_object, ServedObject)
	--: returns(List(String))
	local window, choice = served_object.window, served_object.accessible_object.control.item_selection
	if not choice then return {} end
	local cached_selection = window.cached_selection
	if cached_selection and cached_selection.id == served_object.id and not cached_selection.change_reader.is_invalidated then return cached_selection.selected_keys end
	if cached_selection then change_tracking.stop_tracking_reads(cached_selection.change_reader) end
	local reader = change_tracking.create_change_reader(function() end)
	local keys = change_tracking.track_reads(reader, function() return choice.list_selected_keys() end) or {}
	window.cached_selection = { id = served_object.id, selected_keys = keys, change_reader = reader, was_change_reported = false }
	return keys
end

-- Selects or deselects the child at an index from 0.
local function set_child_selected(served_object, child_index, should_select)
	--: is(served_object, ServedObject)
	--: is(child_index, Number)
	--: is(should_select, Boolean)
	--: returns(MethodReply)
	local choice, id = served_object.accessible_object.control.item_selection, served_object.window.accessibility_tree:get_child_id(served_object.id, child_index + 1)
	if not choice or not id then return create_boolean_reply(false) end
	local key, keys = element_trees.key_from_path_component(id:match("[^/]*$") or ""), {}
	--: is(keys, List(String))
	for _, selected_key in ipairs((choice.is_multiple or not should_select) and choice.list_selected_keys() or {}) do
		if selected_key ~= key then keys[#keys + 1] = selected_key end
	end
	if should_select then keys[#keys + 1] = key end
	choice.set_selected_keys(keys)
	return create_boolean_reply(true)
end

local function find_item_id(served_object, key)
	--: is(served_object, ServedObject)
	--: is(key, Optional(String))
	--: returns(Optional(String))
	return key and served_object.id .. "/" .. element_trees.path_component_from_key(key) or nil
end

local SELECTION_METHODS = {
	GetSelectedChild = function(self, served_object, args)
		local id = find_item_id(served_object, get_selected_keys(served_object)[get_number_argument(args, 1) + 1])
		return create_reply("(so)", { create_object_reference(self, id and format_object_path(served_object.window, id)) })
	end,
	SelectChild = function(_, served_object, args) return set_child_selected(served_object, get_number_argument(args, 1), true) end,
	DeselectChild = function(_, served_object, args) return set_child_selected(served_object, get_number_argument(args, 1), false) end,
	DeselectSelectedChild = function(_, served_object, args)
		local id = find_item_id(served_object, get_selected_keys(served_object)[get_number_argument(args, 1) + 1])
		local _, index = served_object.window.accessibility_tree:get_parent_id(id or "")
		return set_child_selected(served_object, index - 1, false)
	end,
	IsChildSelected = function(_, served_object, args)
		local id = served_object.window.accessibility_tree:get_child_id(served_object.id, get_number_argument(args, 1) + 1)
		local about = id and served_object.window.accessibility_tree:describe_object(id)
		return create_boolean_reply(about ~= nil and about.control.is_selected == true)
	end,
	SelectAll = function(_, served_object)
		local choice, keys = served_object.accessible_object.control.item_selection, {}
		--: is(keys, List(String))
		if not choice or not choice.is_multiple then return create_boolean_reply(false) end
		for i = 1, served_object.accessible_object.child_count do
			local id = served_object.window.accessibility_tree:get_child_id(served_object.id, i)
			if id then keys[#keys + 1] = element_trees.key_from_path_component(id:match("[^/]*$") or "") end
		end
		choice.set_selected_keys(keys)
		return create_boolean_reply(true)
	end,
	ClearSelection = function(_, served_object)
		local choice = served_object.accessible_object.control.item_selection
		if choice then choice.set_selected_keys({}) end
		return create_boolean_reply(choice ~= nil)
	end,
}
--: is(SELECTION_METHODS, Map(String, Function({ AtspiServer, ServedObject, Values }, { Optional(MethodReply) })))

-- Tables. Orca treats tables without this interface as layout, and doesn't announce them. Each row is a child of the table and contains its
-- cells, but this interface numbers the cells as if they were children of the table. Only rows that have elements at the moment have cells.
local function list_row_cell_ids(served_object, row)
	--: is(served_object, ServedObject)
	--: is(row, String)
	--: returns(List(String))
	local meaning, cell_ids = served_object.window.accessibility_tree, {}
	--: is(cell_ids, List(String))
	local about = meaning:describe_object(row)
	for i = 1, about and about.child_count or 0 do
		local id = meaning:get_child_id(row, i)
		local cell = id and meaning:describe_object(id)
		-- A row can also contain a menu.
		if id and cell and is_cell_role(cell.control) then cell_ids[#cell_ids + 1] = id end
	end
	return cell_ids
end

local function count_columns(served_object)
	--: is(served_object, ServedObject)
	--: returns(Number)
	local columns = served_object.accessible_object.control.column_names
	if columns and #columns > 0 then return #columns end
	local node = served_object.window.element_tree.tree_state.nodes_by_path[served_object.id]
	local row = node and node.children[1]
	return row and #list_row_cell_ids(served_object, row.path) or 0
end

-- row, column: indices from 0.
local function find_cell_id(served_object, row, column)
	--: is(served_object, ServedObject)
	--: is(row, Number)
	--: is(column, Number)
	--: returns(Optional(String))
	-- The cells of a table that draws them itself are its direct children.
	if served_object.accessible_object.control.table_cells then
		local count = count_columns(served_object)
		if row < 0 or column < 0 or column >= count then return nil end
		return (served_object.window.accessibility_tree:get_child_id(served_object.id, row * count + column + 1))
	end
	local id = served_object.window.accessibility_tree:get_child_id(served_object.id, row + 1)
	return id and list_row_cell_ids(served_object, id)[column + 1]
end

-- Returns the table of a cell, and the indices of its row and column from 0.
local function find_cell_position(served_object)
	--: is(served_object, ServedObject)
	--: returns(Optional(String), Number, Number)
	local meaning = served_object.window.accessibility_tree
	local row = meaning:get_parent_id(served_object.id)
	if not row then return nil, -1, -1 end
	local accessible_object, row_index = served_object.window.accessibility_tree:describe_object(row)
	if accessible_object and accessible_object.control.table_cells then
		local count = #(accessible_object.control.column_names or {})
		local _, cell_index = meaning:get_parent_id(served_object.id)
		return row, floor((cell_index - 1) / max(1, count)), (cell_index - 1) % max(1, count)
	end
	local parent_id, index = meaning:get_parent_id(row)
	for i, id in ipairs(list_row_cell_ids(served_object, row)) do
		if id == served_object.id then return parent_id, index - 1, i - 1 end
	end
	return parent_id, index - 1, -1
end

local function list_selected_row_indices(served_object)
	--: is(served_object, ServedObject)
	--: returns(List(Number))
	local rows = {}
	--: is(rows, List(Number))
	for _, key in ipairs(get_selected_keys(served_object)) do
		local _, index = served_object.window.accessibility_tree:get_parent_id(find_item_id(served_object, key) or "")
		rows[#rows + 1] = index - 1
	end
	return rows
end

-- Returns the object path of the header of a column. id: that of the table. column: an index from 0.
local function find_column_header_path(served_object, id, column)
	--: is(served_object, ServedObject)
	--: is(id, Optional(String))
	--: is(column, Number)
	--: returns(Optional(String))
	local about = id and served_object.window.accessibility_tree:describe_object(id)
	local columns = about and about.control.column_names
	return id and columns and columns[column + 1] and format_object_path(served_object.window, id .. "#" .. ("%d"):format(column + 1)) or nil
end

local function reply_with_empty_string()
	--: returns(Optional(MethodReply))
	return create_string_reply("")
end
local function reply_with_one()
	--: returns(Optional(MethodReply))
	return create_number_reply("i", { 1 })
end
local function reply_with_false()
	--: returns(Optional(MethodReply))
	return create_boolean_reply(false)
end

local TABLE_METHODS = {
	GetAccessibleAt = function(self, served_object, args)
		local id = find_cell_id(served_object, get_number_argument(args, 1), get_number_argument(args, 2))
		return create_reply("(so)", { create_object_reference(self, id and format_object_path(served_object.window, id)) })
	end,
	GetIndexAt = function(_, served_object, args) return create_number_reply("i", { get_number_argument(args, 1) * count_columns(served_object) + get_number_argument(args, 2) }) end,
	GetRowAtIndex = function(_, served_object, args)
		local column_count = count_columns(served_object)
		return create_number_reply("i", { column_count > 0 and math.floor(get_number_argument(args, 1) / column_count) or -1 })
	end,
	GetColumnAtIndex = function(_, served_object, args)
		local column_count = count_columns(served_object)
		return create_number_reply("i", { column_count > 0 and get_number_argument(args, 1) % column_count or -1 })
	end,
	GetColumnDescription = function(_, served_object, args)
		local columns = served_object.accessible_object.control.column_names
		return create_string_reply(columns and columns[get_number_argument(args, 1) + 1] or "")
	end,
	GetRowDescription = reply_with_empty_string, GetRowExtentAt = reply_with_one, GetColumnExtentAt = reply_with_one,
	GetRowHeader = function(self) return create_reply("(so)", { create_object_reference(self, nil) }) end,
	GetColumnHeader = function(self, served_object, args) return create_reply("(so)", { create_object_reference(self, find_column_header_path(served_object, served_object.id, get_number_argument(args, 1))) }) end,
	GetSelectedRows = function(_, served_object)
		local values = {}
		--: is(values, Values)
		for i, row in ipairs(list_selected_row_indices(served_object)) do values[i] = dbus_value.number(row) end
		return create_reply("ai", { dbus_value.items(values) })
	end,
	GetSelectedColumns = function() return create_reply("ai", { dbus_value.items({}) }) end,
	IsRowSelected = SELECTION_METHODS.IsChildSelected, IsColumnSelected = reply_with_false, IsSelected = SELECTION_METHODS.IsChildSelected,
	AddRowSelection = SELECTION_METHODS.SelectChild, RemoveRowSelection = SELECTION_METHODS.DeselectChild, AddColumnSelection = reply_with_false, RemoveColumnSelection = reply_with_false,
}
--: is(TABLE_METHODS, Map(String, Function({ AtspiServer, ServedObject, Values }, { Optional(MethodReply) })))

local TABLE_CELL_METHODS = {
	GetRowColumnSpan = function(_, served_object)
		local _, row, column = find_cell_position(served_object)
		return create_reply("biiii", { dbus_value.flag(row >= 0), dbus_value.number(row), dbus_value.number(column), dbus_value.number(1), dbus_value.number(1) })
	end,
	GetRowHeaderCells = function() return create_reply("a(so)", { dbus_value.items({}) }) end,
	GetColumnHeaderCells = function(self, served_object)
		local cell_position, _, column = find_cell_position(served_object)
		local header = find_column_header_path(served_object, cell_position, column)
		local cells = { header and create_object_reference(self, header) or nil }
		--: is(cells, Values)
		return create_reply("a(so)", { dbus_value.items(cells) })
	end,
}
--: is(TABLE_CELL_METHODS, Map(String, Function({ AtspiServer, ServedObject, Values }, { Optional(MethodReply) })))

-- Returns the value of a scroll bar, progress bar or meter.
local function compute_accessible_value(control)
	--: is(control, controls.ControlProperties)
	--: returns(Number)
	local bar = control.wheel_scroll_bar
	if not bar then return tonumber(control.value_text or "") or 0 end
	local free = 1 - (bar.visible_end - bar.visible_start)
	return free > 0 and bar.visible_start / free or 0
end

-- The type and value of a D-Bus property.
--: Property = { String, dbus_value.Value }
local function find_property(self, served_object, interface, name)
	--: is(self, AtspiServer)
	--: is(served_object, ServedObject)
	--: is(interface, String)
	--: is(name, String)
	--: returns(Optional(Property))
	local control, field_text = served_object.accessible_object.control, get_field_text(served_object)
	if interface == "Accessible" then
		if name == "Name" then
			start_reporting_changes(served_object)
			return { "s", dbus_value.text(get_object_name(served_object)) }
		elseif name == "ChildCount" then
			local reported_object = start_reporting_changes(served_object)
			if reported_object and not reported_object.child_ids then
				reported_object.child_count = served_object.accessible_object.child_count
				if reported_object.child_count <= MAX_CHILDREN_PER_REPLY then reported_object.child_ids = list_child_ids(served_object) end
			end
			return { "i", dbus_value.number(served_object.accessible_object.child_count) }
		elseif name == "Parent" then
			local parent_id = served_object.window.accessibility_tree:get_parent_id(served_object.id)
			return { "(so)", create_object_reference(self, parent_id and format_object_path(served_object.window, parent_id) or ROOT_PATH) }
		elseif name == "AccessibleId" then return { "s", dbus_value.text(served_object.id) }
		elseif name == "Description" or name == "Locale" or name == "HelpText" then return { "s", dbus_value.text("") } end
	elseif interface == "Text" and field_text then
		if name == "CharacterCount" then return { "i", dbus_value.number(field_text.code_point_count) }
		elseif name == "CaretOffset" then return { "i", dbus_value.number(code_point_from_byte(field_text, field_text.edited_text.caret)) } end
	elseif interface == "Action" and name == "NActions" then
		return { "i", dbus_value.number(control.press and 1 or 0) }
	elseif interface == "Selection" and control.item_selection then
		if name == "NSelectedChildren" then return { "i", dbus_value.number(#get_selected_keys(served_object)) } end
	elseif interface == "Table" and is_table_role(control) then
		if name == "NRows" then
			local cells = control.table_cells
			return { "i", dbus_value.number(cells and (cells.count_rows() or -1) or served_object.accessible_object.child_count) }
		elseif name == "NColumns" then return { "i", dbus_value.number(count_columns(served_object)) }
		elseif name == "NSelectedRows" then return { "i", dbus_value.number(control.item_selection and #get_selected_keys(served_object) or 0) }
		elseif name == "NSelectedColumns" then return { "i", dbus_value.number(0) }
		elseif name == "Caption" or name == "Summary" then return { "(so)", create_object_reference(self, nil) } end
	elseif interface == "TableCell" and is_cell_role(control) then
		local cell_position, row, column = find_cell_position(served_object)
		if name == "Position" then return { "(ii)", dbus_value.items({ dbus_value.number(row), dbus_value.number(column) }) }
		elseif name == "RowSpan" or name == "ColumnSpan" then return { "i", dbus_value.number(1) }
		elseif name == "Table" then return { "(so)", create_object_reference(self, cell_position and format_object_path(served_object.window, cell_position)) } end
	elseif interface == "Value" and (control.wheel_scroll_bar or ROLES_WITH_READ_ONLY_VALUE[control.role]) then
		if name == "MinimumValue" or name == "MinimumIncrement" then return { "d", dbus_value.number(0) }
		elseif name == "MaximumValue" then return { "d", dbus_value.number(1) }
		elseif name == "CurrentValue" then return { "d", dbus_value.number(compute_accessible_value(control)) }
		elseif name == "Text" then return { "s", dbus_value.text("") } end
	end
	if name == "version" then return { "u", dbus_value.number(1) } end
	return nil
end

local PROPERTY_NAMES_BY_INTERFACE = { Accessible = { "Name", "Description", "Parent", "ChildCount", "Locale", "AccessibleId", "HelpText" },
	Text = { "CharacterCount", "CaretOffset" }, Action = { "NActions" }, Selection = { "NSelectedChildren" },
	Table = { "NRows", "NColumns", "NSelectedRows", "NSelectedColumns", "Caption", "Summary" },
	TableCell = { "Position", "RowSpan", "ColumnSpan", "Table" },
	Value = { "MinimumValue", "MaximumValue", "MinimumIncrement", "CurrentValue", "Text" } }
--: is(PROPERTY_NAMES_BY_INTERFACE, Map(String, List(String)))

local function create_property_map_reply(names, find_property_by_name)
	--: is(names, List(String))
	--: is(find_property_by_name, Function({ String }, { Optional(Property) }))
	--: returns(MethodReply)
	local values = {}
	--: is(values, Values)
	for _, name in ipairs(names) do
		local property = find_property_by_name(name)
		if property then values[#values + 1] = dbus_value.items({ dbus_value.text(name), dbus_value.variant(property[1], property[2]) }) end
	end
	return create_reply("a{sv}", { dbus_value.items(values) })
end

-- Returns a property of the root object, which stands for the program and has its windows as children.
local function find_root_property(self, interface, name)
	--: is(self, AtspiServer)
	--: is(interface, String)
	--: is(name, String)
	--: returns(Optional(Property))
	if interface == "Application" then
		if name == "ToolkitName" then return { "s", dbus_value.text("pdog") }
		elseif name == "Version" or name == "ToolkitVersion" then return { "s", dbus_value.text("1") }
		elseif name == "AtspiVersion" then return { "s", dbus_value.text("2.1") }
		elseif name == "InterfaceVersion" then return { "u", dbus_value.number(1) }
		elseif name == "Id" then return { "i", dbus_value.number(self.application_id) } end
	elseif name == "Name" then return { "s", dbus_value.text(self.name) }
	elseif name == "ChildCount" then return { "i", dbus_value.number(#self.windows) }
	elseif name == "Parent" then return { "(so)", self.desktop_reference or create_object_reference(self, nil) }
	elseif name == "Description" or name == "Locale" or name == "AccessibleId" or name == "HelpText" then
		return { "s", dbus_value.text("") }
	end
	if name == "version" then return { "u", dbus_value.number(1) } end
	return nil
end

local function call_root_method(self, member, args)
	--: is(self, AtspiServer)
	--: is(member, String)
	--: is(args, Values)
	--: returns(Optional(MethodReply))
	local children = {}
	--: is(children, Values)
	for i, window in ipairs(self.windows) do children[i] = create_object_reference(self, format_object_path(window, "")) end
	if member == "GetRole" then return create_number_reply("u", { 75 })
	elseif member == "GetRoleName" or member == "GetLocalizedRoleName" then return create_string_reply("application")
	elseif member == "GetChildren" then return create_reply("a(so)", { dbus_value.items(children) })
	elseif member == "GetChildAtIndex" then return create_reply("(so)", { children[get_number_argument(args, 1) + 1] or create_object_reference(self, nil) })
	elseif member == "GetIndexInParent" then return create_number_reply("i", { -1 })
	elseif member == "GetState" then return create_reply("au", { dbus_value.items({ dbus_value.number(0), dbus_value.number(0) }) })
	elseif member == "GetAttributes" then return create_reply("a{ss}", { create_string_map({ toolkit = "pdog" }) })
	elseif member == "GetApplication" then return create_reply("(so)", { create_object_reference(self, ROOT_PATH) })
	elseif member == "GetInterfaces" then return create_string_list_reply({ INTERFACE_PREFIX .. "Accessible", INTERFACE_PREFIX .. "Application" })
	elseif member == "GetRelationSet" then return create_reply("a(ua(so))", { dbus_value.items({}) })
	elseif member == "GetLocale" then return create_string_reply("") end
	return nil
end

local function create_error_reply(name, error_message)
	--: is(name, String)
	--: is(error_message, String)
	--: returns(dbus.OutgoingReply)
	return { signature = "s", body = { dbus_value.text(error_message) }, error_name = "org.freedesktop.DBus.Error." .. name }
end

local function call_method(self, served_object, interface, member, args)
	--: is(self, AtspiServer)
	--: is(served_object, ServedObject)
	--: is(interface, String)
	--: is(member, String)
	--: is(args, Values)
	--: returns(Optional(MethodReply))
	local plain = interface == "Accessible" and ACCESSIBLE_METHODS[member] or interface == "Component" and COMPONENT_METHODS[member]
		or interface == "Action" and served_object.accessible_object.control.press and ACTION_METHODS[member]
		or interface == "Selection" and served_object.accessible_object.control.item_selection and SELECTION_METHODS[member]
		or interface == "Table" and is_table_role(served_object.accessible_object.control) and TABLE_METHODS[member]
		or interface == "TableCell" and is_cell_role(served_object.accessible_object.control) and TABLE_CELL_METHODS[member] or nil
	if plain then return plain(self, served_object, args) end
	local field_text = get_field_text(served_object)
	local on_text = interface == "Text" and TEXT_METHODS[member] or interface == "EditableText" and EDITABLE_TEXT_METHODS[member] or nil
	if field_text and on_text then return on_text(served_object, field_text, args) end
	return nil
end

local function handle_call(self, call)
	--: is(self, AtspiServer)
	--: is(call, dbus.IncomingCall)
	--: returns(dbus.OutgoingReply)
	local path, member, args = call.object_path, call.method_name, call.arguments
	local interface_name = call.interface_name or ""
	if member == "Introspect" then return { signature = "s", body = { dbus_value.text("<node/>") } } end
	if path == CACHE_PATH and member == "GetItems" then
		-- An empty cache. Clients then request objects when they need them, because there can be any number.
		return { signature = "a((so)(so)(so)iiassusau)", body = { dbus_value.items({}) } }
	end
	local served_object, is_root = nil, path == ROOT_PATH
	--: is(served_object, Optional(ServedObject))
	if not is_root then
		served_object = find_object(self, path)
		if not served_object then return create_error_reply("UnknownObject", "there is nothing at " .. path) end
	end
	local function find_requested_property(interface, name)
		--: is(interface, String)
		--: is(name, String)
		--: returns(Optional(Property))
		interface = interface:gsub("^org%.a11y%.atspi%.", "")
		if served_object then return find_property(self, served_object, interface, name) end
		return find_root_property(self, interface, name)
	end
	local answered = nil
	--: is(answered, Optional(MethodReply))
	if interface_name == PROPERTIES_INTERFACE then
		local interface, name = dbus_value.as_text(args[1]) or "", dbus_value.as_text(args[2]) or ""
		if member == "Get" then
			local property = find_requested_property(interface, name)
			answered = property and { "v", { dbus_value.variant(property[1], property[2]) } }
		elseif member == "GetAll" then
			answered = create_property_map_reply(PROPERTY_NAMES_BY_INTERFACE[interface:gsub("^org%.a11y%.atspi%.", "")] or {}, function(property_name) return find_requested_property(interface, property_name) end)
		elseif member == "Set" then
			local value = dbus_value.as_number(dbus_value.as_variant_value(args[3]))
			local bar = served_object and served_object.accessible_object.control.wheel_scroll_bar
			if is_root and name == "Id" and value then
				self.application_id = value
				answered = { "", {} }
			elseif bar and name == "CurrentValue" and value then
				bar:scroll_to_fraction(value * (1 - (bar.visible_end - bar.visible_start)))
				answered = { "", {} }
			end
		end
	elseif served_object then
		answered = call_method(self, served_object, interface_name:gsub("^org%.a11y%.atspi%.", ""), member, args)
	else
		answered = call_root_method(self, member, args)
	end
	if not answered then return create_error_reply("UnknownMethod", interface_name .. "." .. member .. " isn't there") end
	return { signature = answered[1], body = answered[2] }
end

-- Events --------------------------------------------------------------------------------------

local function send_event(self, window, id, class, member, detail, detail1, detail2, value)
	--: is(self, AtspiServer)
	--: is(window, ServedWindow)
	--: is(id, String)
	--: is(class, String)
	--: is(member, String)
	--: is(detail, String)
	--: is(detail1, Number)
	--: is(detail2, Number)
	--: is(value, Optional(dbus_value.Variant))
	--: returns()
	self.connection:emit_signal(format_object_path(window, id), INTERFACE_PREFIX .. "Event." .. class, member, "siiva{sv}", { dbus_value.text(detail), dbus_value.number(detail1), dbus_value.number(detail2),
		value or dbus_value.variant("s", dbus_value.text("")), dbus_value.items({}) })
end

local function send_object_event(self, window, id, member, detail, detail1, value)
	--: is(self, AtspiServer)
	--: is(window, ServedWindow)
	--: is(id, String)
	--: is(member, String)
	--: is(detail, String)
	--: is(detail1, Number)
	--: is(value, Optional(dbus_value.Variant))
	--: returns()
	send_event(self, window, id, "Object", member, detail, detail1, 0, value)
end

-- Sends events for all changes of an object that was requested before.
local function report_object_changes(self, window, id, reported_object)
	--: is(self, AtspiServer)
	--: is(window, ServedWindow)
	--: is(id, String)
	--: is(reported_object, ReportedObject)
	--: returns()
	local about = window.accessibility_tree:describe_object(id)
	if not about or id ~= "" and not window.element_tree.tree_state.nodes_by_path[id] then
		window.reported_objects[id] = nil
		if not about then send_object_event(self, window, id, "StateChanged", "defunct", 1, nil) end
		return
	end
	local served_object = { window = window, id = id, accessible_object = about }
	--: is(served_object, ServedObject)
	local name, states = get_object_name(served_object), compute_states(served_object)
	if name ~= reported_object.name then
		reported_object.name = name
		send_object_event(self, window, id, "PropertyChange", "accessible-name", 0, dbus_value.variant("s", dbus_value.text(name)))
	end
	local value = ROLES_WITH_READ_ONLY_VALUE[about.control.role] and about.control.value_text or nil
	if value ~= reported_object.value then
		reported_object.value = value
		send_object_event(self, window, id, "PropertyChange", "accessible-value", 0, dbus_value.variant("d", dbus_value.number(tonumber(value or "") or 0)))
	end
	for bit, called in pairs(REPORTED_STATE_NAMES) do
		if (states[bit] == true) ~= (reported_object.reported_states[bit] == true) then
			send_object_event(self, window, id, "StateChanged", called, states[bit] and 1 or 0, nil)
		end
	end
	reported_object.reported_states = states
	local previous_child_ids = reported_object.child_ids
	if not previous_child_ids then return end
	local child_ids, is_child, was_child = about.child_count <= MAX_CHILDREN_PER_REPLY and list_child_ids(served_object) or nil, {}, {}
	--: is(is_child, Map(String, Boolean))
	--: is(was_child, Map(String, Boolean))
	for _, child in ipairs(child_ids or {}) do is_child[child] = true end
	for i, child in ipairs(previous_child_ids) do
		was_child[child] = true
		if not is_child[child] then
			send_object_event(self, window, id, "ChildrenChanged", "remove", i - 1, dbus_value.variant("(so)", create_object_reference(self, format_object_path(window, child))))
		end
	end
	for i, child in ipairs(child_ids or {}) do
		if not was_child[child] then
			send_object_event(self, window, id, "ChildrenChanged", "add", i - 1, dbus_value.variant("(so)", create_object_reference(self, format_object_path(window, child))))
		end
	end
	reported_object.child_ids = child_ids
end

-- The maximum length of a reported change. Changes can have 100 MB, and no client needs that much.
local MAX_REPORTED_CODE_POINTS = 10000

local function report_text_changes(self, window, id)
	--: is(self, AtspiServer)
	--: is(window, ServedWindow)
	--: is(id, Optional(String))
	--: returns()
	local about = id and window.accessibility_tree:describe_object(id)
	local field_text = id and about and get_field_text({ window = window, id = id, accessible_object = about })
	if not id or not field_text then
		window.reported_text = nil
		return
	end
	local reported_text = { id = id, content = field_text.content, caret_code_point = code_point_from_byte(field_text, field_text.edited_text.caret), anchor_code_point = code_point_from_byte(field_text, field_text.edited_text.anchor) }
	--: is(reported_text, ReportedText)
	local previous_text = window.reported_text
	window.reported_text = reported_text
	if not previous_text or previous_text.id ~= id then return end
	local change_start, old_change_end, new_change_end = piece_tree.get_changed_range(previous_text.content, reported_text.content)
	local start = piece_tree.count_code_points_before(reported_text.content, change_start)
	local function report_change(detail, content, change_end)
		--: is(detail, String); is(content, piece_tree.PieceTree); is(change_end, Number)
		--: returns()
		local count = piece_tree.count_code_points_before(content, change_end) - start
		if count <= 0 then return end
		local text_ = field_text.edited_text.password and PASSWORD_CHARACTER:rep(count) or piece_tree.get_text_range(content, change_start, min(change_end, piece_tree.get_code_point_start(content, start + MAX_REPORTED_CODE_POINTS)))
		send_event(self, window, id, "Object", "TextChanged", detail, start, count, dbus_value.variant("s", dbus_value.text(text_)))
	end
	report_change("delete", previous_text.content, old_change_end)
	report_change("insert", reported_text.content, new_change_end)
	if reported_text.caret_code_point ~= previous_text.caret_code_point then send_object_event(self, window, id, "TextCaretMoved", "", reported_text.caret_code_point, nil) end
	local has_selection, had_selection = reported_text.caret_code_point ~= reported_text.anchor_code_point, previous_text.caret_code_point ~= previous_text.anchor_code_point
	if (has_selection or had_selection) and (reported_text.caret_code_point ~= previous_text.caret_code_point or reported_text.anchor_code_point ~= previous_text.anchor_code_point) then
		send_object_event(self, window, id, "TextSelectionChanged", "", 0, nil)
	end
end

-- AtspiLive: the priority of announcements by the role of the message.
local LIVE_PRIORITIES_BY_ROLE = { status = 1, alert = 2 }
--: is(LIVE_PRIORITIES_BY_ROLE, Map(String, Number))

-- Announces status messages, regardless of the focus.
local function report_announcements(self, window)
	--: is(self, AtspiServer)
	--: is(window, ServedWindow)
	--: returns()
	local announcements = {}
	--: is(announcements, Map(String, String))
	for path, node in pairs(window.element_tree.tree_state.nodes_by_path) do
		local control = node.element.control
		local priority, announcement = control and (LIVE_PRIORITIES_BY_ROLE[control.role] or control.announcement and 1), control and (control.announcement or control.name) or ""
		if priority then
			announcements[path] = announcement
			if announcement ~= "" and announcement ~= window.announcements_by_path[path] then send_object_event(self, window, path, "Announcement", "", priority, dbus_value.variant("s", dbus_value.text(announcement))) end
		end
	end
	window.announcements_by_path = announcements
end

-- Must be called after anything in the windows may have changed. Sends events for the changes if a client is registered for any.
function AtspiServer:report_changes()
	--: returns()
	if self.listener_count == 0 or self.connection.dbus_disconnect_reason then return end
	for _, window in ipairs(self.windows) do
		local is_active = window.element_tree.tree_state.is_window_active
		if is_active ~= window.was_reported_active then
			window.was_reported_active = is_active
			send_event(self, window, "", "Window", is_active and "Activate" or "Deactivate", "", 0, 0, dbus_value.variant("s", dbus_value.text(window.title)))
			send_object_event(self, window, "", "StateChanged", "active", is_active and 1 or 0, nil)
			-- Report the focus again.
			window.reported_focused_id = nil
		end
		for id, reported_object in pairs(window.reported_objects) do report_object_changes(self, window, id, reported_object) end
		local cached_selection = window.cached_selection
		if cached_selection and cached_selection.change_reader.is_invalidated and not cached_selection.was_change_reported then
			cached_selection.was_change_reported = true
			send_object_event(self, window, cached_selection.id, "SelectionChanged", "", 0, nil)
		end
		local focus = window.accessibility_tree:get_focused_id()
		if is_active and focus ~= window.reported_focused_id then
			local reported_focused_id = window.reported_focused_id
			window.reported_focused_id = focus
			if reported_focused_id then send_object_event(self, window, reported_focused_id, "StateChanged", "focused", 0, nil) end
			if focus then send_object_event(self, window, focus, "StateChanged", "focused", 1, nil) end
		end
		report_text_changes(self, window, focus)
		report_announcements(self, window)
	end
end

-- Windows -------------------------------------------------------------------------------------

-- connection: a connection to the accessibility bus.
function M.new(connection, application_name)
	--: is(connection, dbus.PolledConnection)
	--: is(application_name, String)
	--: returns(AtspiServer)
	local windows_by_number, order = {}, {}
	--: is(windows_by_number, Map(Number, ServedWindow))
	--: is(order, List(ServedWindow))
	-- application_id: the id of the program in the registry. desktop_reference: the parent of the program. listener_count: the number of
	-- events for which clients are registered.
	local self = setmetatable({ connection = connection, name = application_name, windows_by_number = windows_by_number, windows = order, last_window_number = 0, application_id = 0, desktop_reference = nil,
		listener_count = 0 }, AtspiServer)
	connection:set_method_call_handler(function(call) return handle_call(self, call) end)
	connection:set_readable_callback(function()
		while connection:read_and_dispatch(0) do end
		if connection.dbus_disconnect_reason then connection:set_readable_callback(nil) end
	end)
	connection:subscribe_to_signal({ sender_name = nil, interface_name = REGISTRY_NAME, signal_name = "EventListenerRegistered" },
		function() self.listener_count = self.listener_count + 1 end)
	connection:subscribe_to_signal({ sender_name = nil, interface_name = REGISTRY_NAME, signal_name = "EventListenerDeregistered" }, function()
		self.listener_count = max(0, self.listener_count - 1)
		if self.listener_count == 0 then
			for _, window in ipairs(self.windows) do window.reported_objects, window.reported_focused_id, window.reported_text = {}, nil, nil end
		end
	end)
	connection:call_method(REGISTRY_NAME, REGISTRY_PATH, REGISTRY_NAME, "GetRegisteredEvents", "", {}, function(reply)
		local addresses = reply.is_success and dbus_value.as_items(reply.body[1])
		if addresses then self.listener_count = self.listener_count + #addresses end
	end)
	connection:call_method(REGISTRY_NAME, ROOT_PATH, INTERFACE_PREFIX .. "Socket", "Embed", "(so)", { create_object_reference(self, ROOT_PATH) }, function(reply)
		local values = dbus_value.as_items(reply.body[1])
		if reply.is_success and values then self.desktop_reference = dbus_value.items(values) end
	end)
	return self
end

function AtspiServer:add_window(element_tree, title)
	--: is(element_tree, element_trees.UI)
	--: is(title, String)
	--: returns()
	self.last_window_number = self.last_window_number + 1
	local window = { number = self.last_window_number, element_tree = element_tree, title = title, accessibility_tree = accessibility_trees.new(element_tree), reported_objects = {}, reported_focused_id = nil, was_reported_active = false,
		reported_text = nil, cached_selection = nil, announcements_by_path = {} }
	--: is(window, ServedWindow)
	self.windows_by_number[self.last_window_number] = window
	self.windows[#self.windows + 1] = window
	if self.listener_count > 0 then
		self.connection:emit_signal(ROOT_PATH, INTERFACE_PREFIX .. "Event.Object", "ChildrenChanged", "siiva{sv}", { dbus_value.text("add"), dbus_value.number(#self.windows - 1),
			dbus_value.number(0), dbus_value.variant("(so)", create_object_reference(self, format_object_path(window, ""))), dbus_value.items({}) })
	end
end

function AtspiServer:set_window_title(element_tree, title)
	--: is(element_tree, element_trees.UI)
	--: is(title, String)
	--: returns()
	for _, window in ipairs(self.windows) do if window.element_tree == element_tree then window.title = title end end
end

function AtspiServer:remove_window(element_tree)
	--: is(element_tree, element_trees.UI)
	--: returns()
	for i, window in ipairs(self.windows) do
		if window.element_tree == element_tree then
			table.remove(self.windows, i)
			self.windows_by_number[window.number] = nil
			if self.listener_count > 0 then
				self.connection:emit_signal(ROOT_PATH, INTERFACE_PREFIX .. "Event.Object", "ChildrenChanged", "siiva{sv}", { dbus_value.text("remove"), dbus_value.number(i - 1),
					dbus_value.number(0), dbus_value.variant("(so)", create_object_reference(self, format_object_path(window, ""))), dbus_value.items({}) })
			end
			return
		end
	end
end

function AtspiServer:close()
	--: returns()
	self.connection:set_readable_callback(nil)
	self.connection:close_polled_dbus_connection()
end

M.AtspiServer = AtspiServer

return M
