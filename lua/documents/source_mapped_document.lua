-- Documents that know where each part of them comes from, so that a change stays as small as it is. For impls of documents.document whose format is text, or has
-- parts that are, such as the XML in a docx. Those say how a format is read and written; what they have in common is here.
--
--   source.document(tools, format, language, held) -> a Document. held: a Held
--   Held: content: the bytes of the document; parts: the texts in it, one for most formats; reading: what language.read(parts) gave; pack(parts, changed, told): the
--     bytes with these parts in it, of which changed[number] are others than before. finish(Document, Reading): may add what only this format can
--   Reading: blocks, title, author_names, and where they come from:
--     texts[block]: a TextPlace, for each block with a text. pieces: in the order of the text. is_exact: its bytes are those of the source, one by one; else it stands
--       for all of that, as "&" does for "&amp;". run: what the format has to know of what is around it. empty_at: where a text goes if there's none
--       kind: whatever the format has to know to write something there. before: what each of its lines begins with, such as "> "
--     marks[mark]: a MarkPlace: from its beginning to its end, and what is inside. nil if it can't be taken away
--     blocks_at[block]: a BlockPlace: all of it, with what separates it. nil if it can't be removed, or nothing added after it. before: for the format
--     ids[part]: where in it is what a link can lead to, by its name
--     goes_with[mark]: what is also gone if it's taken away, such as the text of a note
--     begin_at: where blocks go that are to be the first
--   Language: how the format is written. Each gives nil and why if it can't
--     read(parts). escape(text, place, piece): a text as it's written there. fresh(text, place): the same where no text was
--     mark(parts, block, place, mark): the Edits that put it there. unmark(parts, block, place, mark, has_text_kept): that take it away, with or without the text
--     blocks(blocks, at): new blocks, with what separates them from others. at: nil at the beginning
--     suggest(parts, block, place, new_text, suggestion): or nil if the format has no suggestions. mend(parts, edits): the Edits, with what they need besides. kind: of the text that
--       an Edit is in, if it writes a new one there
--
--   What is changed is read again, and only told if it says what it should.
--
-- For Languages:
--   source.texts(part) -> a Builder: add(text, from_source, to_source, is_exact, run), mark(mark, from_source, inner_from, inner_to, to_source), length(), pieces, text(), marks, place(), trim(sign): a last " " or "\n" isn't there
--   source.looks(builder) -> looks_now(looks): what is added from now on has these looks, of documents.LookOf and "code", and no others. looks_now({}) at the end
--   source.covered(place, from_byte, to_byte) -> what of the source a part of a text comes from, as Pieces
--   source.around(parts, block, place, mark, opening, closing): Edits that put these around a part of a text, or nil and why if it's only a part of what another mark is on
--   source.instead(...): the same, but written there instead of the text
--   source.unwrapped(parts, block, place, mark, has_text_kept): Edits
--   source.leads_to(reading, place_of) -> a Document's leads_to. place_of(part, address): the part that this address leads to, seen from this one, and the name of a place in it, or nil: its beginning; nil: neither
--   source.place_here: a place_of for links that begin with "#", to the same part
--   source.where(place, at_byte) -> the part, a place in the source and the Piece that a text that is put there belongs to, or nil
local documents = require("documents.document")
local percent = require("web.percent_encoding")
local results = require("results")

local M = {}

