-- Where a window is: an ordinary one among the others, or pinned to the screen. That belongs to the spot and not to what is shown there, which looks the same anywhere.
--
--   Ordinary: the person moves it and the desktop arranges it, as all windows
--   Pinned: it stays where it's put, on all workspaces
--     level: "behind all", as a wallpaper; "behind windows"; "above windows"; "above all", also what fills the screen
--     edges: which of the screen's it lies at. Two that are opposite: it's as long as there is room between them. None: in the middle
--     gaps: how far from these edges. nil: none
--     width, height: nil: as large as whoever draws it says. Neither counts between two opposite edges
--     room: KeepsFree: other windows leave that much free at its edge; size: nil as thick as it is. Only at one edge, also with both beside it. StaysOut: not where others keep room free.
--       Ignores: also there
--     screen: what it's called, as in screens.screens; it isn't seen as long as that one is gone. nil: the one that is in use when it's put there, and another one if that goes
--     keyboard: "never"; "when clicked", as with a window; "all" for as long as it's there, whatever else is clicked
--   All in logical pixels.
--
--   places.kept_edge(pinned) -> the edge at which it can keep room free, or nil
--   places.screen(where) -> what the screen is called that it's for, or nil
--   places.problem(where) -> why that can't be anywhere, or nil

--: Level = OneOf("behind all", "behind windows", "above windows", "above all")
--: Keyboard = OneOf("never", "when clicked", "all")
--: Edges = { top = Boolean, right = Boolean, bottom = Boolean, left = Boolean }
--: Gaps = { top = Number, right = Number, bottom = Number, left = Number }
--: KeepsFree = { is = "keeps free", size = Optional(Number) }
--: StaysOut = { is = "stays out" }
--: Ignores = { is = "ignores" }
--: Room = OneOf(KeepsFree, StaysOut, Ignores)
--: Ordinary = { is = "ordinary" }
--: Pinned = { is = "pinned", level = Level, edges = Edges, gaps = Optional(Gaps), width = Optional(Number), height = Optional(Number), room = Room, screen = Optional(String), keyboard = Keyboard }
--: Where = OneOf(Ordinary, Pinned)

local M = {}

M.ORDINARY = { is = "ordinary" } --: is(M.ORDINARY, Ordinary)

function M.kept_edge(pinned)
	--: is(pinned, Pinned)
	local e = pinned.edges
	local is_across, is_down = e.left == e.right, e.top == e.bottom
	if is_across and not is_down then return e.top and "top" or "bottom" end
	if is_down and not is_across then return e.left and "left" or "right" end
	return nil
end
--: is_function(M.kept_edge, { Pinned }, { Optional(String) })

function M.screen(where)
	--: is(where, Where)
	if where.is == "ordinary" then return nil end
	return where.screen
end
--: is_function(M.screen, { Where }, { Optional(String) })

function M.problem(where)
	--: is(where, Where)
	if where.is == "ordinary" then return nil end
	if where.room.is == "keeps free" and not M.kept_edge(where) then return "room can only be kept free at one edge of the screen" end
	return nil
end
--: is_function(M.problem, { Where }, { Optional(String) })

return M
