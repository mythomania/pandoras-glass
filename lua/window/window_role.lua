-- Whether a window is an ordinary window or pinned to the screen. This doesn't depend on what the window shows.

-- "behind all": As a wallpaper. "above all": Also above fullscreen windows.
--: PinnedLevel = OneOf("behind all", "behind windows", "above windows", "above all")
-- "when clicked": As for ordinary windows. "all": Has the keyboard focus while it exists, whatever is clicked.
--: KeyboardFocusMode = OneOf("never", "when clicked", "all")
--: ScreenEdges = { top = Boolean, right = Boolean, bottom = Boolean, left = Boolean }
--: EdgeGaps = { top = Number, right = Number, bottom = Number, left = Number }
-- Other windows leave space at the window's edge. Requires find_reservable_edge(). reserved_size: nil: the window's thickness.
--: ReservesSpace = { discriminator = "keeps free", reserved_size = Optional(Number) }
-- The window stays out of space that others have reserved.
--: AvoidsReservedSpace = { discriminator = "stays out" }
-- The window may cover space that others have reserved.
--: IgnoresReservedSpace = { discriminator = "ignores" }
--: ReservedSpaceMode = OneOf(ReservesSpace, AvoidsReservedSpace, IgnoresReservedSpace)
-- Moved by the user and arranged by the desktop.
--: OrdinaryWindow = { discriminator = "ordinary" }
-- Stays in place, on all workspaces. All sizes are in logical pixels.
-- edges: The edges of the screen that the window is attached to. With two opposite ones, it fills the space between them. With none, it's
--   centered.
-- gaps: The distance from these edges; nil: none.
-- width, height: nil: determined by the content. Ignored between two opposite edges.
-- screen: A name from screens.screens. The window is hidden while this screen isn't connected. nil: the screen that is in use when the
--   window is placed, or another one if that is disconnected.
--: PinnedWindow = { discriminator = "pinned", level = PinnedLevel, edges = ScreenEdges, gaps = Optional(EdgeGaps), width = Optional(Number), height = Optional(Number), reserved_space_mode = ReservedSpaceMode, screen = Optional(String), keyboard_focus_mode = KeyboardFocusMode }
--: WindowRole = OneOf(OrdinaryWindow, PinnedWindow)

local M = {}

M.ORDINARY = { discriminator = "ordinary" } --: is(M.ORDINARY, OrdinaryWindow)

-- Returns the edge at which the window can reserve space, or nil. It has to be attached to only one edge, or also to both adjacent ones.
function M.find_reservable_edge(pinned)
	--: is(pinned, PinnedWindow)
	--: returns(Optional(String))
	local edges = pinned.edges
	local is_horizontally_symmetric, is_vertically_symmetric = edges.left == edges.right, edges.top == edges.bottom
	if is_horizontally_symmetric and not is_vertically_symmetric then return edges.top and "top" or "bottom" end
	if is_vertically_symmetric and not is_horizontally_symmetric then return edges.left and "left" or "right" end
	return nil
end

function M.find_screen_name(window_role)
	--: is(window_role, WindowRole)
	--: returns(Optional(String))
	if window_role.discriminator == "ordinary" then return nil end
	return window_role.screen
end

-- Returns why the role isn't valid, or nil.
function M.find_validation_error(window_role)
	--: is(window_role, WindowRole)
	--: returns(Optional(String))
	if window_role.discriminator == "ordinary" then return nil end
	if window_role.reserved_space_mode.discriminator == "keeps free" and not M.find_reservable_edge(window_role) then return "room can only be kept free at one edge of the screen" end
	return nil
end

return M
