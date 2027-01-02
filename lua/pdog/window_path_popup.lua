-- The popup beside a window's name that shows the whole path, in which each folder goes there. The last part is the name itself, which does what the name does.
--: local backdrop_renderer = require("backdrop.backdrop_renderer")
--: local elements = require("ui.elements")
--: local markings = require("ui.marking_menu")
--: local nears = require("ui.attached_popup")
--: local popups = require("window.popup")
--: local presentations = require("pdog.presentation")
--: local windows = require("window.window")
local M = {}

local WindowPathPopup = {} --: is_interface(WindowPathPopup)
-- The pointer came onto the control beside the window that has this key, or left it. Returns whether the path is shown at that control, so that no tooltip is to be.
function WindowPathPopup.notify_control_hover_changed(control_key, is_entered)
	--: is(control_key, String); is(is_entered, Boolean)
	--: returns(Boolean)
end
function WindowPathPopup.close_window_path_popup()
	--: returns()
end
-- Also opens it when it's due, and closes it when the pointer has been away from it and the name for a while.
function WindowPathPopup.draw_window_path_popup_if_changed()
	--: returns()
end
-- The popup while it's open, such as for a drag that starts in it.
function WindowPathPopup.find_open_window_path_popup()
	--: returns(Optional(nears.AttachedPopup))
end
-- Returns whether the event was for it.
function WindowPathPopup.handle_window_path_popup_event(event)
	--: is(event, windows.WindowEvent)
	--: returns(Boolean)
end
function WindowPathPopup.add_window_path_popup_backdrop_areas(backdrop_areas)
	--: is(backdrop_areas, List(backdrop_renderer.BackdropArea))
	--: returns()
end
function WindowPathPopup.is_window_path_popup_drawn()
	--: returns(Boolean)
end
-- math.huge: nothing is due.
function WindowPathPopup.get_ms_until_window_path_popup_event()
	--: returns(Number)
end

-- window_path_popup_delay_ms: how long the pointer rests on the name before the path is shown. find_window_name_control_box(): that of the control with the name. list_window_path_folder_links(): the folders of the path, from
-- the top down. get_hint(): what can be done with the name. is_window_path_popup_blocked(): something else is open where it would be. press_window_name(input): "name:click", "name:ctrl+click" or "name:drag".
-- open_popup_beside_window_name(create_content, name_box, on_pointer_event): opens it beside the name. window_path_popup_control_id: the control_id that drag_linked_folder gets.
--: WindowPathPopupOptions = {
--:   get_now_ms = Function({}, { Number }), window_path_popup_delay_ms = Number, window_path_popup_control_id = String, popup_user_preferences = elements.UserPreferences, get_popup_colors = Function({}, { markings.ControlColors }),
--:   find_window_name_control_box = Function({}, { Optional(popups.DeviceRect) }), get_window_name_label = Function({}, { Optional(String) }), get_window_name_hint = Function({}, { String }),
--:   list_window_path_folder_links = Function({}, { Optional(List(presentations.ParentFolderLink)) }), is_window_path_popup_blocked = Function({}, { Boolean }), press_window_name = Function({ String }, {}),
--:   open_popup_beside_window_name = Function({ Function({ String }, { elements.Element }), popups.DeviceRect, nears.PointerEventCallback }, { Optional(nears.AttachedPopup) }),
--: }
--: is_data_type(WindowPathPopupOptions)
--: CreateWindowPathPopup = Function({ WindowPathPopupOptions }, { WindowPathPopup })

M.WindowPathPopup = WindowPathPopup
return M
