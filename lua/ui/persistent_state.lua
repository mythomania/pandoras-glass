-- State that only belongs to the UI, by name: selections, scroll positions, unfinished input, focus. It's stored separately from
-- the elements, so it's independent of whether they currently exist.
--
--   kept.new(saved) -> kept; saved: a previous result of out(), or nil
--   kept:out() -> everything as plain data: tables, strings, numbers and booleans, so that the caller can
--     save it. Doesn't include passwords. kept:out(true): without the fields, whose texts can be long
--   kept:choice(name), kept:place(name), kept:plane(name), kept:field(name, options): always the same object for a name; created on first use
--   kept:hear(heard): heard(name, how, edit, field): called for each edit in a field, as in text.edit, for recording it. Not called for passwords
--   kept:stroke(how): one gesture changes several things, which are one change to the person who makes it (ui.input, "Painting a value"). how: "begins"; then "ends", or "gives up": it's to be as
--     before. The fields take what is done to their texts from "begins" on as one edit, which is one undo step, and undo it at "gives up"; what that doesn't put back, the caller does afterwards.
--     Only texts are told: nothing else that can be painted has undo steps yet
--   kept:state() -> the current state (ui.interaction_state), which isn't saved
--   kept:asking() -> for lists, selects and menus (ui.item_queries); shared by all names
--   kept:timers() -> the timers (ui.timer); shared by all names
--   kept:under(name) -> kept: the same store, with this prefix for every name
--   kept:guest(is_quiet) -> what elements.Part has as `guest`, for a UI with this kept inside another one
--   kept:forget(name): resets what was stored under this name, or under names inside it
--
-- To show the same state in another UI, use the same names. It then shares the selection and position.
-- For a second, independent view, use kept:under("second"). Only the program can know which one is wanted.
local item_queries = require("ui.item_queries")
local list_selections = require("ui.choice")

local edits = require("text.edit")
local elements = require("ui.elements")
local text_fields = require("ui.text_field")
local plane_views = require("ui.zoomable_plane")
local scroll_positions = require("ui.scroll_position")
local interaction_states = require("ui.interaction_state")
local text_operations = require("unicode.text_operations")
local timer_queues = require("ui.timer")

local M = {}

-- The path of the focused element; by_key: it got the focus by Tab, so a focus indicator is shown.
--: SavedFocus = { path = String, is_focused_by_keyboard = Boolean }
--: SavedUiState = {
--:   list_selections = Map(String, list_selections.SavedListSelection), scroll_positions = Map(String, scroll_positions.ScrollAnchor),
--:   text_fields = Map(String, text_fields.SavedFieldState), focus_by_scope = Map(String, SavedFocus), plane_views = Optional(Map(String, plane_views.Saved)),
--: }

-- saved: loaded state that hasn't been used yet.
-- waiting: the same for planes.
--: UiStateStore = {
--:   plane_views = Map(String, plane_views.Plane), unused_saved_plane_views = Map(String, plane_views.Saved), item_query_queue = item_queries.ItemQueryQueue, timer_queue = timer_queues.TimerQueue,
--:   unused_saved_state = SavedUiState, list_selections = Map(String, list_selections.ListSelection), scroll_positions = Map(String, scroll_positions.ScrollPosition), text_fields = Map(String, text_fields.Field),
--:   focus_by_scope = Map(String, SavedFocus), interaction_states = Map(String, interaction_states.InteractionState), on_field_edited = Optional(FieldEditCallback),
--: }
--: FieldEditCallback = Function({ String, String, edits.Edit, text_fields.Field }, {})

local UiState = {}
UiState.__index = UiState

local function create_empty_saved_state()
	local by_choice, by_place, by_field, by_focus = {}, {}, {}, {}
	--: is(by_choice, Map(String, list_selections.SavedListSelection))
	--: is(by_place, Map(String, scroll_positions.ScrollAnchor))
	--: is(by_field, Map(String, text_fields.SavedFieldState))
	--: is(by_focus, Map(String, SavedFocus))
	local saved = { list_selections = by_choice, scroll_positions = by_place, text_fields = by_field, focus_by_scope = by_focus }
	--: is(saved, SavedUiState)
	return saved
end