--: local Block = documents.Block
--: local TextBlock = documents.TextBlock
--: local Mark = documents.Mark
--: local Document = documents.Document
--: Piece = { from_byte = Number, to_byte = Number, part = Number, source_start_byte = Number, source_end_byte = Number, is_exact = Boolean, run = String }
--: MarkPlace = { part = Number, source_start_byte = Number, inner_from = Number, inner_to = Number, source_end_byte = Number }
--: TextPlace = { source_segments = List(Piece), part = Number, empty_at = Optional(Number), syntax_context = String, before = String }
--: BlockPlace = { part = Number, source_start_byte = Number, source_end_byte = Number, line_prefix = String }
--: Edit = { part_index = Number, source_start_byte = Number, source_end_byte = Number, text = String, kind = Optional(String) }
--: ParsedDocument = { blocks = List(Block), title = Optional(String), author_names = List(String), texts = Map(TextBlock, TextPlace), marks = Map(Mark, MarkPlace), blocks_at = Map(Block, BlockPlace), begin_at = Optional(BlockPlace), goes_with = Map(Mark, List(MarkPlace)), ids = Map(Number, Map(String, Number)) }
--: Pack = Function({ List(String), Set(Number), results.ResultCallback(String) }, { results.Operation })
--: Language = { read = Function({ List(String) }, { Optional(ParsedDocument), Optional(String) }), escape = Function({ String, TextPlace, Piece }, { Optional(String), Optional(String) }), fresh = Function({ String, TextPlace }, { Optional(String), Optional(String) }), mark = Function({ List(String), TextBlock, TextPlace, Mark, ParsedDocument }, { Optional(List(Edit)), Optional(String) }), unmark = Function({ List(String), TextBlock, TextPlace, Mark, ParsedDocument, Boolean }, { Optional(List(Edit)), Optional(String) }), blocks = Function({ List(Block), Optional(BlockPlace) }, { Optional(String), Optional(String) }), suggest = Optional(Function({ List(String), TextBlock, TextPlace, documents.NewText, documents.Suggestion }, { Optional(List(Edit)), Optional(String) })), mend = Function({ List(String), List(Edit) }, { List(Edit) }) }
--: Held = { content = String, part_texts = List(String), parsed_document = ParsedDocument, pack = Pack, finish = Function({ Document, ParsedDocument }, {}), is_text = Boolean }
--: Builder = { add = Function({ String, Number, Number, Boolean, String }, {}), mark = Function({ Mark, Number, Number, Number, Number }, {}), length = Function({}, { Number }), text = Function({}, { String }), marks = List(Mark), pieces = List(Piece), place = Function({ String, Optional(Number), String }, { TextPlace }), trim = Function({ String }, {}) }

function M.create_parsed_document()
	--: returns(ParsedDocument)
	return { blocks = {}, title = nil, author_names = {}, texts = {}, marks = {}, blocks_at = {}, begin_at = nil, goes_with = {}, ids = {} }
end

