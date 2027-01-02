-- The program's icon among those that a desktop shows in its bar, with a menu.
--
--   DesktopTray: show_icon(what) -> ShownIcon, at once: whether anything draws the icon isn't known. It comes back by itself when what draws it starts anew
--   IconToShow: icon_title: for people. icon_pictures: the icon in several sizes. menu_items(): the menu, asked for again after items_changed()
--     icon_pressed(token): the icon itself was pressed. item_chosen(id, token): an item of the menu was. token: lets a window come to the front (xdg_activation_v1), nil if nobody gave one.
--     Neither is called before the call that made the icon has returned
--   TrayItem: begins_group: a line is above it
--   TrayPicture: picture_side * picture_side numbers 0xAARRGGBB, not multiplied by the alpha, from the top left, row by row
--   ShownIcon: remove_icon(): nothing is called any more

--: TrayItem = { item_id = String, item_label = String, begins_group = Boolean }
--: TrayPicture = { picture_side = Number, unmultiplied_argb_pixels = List(Number) }
--: IconToShow = { icon_title = String, icon_pictures = List(TrayPicture), menu_items = Function({}, { List(TrayItem) }), icon_pressed = Function({ Optional(String) }, {}), item_chosen = Function({ String, Optional(String) }, {}) }
--: is_data_type(IconToShow)
local ShownIcon = {} --: is_interface(ShownIcon)
function ShownIcon.items_changed()
	--: returns()
end
function ShownIcon.remove_icon()
	--: returns()
end
local DesktopTray = {} --: is_interface(DesktopTray)
function DesktopTray.show_icon(icon_to_show)
	--: is(icon_to_show, IconToShow)
	--: returns(ShownIcon)
end

return { ShownIcon = ShownIcon, DesktopTray = DesktopTray }
