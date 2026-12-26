-- Things on a plane, and lines between them: a board, a canvas, a drawing. A value, as a Document is: what was read, and what changes it makes another one. docs/notes.md has why it isn't one.
--
--   Board: things: what is behind first. All lengths are pixels at the usual size; x goes to the right, y goes down, and both can be negative
--     content: as it's to be kept. change(edits, told): the Board after all of them, or none. What isn't understood in it stays where it is, byte by byte
--   Thing, by `is`:
--     "text": is_markdown: whether signs in it mean something. "shape": text: nil if there is none in it
--     "file": address: as the board has it; part: a heading or a paragraph in it, as those who keep the file call it. "address": a page of the web
--     "group": what lies in its place belongs to it. "stroke": points, one after the other. "picture": address: a data: URL, or nil if the board doesn't have it
--     "unknown": something that is there, what: as those who made the board call it
--   Place: turned_radians: around its middle, clockwise. color: "red" or "#rrggbb", as it's said there; nil: nothing is said
--   Line: from, to: End: thing: what it holds on to, so that it goes along with that; nil: nothing. x, y: where it ends. has_arrow
--   Edit, by `is`. Things and lines are those of this board, or one that a "new thing" before has
--     "new thing": thing: in front of all others. "new line": between two things; text: nil: none
--     "new text": of a text, a shape, a group or a line. "new place": where what holds on to it goes along. "removal": of a thing with all lines that hold on to it, or of a line. What lies in a group stays
--   A Reader makes a Board of a content: read(content) -> the Board, or nil and why. new(): an empty one
--
--   board.ends(from, to) -> two points: where a straight line between the middles of two places crosses their edges, for whoever keeps that
local results = require("results")

local M = {}

--: Tools = { now_ms = Function({}, { Number }), unix_time = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}), random = Function({ Number }, { String }) }
--: extends(Tools, results.Tools)
--: Place = { x = Number, y = Number, width = Number, height = Number, turned_radians = Number }
--: Point = { x = Number, y = Number }
--: ShapeKind = OneOf("rectangle", "ellipse", "diamond")
--: TextThing = { is = "text", place = Place, color = Optional(String), text = results.Content(String), is_markdown = Boolean }
--: ShapeThing = { is = "shape", place = Place, color = Optional(String), shape = ShapeKind, text = Optional(results.Content(String)) }
--: FileThing = { is = "file", place = Place, color = Optional(String), address = results.Content(String), part = Optional(results.Content(String)) }
--: AddressThing = { is = "address", place = Place, color = Optional(String), address = results.Content(String) }
--: GroupThing = { is = "group", place = Place, color = Optional(String), text = results.Content(String) }
--: StrokeThing = { is = "stroke", place = Place, color = Optional(String), points = List(Point) }
--: PictureThing = { is = "picture", place = Place, color = Optional(String), address = Optional(results.Content(String)) }
--: UnknownThing = { is = "unknown", place = Place, color = Optional(String), what = String }
--: Thing = OneOf(TextThing, ShapeThing, FileThing, AddressThing, GroupThing, StrokeThing, PictureThing, UnknownThing)
--: End = { thing = Optional(Thing), x = Number, y = Number, has_arrow = Boolean }
--: Line = { from = End, to = End, text = Optional(results.Content(String)), color = Optional(String) }
--: NewThing = { is = "new thing", thing = Thing }
--: NewLine = { is = "new line", from = Thing, to = Thing, text = Optional(results.Content(String)) }
--: NewText = { is = "new text", thing = Optional(Thing), line = Optional(Line), text = results.Content(String) }
--: NewPlace = { is = "new place", thing = Thing, place = Place }
--: Removal = { is = "removal", thing = Optional(Thing), line = Optional(Line) }
--: Edit = OneOf(NewThing, NewLine, NewText, NewPlace, Removal)
--: Board = { format = String, content = results.Content(String), things = List(Thing), lines = List(Line), change = Function({ List(Edit), results.Told(Board) }, { results.Running }) }
--: Reader = { format = String, read = Function({ results.Content(String) }, { Optional(Board), Optional(String) }), new = Function({}, { Board }) }

function M.ends(from, to)
	--: is(from, Place); is(to, Place)
	local x, y, far_x, far_y = from.x + from.width / 2, from.y + from.height / 2, to.x + to.width / 2, to.y + to.height / 2
	local dx, dy = far_x - x, far_y - y
	local function out_of(place, sign)
		--: is(place, Place); is(sign, Number)
		local scale = 1
		if dx ~= 0 then scale = math.min(scale, place.width / 2 / math.abs(dx)) end
		if dy ~= 0 then scale = math.min(scale, place.height / 2 / math.abs(dy)) end
		return { x = place.x + place.width / 2 + sign * dx * scale, y = place.y + place.height / 2 + sign * dy * scale }
	end
	--: is_function(out_of, { Place, Number }, { Point })
	return out_of(from, 1), out_of(to, -1)
end
--: is_function(M.ends, { Place, Place }, { Point, Point })

return M