function M.texts(part, places)
	--: is(part, Number); is(places, Map(Mark, MarkPlace))
	--: returns(Builder)
	local texts, pieces, marks, length = {}, {}, {}, 0
	--: is(texts, List(String)); is(pieces, List(Piece)); is(marks, List(Mark))
	return { pieces = pieces, marks = marks, length = function() return length end, text = function() return table.concat(texts) end, add = function(text, from_source, to_source, is_exact, run)
		--: is(text, String)
		if text == "" then return end
		local last = pieces[#pieces]
		if last and last.is_exact and is_exact and last.source_end_byte == from_source and last.run == run then
			last.source_end_byte, last.to_byte = to_source, last.to_byte + #text
			texts[#texts] = (texts[#texts] or "") .. text
		else
			pieces[#pieces + 1] = { from_byte = length, to_byte = length + #text, part = part, source_start_byte = from_source, source_end_byte = to_source, is_exact = is_exact, run = run }
			texts[#texts + 1] = text
		end
		length = length + #text
	end, mark = function(mark, from_source, inner_from, inner_to, to_source)
		marks[#marks + 1] = mark
		places[mark] = { part = part, source_start_byte = from_source, inner_from = inner_from, inner_to = inner_to, source_end_byte = to_source }
	end, trim = function(sign)
		--: is(sign, String)
		local last = pieces[#pieces]
		if not last or texts[#texts] ~= sign or last.is_exact then
			if not last or not last.is_exact or (texts[#texts] or ""):sub(-1) ~= sign then return end
			texts[#texts] = (texts[#texts] or ""):sub(1, -2)
			last.to_byte, last.source_end_byte, length = last.to_byte - 1, last.source_end_byte - 1, length - 1
			if last.to_byte == last.from_byte then
				table.remove(pieces)
				table.remove(texts)
			end
		else
			table.remove(pieces)
			table.remove(texts)
			length = length - 1
		end
		for _, mark in ipairs(marks) do
			if mark.to_byte > length then mark.to_byte = length end
			if mark.from_byte > length then mark.from_byte = length end
		end
	end, place = function(kind, empty_at, before) return { source_segments = pieces, part = part, empty_at = empty_at, syntax_context = kind, before = before } end }
end

local LOOKS = { "emphasized", "strong", "struck", "underlined", "raised", "lowered", "highlighted" } --: is(LOOKS, List(documents.LookOf))
function M.create_style_tracker(own)
	--: is(own, Builder)
	--: returns(Function({ Set(String) }, {}))
	-- Since where each of them is on.
	local active = {} --: is(active, Map(String, Number))
	local function looks_now(looks)
		--: is(looks, Set(String))
		--: returns()
		for _, look in ipairs(LOOKS) do
			local from_byte = active[look]
			if from_byte and not looks[look] then
				active[look] = nil
				if own.length() > from_byte then own.marks[#own.marks + 1] = { discriminator = "look", from_byte = from_byte, to_byte = own.length(), text_style = look } end
			end
		end
		local code = active.code
		if code and not looks.code then
			active.code = nil
			if own.length() > code then own.marks[#own.marks + 1] = { discriminator = "code", from_byte = code, to_byte = own.length() } end
		end
		for one in pairs(looks) do active[one] = active[one] or own.length() end
	end
	return looks_now
end

function M.covered(place, from_byte, to_byte)
	--: is(place, TextPlace); is(from_byte, Number); is(to_byte, Number)
	--: returns(List(Piece))
	local all = {}
	--: is(all, List(Piece))
	for _, piece in ipairs(place.source_segments) do
		local from, to = math.max(from_byte, piece.from_byte), math.min(to_byte, piece.to_byte)
		if from < to then
			local is_exact = piece.is_exact
			all[#all + 1] = { from_byte = from, to_byte = to, part = piece.part, is_exact = is_exact, run = piece.run, source_start_byte = is_exact and piece.source_start_byte + from - piece.from_byte or piece.source_start_byte,
				source_end_byte = is_exact and piece.source_start_byte + to - piece.from_byte or piece.source_end_byte }
		end
	end
	return all
end

function M.find_source_position(place, at_byte)
	--: is(place, TextPlace); is(at_byte, Number)
	--: returns(Optional(Number), Optional(Piece))
	local found = nil
	--: is(found, Optional(Piece))
	for _, piece in ipairs(place.source_segments) do
		if not found and piece.from_byte <= at_byte and at_byte <= piece.to_byte then found = piece end
	end
	if not found then return nil, nil end
	if at_byte == found.to_byte then return found.source_end_byte, found end
	if at_byte == found.from_byte then return found.source_start_byte, found end
	if not found.is_exact then return nil, nil end
	return found.source_start_byte + at_byte - found.from_byte, found
end

function M.create_wrapping_edits(_, block, place, mark, reading, opening, closing)
	--: is(block, TextBlock); is(place, TextPlace); is(mark, Mark); is(reading, ParsedDocument); is(opening, String); is(closing, String)
	--: is(_, List(String))
	--: returns(Optional(List(Edit)), Optional(String))
	local from_byte, to_byte = mark.from_byte, mark.to_byte
	if from_byte == to_byte then
		local at, piece = M.find_source_position(place, from_byte)
		at = at or place.empty_at
		if not at then return nil, "nothing can be inserted there" end
		return { { part_index = piece and piece.part or place.part, source_start_byte = at, source_end_byte = at, text = opening .. closing } }, nil
	end
	local pieces = M.covered(place, from_byte, to_byte)
	local first, last = pieces[1], pieces[#pieces]
	if not first or not last then return nil, "there is no text" end
	local from, to = first.source_start_byte, last.source_end_byte
	-- What is on all or a part of it stays in it whole.
	for _, other in ipairs(block.marks) do
		local at = reading.marks[other]
		if at and other.from_byte < other.to_byte then
			local is_inside, is_outside = other.from_byte >= from_byte and other.to_byte <= to_byte, other.from_byte <= from_byte and other.to_byte >= to_byte
			if is_inside then from, to = math.min(from, at.source_start_byte), math.max(to, at.source_end_byte)
			elseif not is_outside and other.from_byte < to_byte and other.to_byte > from_byte then return nil, "it would begin or end in the middle of something else that is marked" end
		end
	end
	return { { part_index = first.part, source_start_byte = from, source_end_byte = from, text = opening }, { part_index = first.part, source_start_byte = to, source_end_byte = to, text = closing } }, nil
end

function M.instead(parts, block, place, mark, reading, text)
	--: is(text, String)
	--: is(parts, List(String)); is(block, TextBlock); is(place, TextPlace); is(mark, Mark); is(reading, ParsedDocument)
	--: returns(Optional(List(Edit)), Optional(String))
	if mark.from_byte == mark.to_byte then return M.create_wrapping_edits(parts, block, place, mark, reading, text, "") end
	local edits, why = M.create_wrapping_edits(parts, block, place, mark, reading, "", "")
	local first, last = edits and edits[1], edits and edits[2]
	if not first or not last then return nil, why end
	return { { part_index = first.part_index, source_start_byte = first.source_start_byte, source_end_byte = last.source_end_byte, text = text } }, nil
end

function M.unwrapped(_, _, _, mark, reading, has_text_kept)
	--: is(mark, Mark); is(reading, ParsedDocument); is(has_text_kept, Boolean)
	--: is(_, List(String)); is(_, TextBlock); is(_, TextPlace)
	--: returns(Optional(List(Edit)), Optional(String))
	local at = reading.marks[mark]
	if not at then return nil, "it can't be taken away here" end
	local edits = {}
	--: is(edits, List(Edit))
	if not has_text_kept then edits[1] = { part_index = at.part, source_start_byte = at.source_start_byte, source_end_byte = at.source_end_byte, text = "" }
	else edits[1], edits[2] = { part_index = at.part, source_start_byte = at.source_start_byte, source_end_byte = at.inner_from, text = "" }, { part_index = at.part, source_start_byte = at.inner_to, source_end_byte = at.source_end_byte, text = "" } end
	for _, one in ipairs(reading.goes_with[mark] or {}) do edits[#edits + 1] = { part_index = one.part, source_start_byte = one.source_start_byte, source_end_byte = one.source_end_byte, text = "" } end
	return edits, nil
end

-- What both texts begin and end with doesn't change, in whole letters.
local function same_ends(old, new)
	--: is(old, String); is(new, String)
	--: returns(Number, Number)
	local most, first = math.min(#old, #new), 0
	while first < most and old:byte(first + 1) == new:byte(first + 1) do first = first + 1 end
	local function is_inside(text, at)
		--: is(text, String); is(at, Number)
		--: returns(Boolean)
		local byte = text:byte(at) or 0
		return byte >= 128 and byte < 192
	end
	while first > 0 and (is_inside(old, first + 1) or is_inside(new, first + 1)) do first = first - 1 end
	local last = 0
	while last < most - first and old:byte(#old - last) == new:byte(#new - last) do last = last + 1 end
	while last > 0 and (is_inside(old, #old - last + 1) or is_inside(new, #new - last + 1)) do last = last - 1 end
	return first, last
end

local function new_text(language, reading, block, place, change, losses)
	--: is(language, Language); is(reading, ParsedDocument); is(block, TextBlock); is(place, TextPlace); is(change, documents.NewText); is(losses, List(results.DataLoss))
	--: returns(Optional(List(Edit)), Optional(String))
	local old = block.text:sub(change.from_byte + 1, change.to_byte)
	local first, last = same_ends(old, change.text)
	local from_byte, to_byte, text = change.from_byte + first, change.to_byte - last, change.text:sub(first + 1, #change.text - last)
	local edits = {}
	--: is(edits, List(Edit))
	if from_byte == to_byte then
		if text == "" then return edits, nil end
		local at, piece = M.find_source_position(place, from_byte)
		if at and piece then
			local written, why = language.escape(text, place, piece)
			if not written then return nil, why end
			edits[1] = { part_index = piece.part, source_start_byte = at, source_end_byte = at, text = written, kind = place.syntax_context }
			return edits, nil
		end
		local empty_at = place.empty_at
		if not empty_at or #place.source_segments > 0 then return nil, "no text can be put there" end
		local written, why = language.fresh(text, place)
		if not written then return nil, why end
		edits[1] = { part_index = place.part, source_start_byte = empty_at, source_end_byte = empty_at, text = written, kind = place.syntax_context }
		return edits, nil
	end
	local is_first = true
	for _, piece in ipairs(place.source_segments) do
		local from, to = math.max(from_byte, piece.from_byte), math.min(to_byte, piece.to_byte)
		if from < to then
			local left, right = "", ""
			local from_source, to_source = piece.source_start_byte, piece.source_end_byte
			if piece.is_exact then from_source, to_source = piece.source_start_byte + from - piece.from_byte, piece.source_start_byte + to - piece.from_byte
			else left, right = block.text:sub(piece.from_byte + 1, from), block.text:sub(to + 1, piece.to_byte) end
			local written, why = language.escape(left .. (is_first and text or "") .. right, place, piece)
			if not written then return nil, why end
			edits[#edits + 1] = { part_index = piece.part, source_start_byte = from_source, source_end_byte = to_source, text = written, kind = place.syntax_context }
			is_first = false
		end
	end
	for _, mark in ipairs(block.marks) do
		local is_whole = mark.from_byte >= from_byte and mark.to_byte <= to_byte and mark.from_byte < mark.to_byte
		local is_plain = mark.discriminator == "look" or mark.discriminator == "code" or mark.discriminator == "link"
		if is_plain and is_whole and (mark.from_byte > from_byte or text == "") then
			local at = reading.marks[mark]
			if at then
				edits[#edits + 1] = { part_index = at.part, source_start_byte = at.source_start_byte, source_end_byte = at.inner_from, text = "" }
				edits[#edits + 1] = { part_index = at.part, source_start_byte = at.inner_to, source_end_byte = at.source_end_byte, text = "" }
			end
			if text ~= "" then losses[#losses + 1] = { lost_item_description = mark.discriminator == "look" and "that something is " .. mark.text_style or "the " .. mark.discriminator, identifying_content = block.text:sub(mark.from_byte + 1, mark.to_byte), reason = "the new text looks like the first letter that it replaced" } end
		end
	end
	return edits, nil
end

function M.apply(parts, edits)
	--: is(parts, List(String)); is(edits, List(Edit))
	--: returns(Optional(List(String)), Optional(String), Optional(Set(Number)))
	local changed, by_part, order = {}, {}, {}
	--: is(changed, Set(Number)); is(by_part, Map(Number, List(Edit))); is(order, Map(Edit, Number))
	for i, edit in ipairs(edits) do
		order[edit] = i
		local own = by_part[edit.part_index] or {}
		own[#own + 1] = edit
		by_part[edit.part_index] = own
	end
	local all = {}
	--: is(all, List(String))
	for number, text in ipairs(parts) do
		local own = by_part[number]
		if own then
			table.sort(own, function(a, b)
				if a.source_start_byte ~= b.source_start_byte then return a.source_start_byte < b.source_start_byte end
				if a.source_end_byte ~= b.source_end_byte then return a.source_end_byte < b.source_end_byte end
				return (order[a] or 0) < (order[b] or 0)
			end)
			local out, at = {}, 0
			--: is(out, List(String))
			for _, edit in ipairs(own) do
				if edit.source_start_byte < at then return nil, "two of these edits overlap" end
				out[#out + 1] = text:sub(at + 1, edit.source_start_byte)
				out[#out + 1] = edit.text
				at = edit.source_end_byte
			end
			out[#out + 1] = text:sub(at + 1)
			all[number] = table.concat(out)
			if all[number] ~= text then changed[number] = true end
		else all[number] = text end
	end
	return all, nil, changed
end

-- What a block with a text says, to compare it with what is read.
--: Said = { discriminator = String, text = String, marks = Optional(Number), block = Optional(TextBlock) }
local function kind_of(block)
	--: is(block, TextBlock)
	--: returns(String)
	if block.discriminator == "heading" then return "heading " .. block.level end
	return block.discriminator
end
local function said(block)
	--: is(block, TextBlock)
	--: returns(Said)
	return { discriminator = kind_of(block), text = block.text, marks = #block.marks, block = nil }
end

-- What a change makes of the text of one block.
--: Turned = { from_byte = Number, to_byte = Number, text = String }

-- Why isn't said in the words of the text, as reasons are for everyone to see.
local function difference(expected, reading)
	--: is(expected, List(Said)); is(reading, ParsedDocument)
	--: returns(Optional(String))
	local texts, at = documents.texts(reading.blocks), 1
	for i, one in ipairs(expected) do
		local own = texts[at]
		-- Where no text is left, some formats have nothing at all, as an empty cell has no paragraph.
		if one.text == "" and (not own or own.text ~= "") then continue end
		at = at + 1
		if not own then return ("text %d would be gone"):format(i) end
		if own.text ~= one.text then return ("text %d would say something else"):format(i) end
		if kind_of(own) ~= one.discriminator then return ("text %d would be a %s instead of a %s"):format(i, kind_of(own), one.discriminator) end
		if one.marks and one.marks ~= #own.marks then return ("text %d would look different"):format(i) end
	end
	local more = texts[at]
	if more then return "there would be another text" end
	return nil
end

local function same_mark(a, b)
	--: is(a, Mark); is(b, Mark)
	--: returns(Boolean)
	if a.discriminator ~= b.discriminator then return false end
	if a.discriminator == "look" and b.discriminator == "look" then return a.text_style == b.text_style else return true end
end

function M.document(tools, format, language, held)
	--: is(tools, results.EventLoop); is(format, documents.Format); is(language, Language); is(held, Held)
	--: returns(Document)
	local reading, parts = held.parsed_document, held.part_texts
	local foreign = "this isn't a part of this document, or of how it was before"

	-- Edits, what the texts say then, and what is lost; or why not.
	--: Plan = { edits = List(Edit), expected = List(Said), marked = List(documents.Marking), unmarked = List(documents.Unmarking) }
	local function plan_of(changes, suggestion, losses)
		--: is(changes, List(documents.Change)); is(suggestion, Optional(documents.Suggestion)); is(losses, List(results.DataLoss))
		--: returns(Optional(Plan), Optional(String))
		local edits, turned, is_marked, gone, added, marked, extra = {}, {}, {}, {}, {}, {}, {}
		--: is(edits, List(Edit)); is(turned, Map(TextBlock, List(Turned))); is(is_marked, Set(TextBlock)); is(gone, Set(TextBlock)); is(added, Map(Block, List(TextBlock))); is(marked, List(documents.Marking))
		--: is(extra, Map(TextBlock, List(TextBlock)))
		local at_first, unmarked = {}, {}
		--: is(unmarked, List(documents.Unmarking))
		--: is(at_first, List(TextBlock))
		local function take(own, why)
			--: is(own, Optional(List(Edit))); is(why, Optional(String))
			--: returns(Optional(String))
			if not own then return why or "it can't be done" end
			for _, one in ipairs(own) do edits[#edits + 1] = one end
			return nil
		end
		local function turn(block, from_byte, to_byte, text)
			--: is(block, TextBlock); is(from_byte, Number); is(to_byte, Number); is(text, String)
			--: returns()
			local own = turned[block] or {}
			own[#own + 1] = { from_byte = from_byte, to_byte = to_byte, text = text }
			turned[block], is_marked[block] = own, true
		end
		local function has(block, mark)
			--: is(block, TextBlock); is(mark, Mark)
			--: returns(Boolean)
			for _, one in ipairs(block.marks) do if one == mark then return true end end
			return false
		end
		local function one_change(change)
			--: is(change, documents.Change)
			--: returns(Optional(String))
			if change.discriminator == "new text" then
				local block = change.block
				local place, problem = reading.texts[block], documents.problem_of_span(block, change.from_byte, change.to_byte)
				if not place then return foreign end
				if problem then return problem end
				local suggest = language.suggest
				if suggestion and suggest then
					local why = take(suggest(parts, block, place, change, suggestion))
					turn(block, change.to_byte, change.to_byte, change.text)
					return why
				end
				local why = take(new_text(language, reading, block, place, change, losses))
				turn(block, change.from_byte, change.to_byte, change.text)
				return why
			elseif change.discriminator == "marking" then
				local block, mark = change.block, change.mark
				local place, problem = reading.texts[block], documents.problem_of_span(block, mark.from_byte, mark.to_byte)
				if not place then return foreign end
				if problem then return problem end
				is_marked[block] = true
				marked[#marked + 1] = change
				local noted = documents.noted(mark)
				if #noted > 0 then extra[block] = noted end
				return take(language.mark(parts, block, place, mark, reading))
			elseif change.discriminator == "removal" then
				local at = reading.blocks_at[change.block]
				if not at then return "this block isn't in this document, or it can't be taken out of what it's in" end
				for _, one in ipairs(documents.texts({ change.block })) do gone[one] = true end
				return take({ { part_index = at.part, source_start_byte = at.source_start_byte, source_end_byte = at.source_end_byte, text = "" } }, nil)
			elseif change.discriminator == "addition" then
				local after = change.after
				local at = reading.begin_at
				if after then at = reading.blocks_at[after] end
				if not at then return after and "nothing can be inserted after this block, or it isn't in this document" or "nothing can be inserted at the beginning" end
				local written, why = language.blocks(change.blocks, after and at or nil)
				if not written then return why or "" end
				if after then added[after] = documents.texts(change.blocks) else at_first = documents.texts(change.blocks) end
				return take({ { part_index = at.part, source_start_byte = at.source_end_byte, source_end_byte = at.source_end_byte, text = written } }, nil)
			else
				local block, mark = change.block, change.mark
				local place = reading.texts[block]
				if not place or not has(block, mark) then return foreign end
				is_marked[block] = true
				if change.discriminator == "unmarking" then
					unmarked[#unmarked + 1] = change
					for _, one in ipairs(documents.noted(mark)) do gone[one] = true end
					return take(language.unmark(parts, block, place, mark, reading, true))
				end
				if mark.discriminator ~= "insertion" and mark.discriminator ~= "deletion" then return "only an insertion or a deletion can be accepted or rejected" end
				local is_kept = (mark.discriminator == "insertion") == (change.discriminator == "acceptance")
				if not is_kept then turn(block, mark.from_byte, mark.to_byte, "") end
				return take(language.unmark(parts, block, place, mark, reading, is_kept))
			end
		end
		for _, change in ipairs(changes) do
			local why = one_change(change)
			if why then return nil, why end
		end
		local expected = {}
		--: is(expected, List(Said))
		local function expect(list)
			--: is(list, List(TextBlock))
			--: returns()
			for _, one in ipairs(list) do
				local own = said(one)
				own.marks = nil
				expected[#expected + 1] = own
			end
		end
		local function walk(blocks)
			--: is(blocks, List(Block))
			--: returns()
			for _, block in ipairs(blocks) do
				local own = documents.text_block(block)
				if own then
					if not gone[own] then
						local text, list = own.text, turned[own] or {}
						table.sort(list, function(a, b) return a.from_byte > b.from_byte end)
						for _, one in ipairs(list) do text = text:sub(1, one.from_byte) .. one.text .. text:sub(one.to_byte + 1) end
						expected[#expected + 1] = { discriminator = kind_of(own), text = text, marks = not is_marked[own] and #own.marks or nil, block = own }
						-- A new note stands among those of this text where its place is; which one that is matters only if there are others.
						local new = extra[own]
						local note_at = nil
						--: is(note_at, Optional(Number))
						if new then for _, one in ipairs(marked) do if one.block == own then note_at = one.mark.from_byte end end end
						for _, mark in ipairs(own.marks) do
							if new and note_at and mark.from_byte > note_at then
								expect(new)
								new = nil
							end
							if mark.discriminator == "note" then walk(mark.blocks) else continue end
						end
						if new then expect(new) end
					end
				else walk(documents.get_child_blocks(block)) end
				local more = added[block]
				if more then expect(more) end
			end
		end
		expect(at_first)
		walk(reading.blocks)
		return { edits = edits, expected = expected, marked = marked, unmarked = unmarked }, nil
	end

	local function change(changes, suggestion, told)
		--: is(changes, List(documents.Change)); is(suggestion, Optional(documents.Suggestion)); is(told, results.ResultCallback(results.WithDataLosses(Document)))
		--: returns(results.Operation)
		local losses = {}
		--: is(losses, List(results.DataLoss))
		local plan, why = plan_of(changes, suggestion, losses)
		if not plan then return results.deliver_later(tools, told, results.failed(why or "")) end
		local new_parts, trouble, changed = M.apply(parts, language.mend(parts, plan.edits))
		if not new_parts or not changed then return results.deliver_later(tools, told, results.failed(trouble or "")) end
		local again, unread = language.read(new_parts)
		if not again then return results.deliver_later(tools, told, results.failed("it couldn't be read any more: " .. (unread or ""))) end
		local problem = difference(plan.expected, again)
		if problem then return results.deliver_later(tools, told, results.failed("it wouldn't mean that here: " .. problem)) end
		-- What is read now has the same texts in the same order as what was expected.
		local texts, at = documents.texts(again.blocks), 1
		for _, one in ipairs(plan.expected) do
			local own, block = texts[at], one.block
			if own and own.text == one.text then at = at + 1 end
			if own and block and own.text == block.text then
				local function has(mark, is_all)
					--: is(mark, Mark); is(is_all, Boolean)
					--: returns(Boolean)
					for _, other in ipairs(own.marks) do
						if same_mark(mark, other) and other.from_byte <= mark.from_byte and other.to_byte >= mark.to_byte and (not is_all or other.from_byte == mark.from_byte and other.to_byte == mark.to_byte) then return true end
					end
					return false
				end
				for _, marking in ipairs(plan.marked) do
					if marking.block == block and not has(marking.mark, false) then return results.deliver_later(tools, told, results.failed("it wouldn't mean that here: the mark isn't read as one")) end
				end
				for _, unmarking in ipairs(plan.unmarked) do
					-- One at a place can have others there.
					if unmarking.block == block and unmarking.mark.from_byte < unmarking.mark.to_byte and has(unmarking.mark, true) then return results.deliver_later(tools, told, results.failed("it wouldn't mean that here: the mark is still there")) end
				end
			end
		end
		return held.pack(new_parts, changed, function(packed)
			if packed.discriminator ~= "done" then return told(packed) end
			told(results.success_with_data_losses(M.document(tools, format, language, { content = packed.value, part_texts = new_parts, parsed_document = again, pack = held.pack, finish = held.finish, is_text = held.is_text }), losses))
		end)
	end

	local own = { format = format, content = held.content, title = reading.title, author_names = reading.author_names, blocks = reading.blocks, change = function(changes, told) return change(changes, nil, told) end,
		suggest = language.suggest and function(suggestion, told)
			--: is(suggestion, documents.Suggestion)
			local all = {}
			--: is(all, List(documents.Change))
			for i, one in ipairs(suggestion.texts) do all[i] = one end
			return change(all, suggestion, told)
		end or nil, read_picture = nil, find_in_source = held.is_text and function(passage, told)
			--: is(passage, documents.Passage)
			local place, problem = reading.texts[passage.block], documents.problem_of_span(passage.block, passage.from_byte, passage.to_byte)
			if not place or problem then return results.deliver_later(tools, told, results.failed(problem or foreign)) end
			local pieces = M.covered(place, passage.from_byte, passage.to_byte)
			local first, last = pieces[1], pieces[#pieces]
			local span = { from_byte = 0, to_byte = 0 }
			--: is(span, documents.Span)
			if first and last then
				span.from_byte, span.to_byte = first.source_start_byte, last.source_end_byte
				return results.deliver_later(tools, told, results.success(span))
			end
			local at = M.find_source_position(place, passage.from_byte) or place.empty_at
			if not at then return results.deliver_later(tools, told, results.failed("this has no place of its own")) end
			span.from_byte, span.to_byte = at, at
			return results.deliver_later(tools, told, results.success(span))
		end or nil, link_targets = nil }
	--: is(own, Document)
	held.finish(own, reading)
	return own
end

--: End = { to = Number, block = TextBlock }

function M.find_link_targets(reading, place_of)
	--: is(reading, ParsedDocument); is(place_of, Function({ Number, String }, { Optional(Number), Optional(String) }))
	--: returns(List(documents.Lead))
	local out, ends = {}, {} --: is(out, List(documents.Lead)); is(ends, Map(Number, List(End)))
	local blocks = documents.texts(reading.blocks)
	for _, block in ipairs(blocks) do
		local place = reading.texts[block]
		local last = place and place.source_segments[#place.source_segments]
		local to = last and last.source_end_byte or place and place.empty_at
		if place and to then
			local those = ends[place.part] or {}
			local own = { to = to, block = block } --: is(own, End)
			those[#those + 1] = own
			ends[place.part] = those
		end
	end
	for _, those in pairs(ends) do table.sort(those, function(a, b) return a.to < b.to end) end
	for _, block in ipairs(blocks) do for _, mark in ipairs(block.marks) do
		local from = reading.texts[block]
		if mark.discriminator ~= "link" or not from or mark.address:find("^%a[%w+.-]*:") then continue end
		local part, name = place_of(from.part, mark.address)
		local ids = part and reading.ids[part]
		local at = name and ids and ids[name] or not name and 0 or nil
		local those = part and ends[part]
		if not at or not those then continue end
		-- The first that isn't over there yet.
		local low, high = 1, #those
		while low < high do
			local middle = math.floor((low + high) / 2)
			local one = those[middle]
			if one and one.to < at then low = middle + 1 else high = middle end
		end
		local found = those[low]
		if found then out[#out + 1] = { link = mark, block = found.block } end
	end end
	return out
end

-- For formats that are one text. A link to a place in the same text.
function M.place_here(part, address)
	--: is(part, Number); is(address, String)
	--: returns(Optional(Number), Optional(String))
	local name = address:match("^#(.+)$")
	if not name then return nil, nil end
	return part, percent.decode(name)
end
function M.pack_text(tools)
	--: is(tools, results.EventLoop)
	--: returns(Pack)
	return function(parts, _, told) return results.deliver_later(tools, told, results.success(parts[1] or "")) end
end

return M
