-- An editable text and its state. Get one from ui.kept. It's drawn by ui.typing.
--
--   field.on: the text (text.edit). Call field:touched() after changing it directly
--   fields.new(options, saved, beside): beside: another field, whose text this one shows, too: what is done in one is in the other at once, and can be undone in both. Selection, scrolling, folding and colors are its own.
--     field:leave(): this one isn't shown any more
--   field:adopt(options): takes over changed, and can_change if it's set
--   field:can_change(), field:let_change(so): whether the user can edit it. If not, it can still be read, selected and copied, the caret can be moved, and
--     keys that would change the text are passed to the elements around it
--   field:color(colored): sets syntax highlighting, from a writing.colorer that was opened with the current text. The previous one is closed. nil: removes it. field.coloring: the colors known so far (writing.coloring), or nil
--   field:colored() -> a number that changes when only the colors have changed
--   field:compare(base, how, colored): shows the differences from another Version of the text, also while it's edited. how: text.difference's, exact by default. colored: the colors of the base, from a writing.colorer. nil: ends the comparison
--     field.comparison: the text.comparison, or nil
--   field:mark_changes(base, later): marks the lines that differ from this Version, also while it's edited. It's calculated in slices; until then, what was marked stays. later(f): runs f soon. nil: none
--     field.marks: the text.comparison for that, or nil
--   field:write_as(code): turns on code editing: Tab indents, new lines keep the indentation, matching brackets are highlighted, and lines can be commented out. nil: turns it off. field.code: the current value
--     field.folding: which lines are folded (text.folding); nil if it isn't code
--   field:help_with(help): from ui.field_help, for the same text: problems, suggestions and explanations. The previous one is closed. nil: none. field.help: the current one
--   field:replace(from, to, text) -> whether it could: puts the text in place of these bytes, with the caret behind it, as one step to undo: for what completes a piece of it
--   field:mark_tokens(read): read(text) -> the parts of it that are each one thing, such as a condition of a search (text.editor's Token), sorted. They're drawn as such, and
--     read again for another text; the text itself stays what is typed, pasted and kept. nil: none. field.tokens: between(from, to), or nil
--   field:shown() -> a number that changes with each edit; parts that read it are described again
--   field:ask(): requests the focus; field.asks: true until it has it
--   field:select(anchor, caret) -> whether these positions exist; if not, nothing changes. field:selection() -> anchor, caret. In bytes, also in web pages
--   field:show_caret(): scrolls it into view, with some of what is around it, although the field doesn't have the focus; as soon as the field is shown
--   field:replace_with(text): sets a new text by replacing only the differences, so that the caret keeps its place in the rest
--     field:become(version): the same with a Version, such as of a long text that was read in parts
--   field:can_step(is_forth), field:step(is_forth) -> whether that could be done: undo and redo
--   field:version() -> a snapshot of the text for comparisons (Version); fields.version(text) -> the same for another text. field:is_at(version): whether the text is equal to it. fields.text_of(version), fields.text_within(version, most): nil if it has more bytes; fields.is_same(a, b), fields.sharing(a, b): of versions, as in text.pieces. field:go_to_change(): moves the caret to the first difference
--   field:share(version): keeps its text, but no more of it than what differs from this one. Two versions made from strings share nothing
--     field:know(version): this one is in memory anyway, so what undoing brings back shares it
--   field.begins: a Top as from field:top(), of which line is to be the first visible one when it's shown for the first time. field:top() -> that of now, or nil if it isn't known
--   field:show_place(place): selects it and requests the focus. If the text there is another one by now, the nearest place with it, or else only the caret goes there
--   field.opens: set by what shows it, if editing can be begun where it can't be changed: begins it, and returns whether it has. A double click calls it, and the caret is where that was then
--   field.finds: set by what shows it, if it can be searched there: called with "find", "replace" or "line" to open the search bar for it
--   field:outlines_by(read): sets how what its text defines is found (Outline). field.outline: that, or nil
--   field:spots(marks, most) -> for each mark, its line (from 1) and its Place, without whitespace at the end and with at most this many bytes
--   field:recolored(): what is around its letters is drawn again, without scrolling to the caret
--   field:text(); field:has_lines(): whether it can have several lines
local changes = require("things.changes")
local colorers = require("writing.colorer")
local colorings = require("writing.coloring")
local comparisons = require("text.comparison")
local difference = require("text.difference")
local editors = require("text.editor")
local edits = require("text.edit")
local field_help = require("ui.field_help")
local foldings = require("text.folding")
local layouts = require("text.layout")
local line_edits = require("text.line_edits")
local long = require("text.long")
local pieces = require("text.pieces")

local M = {}

-- LONG: replacements of more bytes than this are compared line by line. MANY: how many lines are compared per step. MOST_PARTS: with more differences than this, it's a single replacement.
local LONG, MANY, MOST_PARTS = 4096, 100000, 10000
local EXACT = { ignores_space = false } --: is(EXACT, difference.How)

-- A snapshot of a text. It shares its pieces with the text where possible, so comparing them is fast. Opaque for users of this module.
--: local Version = pieces.Pieces

-- The saved state, as in text.edit.
--: Saved = { content = pieces.Pieces, anchor = Number, caret = Number, affinity = String, done = List(edits.Edit), undone = List(edits.Edit) }
-- changed(text): called after each change, but not for the initial text. text() -> the text, which is slow for long ones.
--: Options = { text = Optional(String), content = Optional(Version), password = Optional(Boolean), multiline = Optional(Boolean), can_change = Optional(Boolean), now_ms = Function({}, { Number }), changed = Optional(Function({ Function({}, { String }) }, {})) }

-- line: the marker for line comments. around: the markers for block comments (as in writing.languages). blocks: as in text.line_edits. indent: one level of indentation if the text has none yet; a tab by default.
--: Code = { line = Optional(String), around = Optional(List(String)), indent = Optional(String), blocks = Optional(line_edits.Blocks) }

-- How ui.typing shows a field.
--: Worn = { style = layouts.Wanted, editor = editors.Editor }
-- text: what was between these bytes when somebody saw it.
--: Place = { from_byte = Number, to_byte = Number, text = String }
--: Spot = { place = Place, line = Number }

-- As writing.outlines' read for the text as it is now. A field where it's nil has no list of what it defines.
--: Outline = Function({ Function({ List(colorers.Mark) }, {}) }, { Optional(Function({}, {})) })
local Field = {}
Field.__index = Field

function M.new(o, saved, beside)
	--: is(beside, Optional(Field))
	--: is(o, Options)
	--: is(saved, Optional(Saved))
	local before = nil
	--: is(before, Optional(edits.Saved))
	if saved then
		before = { content = saved.content, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, done = saved.done, undone = saved.undone }
	end
	local other = beside
	local on = other and other.on:twin() or edits.new({ text = o.text, content = o.content, password = o.password, multiline = o.multiline, can_change = o.can_change, now_ms = o.now_ms, saved = before })
	local together = other and other.together or {} --: is(together, List(Field))
	local coloring = nil
	--: is(coloring, Optional(colorings.Coloring))
	local code = nil
	--: is(code, Optional(Code))
	local comparison = nil
	--: is(comparison, Optional(comparisons.Comparison))
	local marks, stop_marking = nil, nil --: is(marks, Optional(comparisons.Comparison)); is(stop_marking, Optional(Function({}, {})))
	local folding = nil
	--: is(folding, Optional(foldings.Folding))
	local opens = nil --: is(opens, Optional(Function({}, { Boolean })))
	local worn, finds, begins = nil, nil, nil --: is(begins, Optional(long.Top)); is(worn, Optional(Worn)); is(finds, Optional(Function({ String }, {})))
	local unfollow = nil
	--: is(unfollow, Optional(Function({}, {})))
	local help = nil
	--: is(help, Optional(field_help.Help))
	local outline = nil
	--: is(outline, Optional(Outline))
	local tokens = nil --: is(tokens, Optional(editors.Tokens))
	local new = setmetatable({ on = on, together = together, outline = outline, help = help, tokens = tokens, comparison = comparison, marks = marks, stop_marking = stop_marking, code = code, folding = folding, stamp = 0, coloring = coloring, unfollow = unfollow, color_stamp = 0, changes = changes.new(), changed = o.changed, before = on.content,
		asks = false, sought = false, worn = worn, finds = finds, opens = opens, begins = begins }, Field)
	together = new.together
	if other and #together == 0 then together[1] = other end
	if other then together[#together + 1] = new end
	return new
end

function Field:leave()
	self.on:leave()
	for i, one in ipairs(self.together) do if one == self then table.remove(self.together, i) break end end
	local alone = {} --: is(alone, List(Field))
	self.together = alone
end

-- nil for a password, which must never be exposed.
function Field:out()
	local saved = self.on:out()
	return saved and { content = saved.content, anchor = saved.anchor, caret = saved.caret, affinity = saved.affinity, done = saved.done, undone = saved.undone } or nil
end
--: is_function(Field.out, { Field }, { Optional(Saved) })

function Field:top()
	local parts = self.worn and self.worn.editor.parts
	if parts then return parts:top() end
	return self.begins
end
--: is_function(Field.top, { Field }, { Optional(long.Top) })

function Field:text() return self.on:text() end
-- In bytes.
function Field:size() return self.on.content.bytes end
function Field:has_lines() return self.on.multiline end

local function is_middle(text, at)
	--: is(text, String)
	--: is(at, Number)
	local byte = text:byte(at + 1)
	return byte ~= nil and byte >= 128 and byte < 192
end

function Field:select(anchor, caret)
	--: is(anchor, Number); is(caret, Number)
	local on = self.on
	for _, at in ipairs({ anchor, caret }) do if at < 0 or at > on:length() or at % 1 ~= 0 or is_middle(on:between(at, at + 1), 0) then return false end end
	self.on:select(anchor, caret)
	return true
end
--: is_function(Field.select, { Field, Number, Number }, { Boolean })

function Field:show_caret()
	local worn = self.worn
	if worn then worn.editor.wants_sight = true else self.sought = true end
	self:touched()
end
--: is_function(Field.show_caret, { Field }, {})

function Field:selection() return self.on.anchor, self.on.caret end
--: is_function(Field.selection, { Field }, { Number, Number })

-- What differs within a long part: whoever has changed two lines far from each other hasn't changed all between them, which would be kept for undoing and written down. nil: it's no less.
local function by_lines(from, old, new)
	--: is(from, Number); is(old, String); is(new, String)
	local work = difference.new(pieces.of(old), pieces.of(new), EXACT)
	while not work:step(MANY) do end
	if #work.regions > MOST_PARTS then return nil end
	local out = {} --: is(out, List(edits.Part))
	for i, one in ipairs(work.regions) do out[i] = { pos = from + one.from_before, removed = old:sub(one.from_before + 1, one.to_before), inserted = new:sub(one.from_after + 1, one.to_after) } end
	return out
end
--: is_function(by_lines, { Number, String, String }, { Optional(List(edits.Part)) })

-- What is selected, for the clipboard; cut: it's removed from the text if it can be changed.
function Field:lift(cut)
	--: is(cut, Boolean)
	local on = self.on
	local text = on:selected_text()
	if text and cut and on.can_change then
		on:put({ "" }, "delete")
		self:touched()
	end
	return text
end
--: is_function(Field.lift, { Field, Boolean }, { Optional(String) })

function Field:replace_with(text)
	--: is(text, String)
	self:become(pieces.of(text))
end

function Field:become(version)
	--: is(version, Version)
	local on = self.on
	local from, to, other_to = pieces.changed(on.content, version)
	if from == to and from == other_to then return end
	local removed, inserted = on:between(from, to), pieces.between(version, from, other_to)
	local parts = #removed > LONG and #inserted > LONG and by_lines(from, removed, inserted) or { { pos = from, removed = removed, inserted = inserted } }
	--: is(parts, List(edits.Part))
	local function moved(at)
		--: is(at, Number)
		local by = 0
		for _, one in ipairs(parts) do
			if at <= one.pos then break end
			if at < one.pos + #one.removed then return one.pos + by end
			by = by + #one.inserted - #one.removed
		end
		return at + by
	end
	local after = { anchor = moved(on.anchor), caret = moved(on.caret) } --: is(after, edits.Selection)
	on:change(parts, "set", { after })
	self:touched()
end

function Field:can_step(is_forth)
	--: is(is_forth, Boolean)
	self.changes:read("")
	return #(is_forth and self.on.undone or self.on.done) > 0
end

function Field:step(is_forth)
	--: is(is_forth, Boolean)
	local before = is_forth and #self.on.undone or #self.on.done
	if is_forth then self.on:redo() else self.on:undo() end
	self:touched()
	return (is_forth and #self.on.undone or #self.on.done) < before
end
--: is_function(Field.step, { Field, Boolean }, { Boolean })

function Field:adopt(o)
	--: is(o, Options)
	self.changed = o.changed
	if o.can_change ~= nil then self:let_change(o.can_change) end
end

function Field:can_change()
	self.changes:read("")
	return self.on.can_change
end

function Field:let_change(so)
	--: is(so, Boolean)
	local on, help, worn = self.on, self.help, self.worn
	if on.can_change == so then return end
	if not so then
		if help then help:close_popup() end
		if worn then worn.editor:drop_preedit() end
	end
	on:let_change(so)
	if so and help then help:edits() end
	-- While it was read, no caret was seen, and scrolling didn't move it.
	local parts = worn and worn.editor.parts
	if so and parts and #parts.seen.pars > 0 then
		local at = parts:top().at
		if on.caret < at or not parts:is_seen(on.caret) then on:select(at, at) end
	end
	-- Not `touched`, which would scroll to the caret.
	self:recolored()
end

function Field:compare(base, how, colored)
	--: is(base, Optional(Version)); is(how, Optional(difference.How)); is(colored, Optional(colorers.Colored))
	local before = self.comparison
	if before then before:close() end
	local new = base and comparisons.new(self.on, base, how or { ignores_space = false }, function() self:touched() end) or nil
	self.comparison = new
	if new and colored then
		new.coloring = colorings.new(colored, function()
			self.color_stamp = self.color_stamp + 1
			self.changes:wrote("")
		end)
	end
	self:touched()
end

function Field:mark_changes(base, later)
	--: is(base, Optional(Version)); is(later, Function({ Function({}, {}) }, {}))
	local before, stop = self.marks, self.stop_marking
	if stop then stop() end
	self.stop_marking = nil
	if base then
		self.stop_marking = comparisons.slowly(self.on, base, EXACT, function() end, later, function(own)
			local old = self.marks
			if old then old:close() end
			self.marks, self.stop_marking = own, nil
			self:recolored()
			-- Edited in a large changed part, such as of a file that was written anew.
			local function look()
				if self.marks == own and own.is_rough and not self.stop_marking then self:mark_changes(base, later) end
			end
			local unfollow = self.on:follow(function() if own.is_rough and not self.stop_marking then later(look) end end)
			own.closed = unfollow
			if own.is_rough then later(look) end
		end)
	elseif before then
		before:close()
		self.marks = nil
		self:recolored()
	end
end

function M.version(text)
	--: is(text, String)
	return pieces.of(text)
end
--: is_function(M.version, { String }, { Version })
function M.text_within(version, most)
	--: is(version, Version); is(most, Number)
	return version.bytes <= most and pieces.whole(version) or nil
end
--: is_function(M.text_within, { Version, Number }, { Optional(String) })
M.text_of, M.is_same, M.sharing = pieces.whole, pieces.is_equal, pieces.sharing
function Field:outlines_by(read)
	--: is(read, Outline)
	self.outline = read
end

function Field:version() return self.on.content end
--: is_function(Field.version, { Field }, { Version })
function Field:is_at(version)
	--: is(version, Version)
	return pieces.is_equal(self.on.content, version)
end
--: is_function(Field.is_at, { Field, Version }, { Boolean })

function Field:share(version)
	--: is(version, Version)
	local shared = pieces.sharing(self.on.content, version)
	self.on:hold(shared)
	self.before = shared
	for _, one in ipairs(self.together) do one.before = shared end
	self:know(version)
end

function Field:know(version)
	--: is(version, Version)
	self.on:know(version)
end

function Field:go_to_change()
	local comparison = self.comparison
	local first = comparison and comparison.regions[1]
	if not first then return end
	self.on:select(first.from_after, first.from_after)
	self:touched()
end

function Field:spots(marks, most)
	--: is(marks, List(colorers.Mark)); is(most, Number)
	local content, out = self.on.content, {} --: is(out, List(Spot))
	for i, one in ipairs(marks) do
		local text = pieces.between(content, one.from_byte, math.min(one.to_byte, one.from_byte + most)):gsub("%s+$", "")
		local place = { from_byte = one.from_byte, to_byte = one.from_byte + #text, text = text } --: is(place, Place)
		out[i] = { place = place, line = (pieces.before(content, one.from_byte, pieces.lines)[1] or 0) + 1 }
	end
	return out
end
--: is_function(Field.spots, { Field, List(colorers.Mark), Number }, { List(Spot) })

function Field:show_place(place)
	--: is(place, Place)
	local on, from, to = self.on, place.from_byte, place.to_byte
	if pieces.between(on.content, from, to) ~= place.text then
		local text = on:text()
		local after, before = text:find(place.text, math.min(from, #text) + 1, true), nil --: is(before, Optional(Number))
		local at = text:find(place.text, 1, true)
		while at and at <= from do
			before = at
			at = text:find(place.text, at + 1, true)
		end
		local nearest = before and (not after or from + 1 - before <= after - from - 1) and before or after
		-- The place can also be in the middle of a character now.
		from = nearest and nearest - 1 or math.min(from, #text)
		while from > 0 and is_middle(text, from) do from = from - 1 end
		to = nearest and from + #place.text or from
	end
	on:select(from, to)
	self:ask()
end

function Field:write_as(code)
	--: is(code, Optional(Code))
	self.code = code
	local folding = self.folding
	if code and not folding then
		self.folding = foldings.new(self.on, function() self:touched() end)
	elseif folding and not code then
		folding:close()
		self.folding = nil
	end
	self:touched()
end

function Field:replace(from, to, text)
	--: is(from, Number); is(to, Number); is(text, String)
	local on = self.on
	if not on.can_change or from < 0 or to < from or to > on:length() then return false end
	local after = { anchor = from + #text, caret = from + #text } --: is(after, edits.Selection)
	on:change({ { pos = from, removed = on:between(from, to), inserted = text } }, "completion", { after })
	self:touched()
	return true
end
--: is_function(Field.replace, { Field, Number, Number, String }, { Boolean })

function Field:mark_tokens(read)
	--: is(read, Optional(Function({ String }, { List(editors.Token) })))
	local content, known = nil, {} --: is(content, Optional(Version)); is(known, List(editors.Token))
	local tokens = nil --: is(tokens, Optional(editors.Tokens))
	if read then
		tokens = { between = function(from, to)
			local now = self.on.content
			if now ~= content then content, known = now, read(self.on:text()) end
			local out = {} --: is(out, List(editors.Token))
			for _, one in ipairs(known) do if one.from <= to and one.to >= from then out[#out + 1] = one end end
			return out
		end }
	end
	self.tokens = tokens
	self:recolored()
end

function Field:help_with(help)
	--: is(help, Optional(field_help.Help))
	local before = self.help
	if before then before:close() end
	self.help = help
	self:touched()
end

local function touched(self)
	--: is(self, Field)
	self.stamp = self.stamp + 1
	self.changes:wrote("")
	local help = self.help
	if help then help:touched() end
	local content, changed = self.on.content, self.changed
	if content ~= self.before then
		local is_other = not pieces.is_equal(content, self.before)
		self.before = content
		if is_other and changed then changed(function() return self.on:text() end) end
	end
end
--: is_function(touched, { Field }, {})

function Field:touched()
	touched(self)
	local others = {} --: is(others, List(Field))
	for _, one in ipairs(self.together) do if one ~= self and one.on.content ~= one.before then others[#others + 1] = one end end
	for _, one in ipairs(others) do touched(one) end
end

function Field:color(colored)
	--: is(colored, Optional(colorers.Colored))
	local before = self.coloring
	if before then before:close() end
	local unfollow = self.unfollow
	if unfollow then unfollow() end
	self.coloring, self.unfollow = nil, nil
	local function told()
		self.color_stamp = self.color_stamp + 1
		self.changes:wrote("")
	end
	if colored then
		local own = colorings.new(colored, told)
		self.coloring = own
		self.unfollow = self.on:follow(function(from, to, text) own:replaced(from, to, text) end)
	end
	told()
end

function Field:colored()
	self.changes:read("")
	return self.color_stamp
end

-- What is around its letters is drawn again, without scrolling to the caret.
function Field:recolored()
	self.color_stamp = self.color_stamp + 1
	self.changes:wrote("")
end

function Field:shown()
	self.changes:read("")
	return self.stamp
end

function Field:ask()
	self.asks = true
	self:touched()
end

M.Field = Field

return M