function M.new(saved)
	--: is(saved, Optional(SavedUiState))
	--: returns(UiState)
	local waiting, by_choice, by_place, by_field, by_focus, by_window, by_plane, of_planes = create_empty_saved_state(), {}, {}, {}, {}, {}, {}, {}
	--: is(by_plane, Map(String, plane_views.Plane))
	--: is(of_planes, Map(String, plane_views.Saved))
	--: is(by_window, Map(String, interaction_states.InteractionState))
	--: is(by_choice, Map(String, list_selections.ListSelection))
	--: is(by_place, Map(String, scroll_positions.ScrollPosition))
	--: is(by_field, Map(String, text_fields.Field))
	--: is(by_focus, Map(String, SavedFocus))
	if saved then
		for name, value in pairs(saved.list_selections) do waiting.list_selections[name] = value end
		for name, value in pairs(saved.scroll_positions) do waiting.scroll_positions[name] = value end
		for name, value in pairs(saved.text_fields) do waiting.text_fields[name] = value end
		for name, value in pairs(saved.focus_by_scope) do by_focus[name] = value end
		for name, value in pairs(saved.plane_views or {}) do of_planes[name] = value end
	end
	local store = { plane_views = by_plane, unused_saved_plane_views = of_planes, item_query_queue = item_queries.new(), timer_queue = timer_queues.new(), unused_saved_state = waiting, list_selections = by_choice, scroll_positions = by_place, text_fields = by_field, focus_by_scope = by_focus, interaction_states = by_window }
	--: is(store, UiStateStore)
	return setmetatable({ store = store, name_prefix = "" }, UiState)
end

function UiState:get_scoped_state(name)
	--: is(name, String)
	--: returns(UiState)
	return setmetatable({ store = self.store, name_prefix = self.name_prefix .. name .. "/" }, UiState)
end

function UiState:get_list_selection(name)
	--: is(name, String)
	--: returns(list_selections.ListSelection)
	local store = self.store
	name = self.name_prefix .. name
	local list_selection = store.list_selections[name]
	if not list_selection then
		list_selection = list_selections.new(store.unused_saved_state.list_selections[name])
		store.list_selections[name], store.unused_saved_state.list_selections[name] = list_selection, nil
	end
	return list_selection
end

function UiState:get_scroll_position(name)
	--: is(name, String)
	--: returns(scroll_positions.ScrollPosition)
	local store = self.store
	name = self.name_prefix .. name
	local scroll_position = store.scroll_positions[name]
	if not scroll_position then
		scroll_position = scroll_positions.new(store.unused_saved_state.scroll_positions[name])
		store.scroll_positions[name], store.unused_saved_state.scroll_positions[name] = scroll_position, nil
	end
	return scroll_position
end

-- Has to be called when a view is removed. Its position is only kept if it isn't at the start.
function UiState:release_scroll_position(name)
	--: is(name, String)
	--: returns()
	name = self.name_prefix .. name
	local scroll_position = self.store.scroll_positions[name]
	if scroll_position and scroll_position:is_at_start() then self.store.scroll_positions[name] = nil end
end

function UiState:get_plane_view(name)
	--: is(name, String)
	--: returns(plane_views.Plane)
	local store = self.store
	name = self.name_prefix .. name
	local plane_view = store.plane_views[name]
	if not plane_view then
		plane_view = plane_views.new(store.unused_saved_plane_views[name])
		store.plane_views[name], store.unused_saved_plane_views[name] = plane_view, nil
	end
	return plane_view
end

-- options.text is only used if there's no stored text. The callbacks of the last caller are used, so that a field
-- can be continued in another UI.
function UiState:get_text_field(name, options, linked_field)
	--: is(linked_field, Optional(text_fields.Field))
	--: is(name, String)
	--: is(options, text_fields.Options)
	--: returns(text_fields.Field)
	local store = self.store
	name = self.name_prefix .. name
	local field = store.text_fields[name]
	if not field then
		field = text_fields.new(options, not linked_field and store.unused_saved_state.text_fields[name] or nil, linked_field)
		if not options.password then
			local new_field = field
			new_field.edited_text.on_edit_history_changed = function(edit_event, edit)
				local on_field_edited = store.on_field_edited
				if on_field_edited then on_field_edited(name, edit_event, edit, new_field) end
			end
		end
		store.text_fields[name], store.unused_saved_state.text_fields[name] = field, nil
	else
		field:adopt(options)
	end
	return field
end

function UiState:set_field_edit_callback(on_field_edited)
	--: is(on_field_edited, FieldEditCallback)
	--: returns()
	self.store.on_field_edited = on_field_edited
