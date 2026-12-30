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

--: Level = OneOf("behind all", "behind windows", "above windows", "above all")
--: Keyboard = OneOf("never", "when clicked", "all")
--: Edges = { top = Boolean, right = Boolean, bottom = Boolean, left = Boolean }
--: Gaps = { top = Number, right = Number, bottom = Number, left = Number }
--: KeepsFree = { discriminator = "keeps free", size = Optional(Number) }
--: StaysOut = { discriminator = "stays out" }
--: Ignores = { discriminator = "ignores" }
--: Room = OneOf(KeepsFree, StaysOut, Ignores)
--: Ordinary = { discriminator = "ordinary" }
--: Pinned = { discriminator = "pinned", level = Level, edges = Edges, gaps = Optional(Gaps), width = Optional(Number), height = Optional(Number), room = Room, screen = Optional(String), keyboard = Keyboard }
--: WindowRole = OneOf(Ordinary, Pinned)

local M = {}

M.ORDINARY = { discriminator = "ordinary" } --: is(M.ORDINARY, Ordinary)

function M.kept_edge(pinned)
	--: is(pinned, Pinned)
	--: returns(Optional(String))
	local e = pinned.edges
	local is_across, is_down = e.left == e.right, e.top == e.bottom
	if is_across and not is_down then return e.top and "top" or "bottom" end
	if is_down and not is_across then return e.left and "left" or "right" end
	return nil
end

function M.screen(where)
	--: is(where, WindowRole)
	--: returns(Optional(String))
	if where.discriminator == "ordinary" then return nil end
	return where.screen
end

function M.problem(where)
	--: is(where, WindowRole)
	--: returns(Optional(String))
	if where.discriminator == "ordinary" then return nil end
	if where.room.discriminator == "keeps free" and not M.kept_edge(where) then return "room can only be kept free at one edge of the screen" end
	return nil
end

return M
