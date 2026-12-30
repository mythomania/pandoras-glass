-- The kind of place that a window has: an ordinary window, or pinned to the screen. Independent of what the window shows.
--
--   Ordinary: moved by the user and arranged by the desktop, like all windows
--   Pinned: stays in place, on all workspaces
--     level: "behind all", as a wallpaper; "behind windows"; "above windows"; "above all", also above fullscreen windows
--     edges: the edges of the screen that it's attached to. Two opposite ones: it fills the space between them. None: centered
--     gaps: the distance from these edges. nil: none
--     width, height: nil: determined by the content. Ignored between two opposite edges
--     room: KeepsFree: other windows leave this much space at its edge; size: nil: its thickness. Only at one edge, optionally with both adjacent ones. StaysOut: avoids space reserved by
--       others. Ignores: doesn't
--     screen: a name from screens.screens; the window is hidden while that screen is missing. nil: the screen in use when it's placed, or another one if that is removed
--     keyboard: "never"; "when clicked", as a window; "all": has the keyboard while it exists, whatever is clicked
--   All sizes are in logical pixels.
--
--   places.kept_edge(pinned) -> the edge at which it can reserve space, or nil
--   places.screen(where) -> the name of its screen, or nil
--   places.problem(where) -> why this isn't valid, or nil

--: PinnedLevel = OneOf("behind all", "behind windows", "above windows", "above all")
--: KeyboardFocusMode = OneOf("never", "when clicked", "all")
--: ScreenEdges = { top = Boolean, right = Boolean, bottom = Boolean, left = Boolean }
--: EdgeGaps = { top = Number, right = Number, bottom = Number, left = Number }
--: ReservesSpace = { discriminator = "keeps free", reserved_size = Optional(Number) }
--: AvoidsReservedSpace = { discriminator = "stays out" }
--: IgnoresReservedSpace = { discriminator = "ignores" }
--: ReservedSpaceMode = OneOf(ReservesSpace, AvoidsReservedSpace, IgnoresReservedSpace)
--: OrdinaryWindow = { discriminator = "ordinary" }
--: PinnedWindow = { discriminator = "pinned", level = PinnedLevel, edges = ScreenEdges, gaps = Optional(EdgeGaps), width = Optional(Number), height = Optional(Number), reserved_space_mode = ReservedSpaceMode, screen = Optional(String), keyboard_focus_mode = KeyboardFocusMode }
--: WindowRole = OneOf(OrdinaryWindow, PinnedWindow)

local M = {}

M.ORDINARY = { discriminator = "ordinary" } --: is(M.ORDINARY, OrdinaryWindow)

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

function M.find_validation_error(window_role)
	--: is(window_role, WindowRole)
	--: returns(Optional(String))
	if window_role.discriminator == "ordinary" then return nil end
	if window_role.reserved_space_mode.discriminator == "keeps free" and not M.find_reservable_edge(window_role) then return "room can only be kept free at one edge of the screen" end
	return nil
end

return M