end

function UiState:set_stroke_phase(phase)
	--: is(phase, String)
	--: returns()
	for _, field in pairs(self.store.text_fields) do field.edited_text:together(phase == "begins", phase == "gives up") end
end

function UiState:get_interaction_state()
	local states_by_path = self.store.interaction_states
	local state = states_by_path[self.name_prefix] or interaction_states.new()
	states_by_path[self.name_prefix] = state
	return state
end

function UiState:get_item_query_queue() return self.store.item_query_queue end

function UiState:get_timer_queue() return self.store.timer_queue end

function UiState:create_nested_ui_context(is_quiet)
	--: is(is_quiet, Boolean)
	--: returns(elements.NestedUiContext)
	local ui_state = self
	return { stroke = function(how) ui_state:set_stroke_phase(how) end, part_path = nil, is_quiet = is_quiet, place = function(name) return ui_state:get_scroll_position(name) end, let_go = function(name) ui_state:release_scroll_position(name) end, state = ui_state:get_interaction_state(), timers = ui_state:get_timer_queue(), asking = ui_state:get_item_query_queue() }
end

-- The focus, or nil.
function UiState:get_focus() return self.store.focus_by_scope[self.name_prefix] end

function UiState:set_focus(path, is_by_keyboard)
	--: is(path, Optional(String))
	--: is(is_by_keyboard, Boolean)
	--: returns()
	local focus = path and { path = path, is_focused_by_keyboard = is_by_keyboard } or nil
	--: is(focus, Optional(SavedFocus))
	self.store.focus_by_scope[self.name_prefix] = focus
end

local function remove_entries_inside(entries_by_name, name)
	--: is(name, String)
	--: returns()
	local removed_names = {}
	--: is(removed_names, List(String))
	for entry_name in pairs(entries_by_name) do
		if entry_name == name or text_operations.starts(entry_name, name .. "/") then removed_names[#removed_names + 1] = entry_name end
	end
	for _, entry_name in ipairs(removed_names) do entries_by_name[entry_name] = nil end
end

function UiState:discard_state(name)
	--: is(name, String)
	--: returns()
	name = self.name_prefix .. name
	local store = self.store
	remove_entries_inside(store.list_selections, name)
	remove_entries_inside(store.scroll_positions, name)
	remove_entries_inside(store.text_fields, name)
	remove_entries_inside(store.focus_by_scope, name)
	remove_entries_inside(store.interaction_states, name)
	remove_entries_inside(store.plane_views, name)
	remove_entries_inside(store.unused_saved_plane_views, name)
	remove_entries_inside(store.unused_saved_state.list_selections, name)
	remove_entries_inside(store.unused_saved_state.scroll_positions, name)
	remove_entries_inside(store.unused_saved_state.text_fields, name)
end

function UiState:create_saved_state(is_without_fields)
	--: is(is_without_fields, Optional(Boolean))
	--: returns(SavedUiState)
	local store, out, seen, any = self.store, create_empty_saved_state(), {}, false
	--: is(seen, Map(String, plane_views.Saved))
	for name, value in pairs(store.unused_saved_plane_views) do seen[name], any = value, true end
	for name, plane in pairs(store.plane_views) do
		if plane.fits ~= "whole" then seen[name], any = plane:out(), true end
	end
	if any then out.plane_views = seen end
	for name, value in pairs(store.unused_saved_state.list_selections) do out.list_selections[name] = value end
	for name, value in pairs(store.unused_saved_state.scroll_positions) do out.scroll_positions[name] = value end
	if not is_without_fields then
		for name, value in pairs(store.unused_saved_state.text_fields) do out.text_fields[name] = value end
		for name, field in pairs(store.text_fields) do out.text_fields[name] = field:out() end
	end
	for name, choice in pairs(store.list_selections) do
		if choice.active_key or choice.selected_count > 0 then out.list_selections[name] = choice:create_saved_state() end
	end
	for name, place in pairs(store.scroll_positions) do
		if not place:is_at_start() then out.scroll_positions[name] = place:get_scroll_anchor() end
	end
	for name, focus in pairs(store.focus_by_scope) do out.focus_by_scope[name] = { path = focus.path, is_focused_by_keyboard = focus.is_focused_by_keyboard } end
	return out
end

M.Kept = UiState

return M
