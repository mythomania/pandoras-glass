-- Text with all that stands in it in one line or more: an inline formatting context of CSS 2.2, 9.4.2 and 10.8, with CSS Text 3 and CSS
-- Inline 3 as far as they are in the subset.
--
--   inline.read(pieces, root, options) -> Prepared. pieces: what stands in it, in order. root: the style of the box around it
--   prepared.text: all of it as it is shown, so that a place in it is a byte: spaces are put together as CSS says, "\n" where it says that
--     a line ends, and U+FFFC for what isn't text. Marks for the order of text are in it, too, which inline.plain takes out
--   prepared.widths() -> least, most: as narrow as it goes without a word standing out, and all in one line
--   prepared.lay(width) -> Laid
--   inline.place(laid, x, y) -> the byte there. inline.rects(laid, from, to) -> List(Rect): where these bytes are shown
-- All in CSS pixels. y goes down from the top of the first line.
local bidi = require("unicode.bidi")
local casing = require("pages.text_transform")
local faces = require("text.fonts")
local fonts = require("pages.fonts")
local layouts = require("text.layout")
local linebreak = require("unicode.line_breaking")
local properties = require("pages.properties")
local scripts = require("unicode.scripts")
local segment = require("unicode.segmentation")
local tree = require("pages.dom_tree")
local utf8 = require("unicode.utf8")
local values = require("pages.css_values")

local M = {}

local floor, max, min, huge = math.floor, math.max, math.min, math.huge
-- Browsers count in 64ths of a pixel.
local EPS = 1 / 64

--: local Style = properties.Style
--: local Element = tree.Element
--: local Length = values.Length
-- Of something that stands in a line like a letter, with its margins. baseline: from its top.
--: Size = { w = Number, h = Number, baseline = Number }
--: Atom = { widths = Function({}, { Number, Number }), lay = Function({ Number }, { Size }) }
-- is_opaque: spaces before and after it are still one after another, such as around <wbr>.
--: TextPiece = { discriminator = "text", text = String, style = Style, element = Optional(Element), is_opaque = Boolean }
-- is_start, is_end: whether it really begins or ends there, or only goes on after a block that stood in it.
--: OpenPiece = { discriminator = "open", style = Style, element = Optional(Element), is_start = Boolean }
--: ClosePiece = { discriminator = "close", is_end = Boolean }
--: AtomPiece = { discriminator = "atom", style = Style, element = Optional(Element), atom = Atom }
--: BreakPiece = { discriminator = "break", element = Optional(Element) }
--: Piece = OneOf(TextPiece, OpenPiece, ClosePiece, AtomPiece, BreakPiece)
-- is_old: a page in quirks mode, or nearly so, where a line without text of its own may be lower than one with. language: of an element's
-- text.
--: Options = { fonts = fonts.Fonts, is_old = Boolean, language = Function({ Optional(Element) }, { Optional(String) }) }

-- An inline element in the text.
--: InlineBox = { id = Number, style = Style, element = Optional(Element), outer = Optional(InlineBox), is_start = Boolean, is_end = Boolean, font = fonts.Font, size = Number }
-- What code points have in common. box: the innermost element around them, nil if it's only the root. meets: the style of the innermost
-- element that is around them and what is before them.
--: Span = { style = Style, box = Optional(InlineBox), atom = Optional(Atom), element = Optional(Element), font = fonts.Font, size = Number, meets = Style, is_mark = Boolean, is_opaque = Boolean, language = Optional(String) }
--: Shaped = { glyphs = List(layouts.PositionedGlyph), unsafe = Map(Number, Boolean), width = Number }
-- Code points of one span, level, script and face.
--: Item = { first = Number, last = Number, span = Span, face = Optional(faces.Face), level = Number, script = Optional(String), glyphs = List(layouts.PositionedGlyph) }
-- offs: the byte of each code point, and the one after the last. opens, closes: the elements that begin right before a code point and end
-- right after it, the outer ones first. start: where its text begins in all of it.
--: Para = { cps = List(Number), offs = List(Number), text = String, spans = List(Span), items = List(Item), item_at = List(Item), adv = Map(Number, Number), unsafe = Map(Number, Boolean), brk = List(Number), gb = List(Boolean), levels = bidi.BidiParagraph, opens = Map(Number, List(InlineBox)), closes = Map(Number, List(InlineBox)), start = Number, is_ended = Boolean }

-- x: of its left edge. y: of its baseline. first, last: its code points. from, to: its bytes in the whole text.
--: TextBit = { x = Number, y = Number, w = Number, style = Style, element = Optional(Element), font = fonts.Font, size = Number, drawn = layouts.DrawableLine, rtl = Boolean, para = Para, first = Number, last = Number, from = Number, to = Number }
-- x, y: the top left corner of its margin box.
--: AtomBit = { x = Number, y = Number, w = Number, h = Number, atom = Atom, element = Optional(Element), from = Number }
-- An element's part of a line: its border box. has_start, has_end: whether its first and last edge are here.
--: BoxBit = { x = Number, y = Number, w = Number, h = Number, style = Style, element = Optional(Element), has_left = Boolean, has_right = Boolean, depth = Number }
-- from, to: bytes of the whole text. baseline: from the top of all.
--: Line = { top = Number, h = Number, baseline = Number, x = Number, w = Number, texts = List(TextBit), atoms = List(AtomBit), boxes = List(BoxBit), from = Number, to = Number, is_rtl = Boolean }
-- first, last: the baselines of the first and last line, nil if there is none.
--: Laid = { width = Number, h = Number, w = Number, lines = List(Line), first = Optional(Number), last = Optional(Number) }
--: Prepared = { text = String, is_empty = Boolean, widths = Function({}, { Number, Number }), lay = Function({ Number }, { Laid }) }
--: Rect = { x = Number, y = Number, w = Number, h = Number }

local TAB, NEWLINE, SPACE, NBSP, SHY, ZWSP, OBJECT = 0x09, 0x0A, 0x20, 0xA0, 0xAD, 0x200B, 0xFFFC
local LRI, RLI, FSI, PDI, LRM = 0x2066, 0x2067, 0x2068, 0x2069, 0x200E
local ALLOWED = linebreak.BREAK_OPPORTUNITY

local function is_mark(cp) return cp >= LRI and cp <= PDI end

function M.plain(text)
	--: is(text, String)
	--: returns(String)
	return (text:gsub("\226\129[\166-\169]", ""):gsub("\194\173", ""):gsub("\226\128\139", ""))
end

local function wraps(style)
	--: is(style, Style)
	--: returns(Boolean)
	return style.white_space ~= "nowrap" and style.white_space ~= "pre"
end
local function collapses(style)
	--: is(style, Style)
	--: returns(Boolean)
	return style.white_space ~= "pre" and style.white_space ~= "pre-wrap"
end

local function fixed(length, of)
	--: is(length, Optional(Length)); is(of, Number)
	--: returns(Number)
	if not length then return 0 end
	return length.px + length.percentage * of / 100
end

-- How wide the edge of an element is, on the left or right: margin, border and padding. of: what percentages are of.
local function edge(style, is_left, of)
	--: is(style, Style); is(is_left, Boolean); is(of, Number)
	--: returns(Number, Number)
	local line = is_left and style.border_left or style.border_right
	local width = (line.style == "none" or line.style == "hidden") and 0 or line.width
	if is_left then return fixed(style.margin_left, of) + width + fixed(style.padding_left, of), fixed(style.margin_left, of) end
	return fixed(style.margin_right, of) + width + fixed(style.padding_right, of), fixed(style.margin_right, of)
end

-- How far a line of a style reaches above and below its baseline.
local function strut(style, font, size)
	--: is(style, Style); is(font, fonts.Font); is(size, Number)
	--: returns(Number, Number, Number)
	local own = font.metrics(size)
	local height = style.line_height_px or style.line_height_factor and style.line_height_factor * size or own.ascent + own.descent + floor(own.gap + 0.5)
	local up = own.ascent + floor((height - own.ascent - own.descent) / 2)
	return up, height - up, height
end

-- Where a line may end between two ASCII characters is not UAX 14 in Chromium, but a table: an address stays whole, except before what
-- follows its "?".
local OPENING = "[%(<%[{]"
local function ascii_break(previous, before, after)
	--: is(previous, Number); is(before, Number); is(after, Number)
	--: returns(Boolean)
	local a, b = string.char(before), string.char(after)
	if a == "-" then
		if b:find("%d") then return previous < 0x80 and string.char(previous):find("%w") ~= nil end
		return not b:find("[!$%),%./:;%?%]}]")
	elseif a == "?" then return not b:find("[!\"'%),%./:;%?%]}]") end
	return a:find("[!\"#%%&%)%*%+,%.:;=>\\%]|}~]") ~= nil and b:find(OPENING) ~= nil
end

local shape_item

function M.read(pieces, root, options)
	--: is(pieces, List(Piece)); is(root, Style); is(options, Options)
	--: returns(Prepared)
	local function font_of(style)
		--: is(style, Style)
		--: returns(fonts.Font)
		return options.fonts.of(style.font_families, style.font_weight, style.is_italic)
	end
	local root_font, root_size = font_of(root), properties.get_used_font_size(root)
	local paras, count = {}, 0
	--: is(paras, List(Para))

	-- What is being read.
	local cps, spans, opens, closes, waiting = {}, {}, {}, {}, {}
	--: is(cps, List(Number)); is(spans, List(Span)); is(opens, Map(Number, List(InlineBox))); is(closes, Map(Number, List(InlineBox))); is(waiting, List(InlineBox))
	local box, meets, has_edges = nil, root, false
	-- The last letter of the text before, as a word can go on in another element.
	local before = ""
	--: is(box, Optional(InlineBox))
	-- Whether a space here would be one more after another, or the first of a line.
	local is_after_space, start = true, 0

	local function finish(is_ended)
		--: is(is_ended, Boolean)
		--: returns()
		local text = {}
		--: is(text, List(String))
		for i, cp in ipairs(cps) do text[i] = utf8.encode_code_point(cp) end
		local own = table.concat(text)
		local _, offs = utf8.decode_lossy(own)
		local none = bidi.resolve_paragraph({}, "ltr")
		paras[#paras + 1] = { cps = cps, offs = offs, text = own, spans = spans, items = {}, item_at = {}, adv = {}, unsafe = {}, brk = {}, gb = {}, levels = none, opens = opens, closes = closes, start = start, is_ended = is_ended }
		start = start + #own + (is_ended and 1 or 0)
		cps, spans, opens, closes = {}, {}, {}, {}
		is_after_space = true
	end

	local function put(cp, span)
		--: is(cp, Number); is(span, Span)
		--: returns()
		cps[#cps + 1], spans[#spans + 1] = cp, span
		if #waiting > 0 then
			opens[#cps] = waiting
			waiting = {}
		end
		meets = box and box.style or root
	end
	local is_opaque = false
	local function span_of(style, element, atom, mark)
		--: is(style, Style); is(element, Optional(Element)); is(atom, Optional(Atom)); is(mark, Boolean)
		--: returns(Span)
		return { style = style, box = box, atom = atom, element = element, font = font_of(style), size = properties.get_used_font_size(style), meets = meets, is_mark = mark, is_opaque = is_opaque, language = options.language(element) }
	end

	for _, piece in ipairs(pieces) do
		if piece.discriminator == "text" then
			local style = piece.style
			local text = casing.apply(piece.text, style.text_transform, options.language(piece.element), before)
			before = piece.text:match("[%z\1-\127\194-\244][\128-\191]*$") or before
			local has_collapse, keeps_lines = collapses(style), style.white_space ~= "normal" and style.white_space ~= "nowrap"
			is_opaque = piece.is_opaque
			local span = span_of(style, piece.element, nil, false)
			is_opaque = false
			for _, cp in ipairs((utf8.decode_lossy(text))) do
				if cp == 0x0D then cp = NEWLINE end
				if cp == NEWLINE and keeps_lines then
					-- Spaces before the end of a line go, too.
					local n = #cps
					local last = spans[n]
					if has_collapse and last and cps[n] == SPACE and collapses(last.style) and not closes[n] and not opens[n] then cps[n], spans[n] = nil, nil end
					finish(true)
					span = span_of(style, piece.element, nil, false)
				elseif (cp == SPACE or cp == NEWLINE or cp == TAB) and has_collapse then
					if not is_after_space then
						put(SPACE, span)
						if span.meets ~= meets then span = span_of(style, piece.element, nil, false) end
						is_after_space = true
					end
				elseif cp ~= 0x0C or not has_collapse then
					put(cp, span)
					if span.meets ~= meets then span = span_of(style, piece.element, nil, false) end
					is_after_space = is_after_space and piece.is_opaque
				end
			end
		elseif piece.discriminator == "open" then
			local style = piece.style
			count = count + 1
			local made = { id = count, style = style, element = piece.element, outer = box, is_start = piece.is_start, is_end = false, font = font_of(style), size = properties.get_used_font_size(style) }
			--: is(made, InlineBox)
			local place = #waiting + 1
			waiting[place] = made
			box = waiting[place]
			if style.unicode_bidi == "isolate" then put(style.is_rtl and RLI or LRI, span_of(style, piece.element, nil, true)) elseif style.unicode_bidi == "plaintext" then put(FSI, span_of(style, piece.element, nil, true)) end
		elseif piece.discriminator == "close" then
			local own = box
			if own then
				if own.style.unicode_bidi ~= "normal" then put(PDI, span_of(own.style, own.element, nil, true)) end
				own.is_end = piece.is_end
				local is_waiting = false
				for i, one in ipairs(waiting) do is_waiting = is_waiting or one == own and i > 0 end
				-- Nothing is in it: it only counts if it has edges, or if a line with it is higher than without.
				if is_waiting then
					local style, around = own.style, own.outer and own.outer.style or root
					local is_edged = edge(style, true, 0) ~= 0 or edge(style, false, 0) ~= 0
					if is_edged then has_edges = true end
					if is_edged or style.vertical_align ~= "baseline" or style.font_size ~= around.font_size or style.line_height_px ~= around.line_height_px or style.line_height_factor ~= around.line_height_factor then put(0x2060, span_of(own.style, own.element, nil, true)) else waiting[#waiting] = nil end
				end
				if #cps > 0 and not is_waiting or opens[#cps] then
					local all = closes[#cps] or {}
					table.insert(all, 1, own)
					closes[#cps] = all
				end
				box = own.outer
				-- What comes next has only what is around both in common with what was before.
				meets = box and box.style or root
			end
		elseif piece.discriminator == "atom" then
			before = ""
			put(OBJECT, span_of(piece.style, piece.element, piece.atom, false))
			is_after_space = false
		else
			before = ""
			-- The line is as high as what it ends in, even if nothing else is there.
			local own = box
			if own then put(PDI, span_of(own.style, own.element, nil, true)) end
			finish(true)
		end
	end
	if #cps > 0 or #paras == 0 then finish(false) end

	local whole = {}
	--: is(whole, List(String))
	for i, para in ipairs(paras) do whole[i] = para.text .. (para.is_ended and "\n" or "") end

	-- Analyzed ----------------------------------------------------------------------------------------------------------------
	-- Whether they differ in nothing but what meets there, so that a glyph for letters of both isn't cut.
	local function is_alike(one, other)
		--: is(one, Span); is(other, Optional(Span))
		--: returns(Boolean)
		return other ~= nil and one.box == other.box and one.style == other.style and one.element == other.element and one.is_opaque == other.is_opaque and not one.atom and not other.atom
			and not one.is_mark and not other.is_mark
	end
	local is_empty = true
	for _, para in ipairs(paras) do
		if para.is_ended or has_edges then is_empty = false end
		for i, cp in ipairs(para.cps) do
			local span = para.spans[i]
			if cp ~= 0x2060 or not span or not span.is_mark then is_empty = false end
		end
	end
	-- Only once somebody wants to see it: what it says is there without.
	local function analyze(para)
		--: is(para, Para)
		--: returns()
		local own, plain = para.cps, {}
		--: is(plain, List(Number))
		for i, cp in ipairs(own) do
			local span = para.spans[i]
			-- Where every letter may begin a line, it does so like an ideograph.
			plain[i] = span and span.style.word_break == "break-all" and segment.is_letter_or_number(cp) and 0x4E00 or cp
		end
		para.gb = segment.find_grapheme_cluster_boundaries(own)
		local breaks = linebreak.find_line_breaks(plain)
		for i in ipairs(own) do
			local before, after = para.spans[i], para.spans[i + 1]
			local allowed = breaks[i] or linebreak.PROHIBITED_BREAK
			local one, other = plain[i] or 0, plain[i + 1] or 0
			if one > SPACE and one < 0x7F and other > SPACE and other < 0x7F then allowed = ascii_break(plain[i - 1] or 0, one, other) and ALLOWED or linebreak.PROHIBITED_BREAK end
			if before and after then
				local common = before.style
				if before ~= after then common = after.meets end
				if not wraps(common) then allowed = linebreak.PROHIBITED_BREAK end
				if own[i] == SHY and before.style.hyphens == "none" then allowed = linebreak.PROHIBITED_BREAK end
			end
			breaks[i] = allowed
		end
		para.brk = breaks
		local base = root.unicode_bidi ~= "plaintext" and (root.is_rtl and "rtl" or "ltr") or nil
		para.levels = bidi.resolve_paragraph(own, base)
		-- Pieces of one span, level, script and face.
		for _, level in ipairs(bidi.list_level_runs(para.levels, #own)) do
			for _, run in ipairs(scripts.split_into_script_runs(own, level.first_code_point_index, level.last_code_point_index)) do
				local from = run.first_code_point_index
				while from <= run.last_code_point_index do
					local span, to = para.spans[from], from
					if not span then break end
					while to < run.last_code_point_index and is_alike(span, para.spans[to + 1]) do to = to + 1 end
					if span.atom or span.is_mark then
						for k = from, to do
							local item = { first = k, last = k, span = span, face = nil, level = level.embedding_level, script = nil, glyphs = {} }
							--: is(item, Item)
							para.items[#para.items + 1], para.item_at[k] = item, item
						end
					else
						local letters, resolved, ends = {}, {}, {}
						--: is(letters, List(Number)); is(resolved, Map(Number, String)); is(ends, List(Boolean))
						for k = from, to do
							letters[#letters + 1] = own[k] or SPACE
							resolved[#letters] = run.script_tag
							ends[#letters] = para.gb[k] or false
						end
						for _, stretch in ipairs(span.font.list:itemize(letters, resolved, ends, span.language)) do
							local item = { first = from + stretch.first_code_point_index - 1, last = from + stretch.last_code_point_index - 1, span = span, face = stretch.face, level = level.embedding_level, script = run.script_tag, glyphs = {} }
							--: is(item, Item)
							para.items[#para.items + 1] = item
							for k = item.first, item.last do para.item_at[k] = item end
						end
					end
					from = to + 1
				end
			end
		end
		-- Letters of one font are shaped together, whatever elements they are in, unless something is between them.
		local function is_joined(before, after)
			--: is(before, Item); is(after, Item)
			--: returns(Boolean)
			local a, b = before.span, after.span
			if not before.face or before.face ~= after.face or before.level ~= after.level or before.script ~= after.script or after.first ~= before.last + 1 then return false end
			if a.size ~= b.size or a.language ~= b.language or a.style.letter_spacing ~= b.style.letter_spacing or a.style.word_spacing ~= b.style.word_spacing then return false end
			for _, one in ipairs(para.closes[before.last] or {}) do if edge(one.style, one.style.is_rtl, 0) ~= 0 then return false end end
			for _, one in ipairs(para.opens[after.first] or {}) do if edge(one.style, not one.style.is_rtl, 0) ~= 0 then return false end end
			return true
		end
		local at = 1
		while at <= #para.items do
			local first, last = para.items[at], at
			if not first then break end
			while true do
				local before, after = para.items[last], para.items[last + 1]
				if not before or not after or not is_joined(before, after) then break end
				last = last + 1
			end
			local final = para.items[last] or first
			local shaped = shape_item(para, first, first.first, final.last, first.level % 2 == 1)
			for _, glyph in ipairs(shaped.glyphs) do
				local cp = first.first + glyph.cluster_offset
				para.adv[cp] = (para.adv[cp] or 0) + glyph.advance
				local item = para.item_at[cp]
				if item then item.glyphs[#item.glyphs + 1] = { glyph_id = glyph.glyph_id, cluster_offset = cp - item.first, advance = glyph.advance, drawing_offset = glyph.drawing_offset } end
			end
			for cp in pairs(shaped.unsafe) do para.unsafe[cp] = true end
			at = last + 1
		end
	end

	local is_analyzed = false
	local function ready()
		if is_analyzed then return end
		is_analyzed = true
		for _, para in ipairs(paras) do analyze(para) end
	end

	-- Broken into lines -------------------------------------------------------------------------------------------------------

	local function is_space(para, i)
		--: is(para, Para); is(i, Number)
		--: returns(Boolean)
		local cp = para.cps[i]
		local span = para.spans[i]
		return cp == SPACE or cp == TAB or cp == ZWSP and span ~= nil and span.is_opaque
	end
	-- Whether spaces that stand where a code point does are put together.
	local function is_loose(para, i)
		--: is(para, Para); is(i, Number)
		--: returns(Boolean)
		local span = para.spans[i]
		return collapses(span and span.style or root)
	end
	local function edges(boxes, is_open, of)
		--: is(boxes, Optional(List(InlineBox))); is(is_open, Boolean); is(of, Number)
		--: returns(Number)
		local w = 0
		for _, one in ipairs(boxes or {}) do
			if is_open and one.is_start or not is_open and one.is_end then w = w + (edge(one.style, is_open ~= one.style.is_rtl, of)) end
		end
		return w
	end
	-- CSS Text 3, 4.2: how many spaces wide is said by the element, how wide a space is by the block around it.
	local function tab_after(style, x)
		--: is(style, Style); is(x, Number)
		--: returns(Number)
		local metrics = root_font.metrics(root_size)
		local step = style.tab_size_px or style.tab_size * (metrics.space + root.letter_spacing + root.word_spacing)
		if step <= 0 then return 0 end
		local w = (floor(x / step + EPS) + 1) * step - x
		-- One that is hardly wider than nothing goes to the next stop.
		if w < metrics.zero / 2 then w = w + step end
		return w
	end
	local hyphens = {}
	--: is(hyphens, Map(Span, Shaped))
	local function hyphen(span)
		--: is(span, Span)
		--: returns(Shaped)
		local made = hyphens[span]
		if not made then
			local cp = span.font.primary.harfbuzz_font:find_glyph(0x2010) and 0x2010 or 0x2D
			local text, face, glyphs, width = utf8.encode_code_point(cp), span.font.primary, {}, 0
			--: is(glyphs, List(layouts.PositionedGlyph))
			face.harfbuzz_font:shape(text, 0, #text, false, "Latn", nil, function(gid, _, advance)
				glyphs[#glyphs + 1] = { glyph_id = gid, cluster_offset = 0, advance = advance * span.size / face.units_per_em, drawing_offset = nil }
				width = width + advance * span.size / face.units_per_em
			end)
			made = { glyphs = glyphs, unsafe = {}, width = width }
			--: is(made, Shaped)
			hyphens[span] = made
		end
		return made
	end

	local atom_sizes = {}
	--: is(atom_sizes, Map(Atom, Size))

	-- How wide a code point is that begins at x.
	local function advance(para, i, x, room)
		--: is(para, Para); is(i, Number); is(x, Number); is(room, Number)
		--: returns(Number)
		local span = para.spans[i]
		if not span then return 0 end
		local atom = span.atom
		if atom then
			local size = atom_sizes[atom]
			if not size then
				size = atom.lay(room)
				atom_sizes[atom] = size
			end
			return size.w
		end
		if para.cps[i] == TAB then return tab_after(span.style, x) end
		return para.adv[i] or 0
	end

	-- The last code point of the line that begins at s.
	local function line_end(para, s, width, room, indent)
		--: is(para, Para); is(s, Number); is(width, Number); is(room, Number); is(indent, Number)
		--: returns(Number)
		local n, x, spaces, allowed = #para.cps, indent, 0, 0
		local has_any = false
		for i = s, n do
			local span = para.spans[i]
			local style = span and span.style or root
			local open, close = edges(para.opens[i], true, room), edges(para.closes[i], false, room)
			local w = advance(para, i, x + spaces + open, room)
			if is_space(para, i) then
				-- The first of a line that counts for nothing.
				if has_any or not collapses(style) then spaces = spaces + w end
				x = x + open + close
			elseif span and span.is_mark and w + open + close == 0 then
				-- It takes no room, and the spaces before it still hang if nothing else follows.
			else
				if x + spaces + open + w + close > width + EPS and i > s then
					if allowed > 0 then return allowed end
					local is_breakable = style.overflow_wrap ~= "normal" or style.word_break == "break-word"
					if is_breakable and wraps(style) then
						local at = i - 1
						while at >= s and not para.gb[at] do at = at - 1 end
						if at >= s and has_any then return at end
					end
				end
				x, spaces, has_any = x + spaces + open + w + close, 0, true
			end
			if para.brk[i] == ALLOWED and i < n then
				if para.cps[i] ~= SHY or not span or x + hyphen(span).width <= width + EPS then allowed = i end
				-- It's too wide already, and this is the first place where it may end.
				if x > width + EPS then return i end
			end
		end
		return n
	end

	--: Placed = { item = Item, first = Number, last = Number, rtl = Boolean, x = Number, x0 = Number, w = Number, x1 = Number, glyphs = List(layouts.PositionedGlyph) }

	-- The glyphs of a part of an item, without what is dropped.
	local function glyphs_of(para, item, first, last, rtl, stretch, dropped, s, e)
		--: is(s, Number); is(e, Number); is(para, Para); is(item, Item); is(first, Number); is(last, Number); is(rtl, Boolean); is(stretch, Number); is(dropped, Function({ Number }, { Boolean }))
		--: returns(List(layouts.PositionedGlyph), Number)
		local all, base = item.glyphs, item.first
		if rtl ~= (item.level % 2 == 1) or (first > item.first or first == s) and para.unsafe[first] or (last < item.last or last == e) and para.unsafe[last + 1] then
			all, base = shape_item(para, item, first, last, rtl).glyphs, first
		end
		local out, w = {}, 0
		--: is(out, List(layouts.PositionedGlyph))
		for _, glyph in ipairs(all) do
			local cp = base + glyph.cluster_offset
			if cp >= first and cp <= last and not dropped(cp) then
				local wide = glyph.advance + ((para.cps[cp] == SPACE or para.cps[cp] == NBSP) and stretch or 0)
				out[#out + 1] = { glyph_id = glyph.glyph_id, cluster_offset = cp - first, advance = wide, drawing_offset = glyph.drawing_offset }
				w = w + wide
			end
		end
		return out, w
	end

	-- A line of the code points s to e, from the top on. is_last: of its paragraph.
	local function make_line(para, s, e, width, room, indent, is_last, top)
		--: is(para, Para); is(s, Number); is(e, Number); is(width, Number); is(room, Number); is(indent, Number); is(is_last, Boolean); is(top, Number)
		--: returns(Line)
		-- Spaces at the beginning and end that count for nothing, and those at the end that only stand out.
		local head, tail = s, e
		while head <= e and (para.cps[head] == SPACE and is_loose(para, head) or is_mark(para.cps[head] or 0)) do head = head + 1 end
		while tail >= head and (is_space(para, tail) and is_loose(para, tail) or is_mark(para.cps[tail] or 0)) do tail = tail - 1 end
		local hang = tail
		while hang >= head and (is_space(para, hang) or is_mark(para.cps[hang] or 0)) do hang = hang - 1 end
		local function dropped(i)
			--: is(i, Number)
			--: returns(Boolean)
			return (i < head or i > tail) and para.cps[i] == SPACE
		end
		local rtl_base = para.levels.paragraph_level % 2 == 1
		-- Before a line end that somebody wrote, spaces that are kept only stand out as far as they don't fit (CSS Text 3, 4.1.3).
		local is_end = is_last and tail > hang

		local row = {}
		--: is(row, List({ item = Item, first = Number, last = Number, rtl = Boolean }))
		do
			for _, level in ipairs(e >= s and bidi.list_visual_runs_of_line(para.levels, s, e) or {}) do
				local rtl = level.embedding_level % 2 == 1
				local parts = {}
				--: is(parts, List({ item = Item, first = Number, last = Number }))
				local at = level.first_code_point_index
				while at <= level.last_code_point_index do
					local item = para.item_at[at]
					if not item then break end
					local last = min(level.last_code_point_index, item.last)
					-- Tabs stand by themselves, as their width comes from where they are.
					if para.cps[at] == TAB then last = at else for k = at + 1, last do if para.cps[k] == TAB then last = k - 1 break end end end
					if rtl then table.insert(parts, 1, { item = item, first = at, last = last }) else parts[#parts + 1] = { item = item, first = at, last = last } end
					at = last + 1
				end
				for _, part in ipairs(parts) do row[#row + 1] = { item = part.item, first = part.first, last = part.last, rtl = rtl } end
			end
		end
		-- Which elements have their left and right edge at which piece: that is said by the direction of the element, not of the text in it
		-- (CSS 2.2, 8.6).
		local lefts, rights = {}, {}
		--: is(lefts, Map(Number, Set(InlineBox))); is(rights, Map(Number, Set(InlineBox)))
		if next(para.opens) or next(para.closes) then
			local begun, done = {}, {}
			--: is(begun, Set(InlineBox)); is(done, Set(InlineBox))
			for i = s, e do
				for _, one in ipairs(para.opens[i] or {}) do if one.is_start then begun[one] = true end end
				for _, one in ipairs(para.closes[i] or {}) do if one.is_end then done[one] = true end end
			end
			local leftmost, rightmost = {}, {}
			--: is(leftmost, Map(InlineBox, Number)); is(rightmost, Map(InlineBox, Number))
			for i, part in ipairs(row) do
				local around = part.item.span.box
				while around do
					leftmost[around], rightmost[around] = leftmost[around] or i, i
					around = around.outer
				end
			end
			local function note(sides, at, one)
				--: is(sides, Map(Number, Set(InlineBox))); is(at, Number); is(one, InlineBox)
				--: returns()
				local own = sides[at] or {}
				own[one] = true
				sides[at] = own
			end
			for one, i in pairs(leftmost) do if one.style.is_rtl and done[one] or not one.style.is_rtl and begun[one] then note(lefts, i, one) end end
			for one, i in pairs(rightmost) do if one.style.is_rtl and begun[one] or not one.style.is_rtl and done[one] then note(rights, i, one) end end
		end
		local function edge_of(boxes, is_left)
			--: is(boxes, Optional(Set(InlineBox))); is(is_left, Boolean)
			--: returns(Number)
			local own = 0
			if boxes then for one in pairs(boxes) do own = own + (edge(one.style, is_left, room)) end end
			return own
		end

		local placed = {}
		--: is(placed, List(Placed))
		local function place_all(stretch)
			--: is(stretch, Number)
			--: returns(Number, Number)
			placed = {}
			local x, hung = 0, 0
			for index, part in ipairs(row) do
				do
					local item, first, last, rtl = part.item, part.first, part.last, part.rtl
					local x0 = x
					x = x + edge_of(lefts[index], true)
					local glyphs, w = {}, 0
					--: is(glyphs, List(layouts.PositionedGlyph))
					if item.span.atom then w = advance(para, first, x, room)
					elseif para.cps[first] == TAB then w = dropped(first) and 0 or advance(para, first, x + indent, room)
					elseif item.face then glyphs, w = glyphs_of(para, item, first, last, rtl, stretch, dropped, s, e) end
					if (last > hang and first <= hang or first > hang) and not is_end then
						-- What only stands out.
						for _, glyph in ipairs(glyphs) do if first + glyph.cluster_offset > hang then hung = hung + glyph.advance end end
						if para.cps[first] == TAB then hung = hung + w end
					end
					local own_x = x
					x = x + w
					if last == e and (para.cps[last] == SHY or para.cps[tail] == SHY and tail >= first) and not is_last and item.face then
						local more = hyphen(item.span)
						local joined = {}
						--: is(joined, List(layouts.PositionedGlyph))
						for _, glyph in ipairs(glyphs) do joined[#joined + 1] = glyph end
						for _, glyph in ipairs(more.glyphs) do table.insert(joined, rtl and 1 or #joined + 1, { glyph_id = glyph.glyph_id, cluster_offset = (para.cps[last] == SHY and last or tail) - first, advance = glyph.advance, drawing_offset = nil }) end
						glyphs, w, x = joined, w + more.width, x + more.width
					end
					x = x + edge_of(rights[index], false)
					local made = { item = item, first = first, last = last, rtl = rtl, x = own_x, x0 = x0, w = w, x1 = x, glyphs = glyphs }
					--: is(made, Placed)
					placed[#placed + 1] = made
				end
			end
			return x, hung
		end
		local all, hung = place_all(0)
		if is_end and all > width - indent then
			local kept = 0
			for i = hang + 1, tail do kept = kept + advance(para, i, 0, room) end
			hung = min(kept, all - (width - indent))
		end
		local wide = all - hung
		local align, free = root.text_align, width - indent - wide
		if align == "justify" then
			if not is_last and free > 0 then
				local gaps = 0
				for i = head, hang do if para.cps[i] == SPACE or para.cps[i] == NBSP then gaps = gaps + 1 end end
				if gaps > 0 then
					all, hung = place_all(free / gaps)
					wide, free = width - indent, 0
				end
			end
			align = "start"
		end
		if align == "start" then align = rtl_base and "right" or "left" elseif align == "end" then align = rtl_base and "left" or "right" end
		local left = 0
		-- What is too wide begins at the beginning.
		if free < 0 then left = rtl_base and free or 0
		elseif align == "right" then left = free elseif align == "center" then left = free / 2 end
		if not rtl_base then left = left + indent end
		if rtl_base then left = left - hung end

		-- Up and down.
		local has_text = false
		for _, one in ipairs(placed) do has_text = has_text or #one.glyphs > 0 and one.item.span.box == nil end
		--: Reach = { up = Number, down = Number }
		-- shifts: how far the baseline of each element is below that of the line. Those that are aligned with the top or bottom of the line
		-- have a reach of their own.
		local shifts, free_boxes, free_order = {}, {}, {}
		--: is(shifts, Map(InlineBox, Number)); is(free_boxes, Map(InlineBox, Reach)); is(free_order, List(InlineBox))
		local line = { up = 0, down = 0 }
		--: is(line, Reach)
		local has_line = false
		local function owner(one)
			--: is(one, Optional(InlineBox))
			--: returns(Reach)
			while one do
				local reach = free_boxes[one]
				if reach then return reach end
				one = one.outer
			end
			return line
		end
		local function reach_to(one, up, down)
			--: is(one, Optional(InlineBox)); is(up, Number); is(down, Number)
			--: returns()
			local reach = owner(one)
			if reach == line then
				if has_line then line.up, line.down = max(line.up, up), max(line.down, down) else line.up, line.down, has_line = up, down, true end
			else reach.up, reach.down = max(reach.up, up), max(reach.down, down) end
		end
		local function lowered(style, own_up, own_down, around, around_font, around_size, own_height)
			--: is(style, Style); is(own_up, Number); is(own_down, Number); is(around, Style); is(around_font, fonts.Font); is(around_size, Number); is(own_height, Number)
			--: returns(Number)
			local how = style.vertical_align
			if how == "baseline" then return 0 end
			local metrics = around_font.metrics(around_size)
			if how == "sub" then return around_size / 5 + 1
			elseif how == "super" then return -around_size / 3 - 1
			elseif how == "middle" then return own_up - (own_up + own_down) / 2 - metrics.x_height / 2
			elseif how == "text-top" then return own_up - metrics.ascent
			elseif how == "text-bottom" then return metrics.descent - own_down
			elseif how == "length" then return -(style.vertical_align_offset.px + style.vertical_align_offset.percentage * own_height / 100) end
			return 0
		end
		local function shift_of(one)
			--: is(one, Optional(InlineBox))
			--: returns(Number)
			if not one then return 0 end
			local known = shifts[one]
			if known then return known end
			local outer = one.outer
			local base = shift_of(outer)
			local up, down, height = strut(one.style, one.font, one.size)
			local how = one.style.vertical_align
			if how == "top" or how == "bottom" then
				shifts[one], free_boxes[one] = 0, { up = up, down = down }
				free_order[#free_order + 1] = one
				return 0
			end
			local own = base + lowered(one.style, up, down, outer and outer.style or root, outer and outer.font or root_font, outer and outer.size or root_size, height)
			shifts[one] = own
			if not options.is_old then reach_to(one, up - own, down + own) end
			return own
		end
		local root_up, root_down = strut(root, root_font, root_size)
		if not options.is_old or has_text or is_last and para.is_ended then reach_to(nil, root_up, root_down) end
		--: Late = { bit = AtomBit, is_top = Boolean }
		local texts, atoms, late = {}, {}, {}
		--: is(texts, List(TextBit)); is(atoms, List(AtomBit)); is(late, List(Late))
		local text_boxes, atom_downs = {}, {}
		--: is(text_boxes, Map(TextBit, InlineBox)); is(atom_downs, Map(AtomBit, { down = Number, box = Optional(InlineBox) }))
		for _, one in ipairs(placed) do
			local item = one.item
			local span = item.span
			local around = span.box
			local shift = shift_of(around)
			local atom = span.atom
			if atom then
				local size = atom_sizes[atom] or atom.lay(room)
				local bit = { x = left + one.x, y = 0, w = size.w, h = size.h, atom = atom, element = span.element, from = para.start + (para.offs[one.first] or 0) }
				--: is(bit, AtomBit)
				atoms[#atoms + 1] = bit
				local how = span.style.vertical_align
				if how == "top" or how == "bottom" then late[#late + 1] = { bit = bit, is_top = how == "top" }
				else
					local up, down = size.baseline, size.h - size.baseline
					local _, _, height = strut(span.style, span.font, span.size)
					local own = shift + lowered(span.style, up, down, around and around.style or root, around and around.font or root_font, around and around.size or root_size, height)
					reach_to(around, up - own, down + own)
					atom_downs[bit] = { down = own - up, box = around }
				end
			elseif item.face and #one.glyphs > 0 then
				local face = item.face
				if options.is_old and around then
					local up, down = strut(around.style, around.font, around.size)
					reach_to(around, up - shift, down + shift)
				end
				-- A font that stands in for another needs its own room, if nobody has said how high a line is.
				if face ~= span.font.primary and not span.style.line_height_px and not span.style.line_height_factor then
					local scale = span.size / face.units_per_em
					local up, down, gap = floor(face.ascender * scale + 0.5), floor(-face.descender * scale + 0.5), floor(face.line_gap * scale + 0.5)
					local lead = floor(gap / 2)
					reach_to(around, up + lead - shift, down + gap - lead + shift)
				end
				local run = { face = face, glyphs = one.glyphs, is_right_to_left = one.rtl, x = 0, first_code_point_offset = 0, last_code_point_offset = one.last - one.first, cluster_base_offset = 0 }
				--: is(run, layouts.GlyphRun)
				local text_last = one.last
				while text_last > one.first and dropped(text_last) do text_last = text_last - 1 end
				local bit = { x = left + one.x, y = shift, w = one.w, style = span.style, element = span.element, font = span.font, size = span.size, drawn = { glyph_runs = { run }, ascent = 0, ink_box = nil, code_points = para.cps, first_code_point_index = one.first, fonts = span.font.list, language = span.language }, rtl = one.rtl, para = para, first = one.first,
					last = text_last, from = para.start + (para.offs[one.first] or 0), to = para.start + (para.offs[text_last + 1] or #para.text) }
				--: is(bit, TextBit)
				texts[#texts + 1] = bit
				if around then text_boxes[bit] = around end
			end
		end
		-- What is aligned with the top and bottom makes the line higher, if it has to.
		local up, down = line.up, line.down
		for _, one in ipairs(late) do
			local more = one.bit.h - (up + down)
			if more > 0 then if one.is_top then down = down + more else up = up + more end end
		end
		for _, one in ipairs(free_order) do
			local reach = free_boxes[one]
			local more = reach and reach.up + reach.down - (up + down) or 0
			if more > 0 then if one.style.vertical_align == "top" then down = down + more else up = up + more end end
		end
		local baseline = top + up
		for _, one in ipairs(free_order) do
			local reach = free_boxes[one]
			if reach then shifts[one] = one.style.vertical_align == "top" and reach.up - up or down - reach.down end
		end
		-- How far down everything in an element is: its own shift counts from the one around it that is aligned with the line.
		local function whole_shift(one)
			--: is(one, Optional(InlineBox))
			--: returns(Number)
			local own, at = 0, one
			while at do
				if free_boxes[at] then return (at == one and 0 or shifts[one or at] or 0) + (shifts[at] or 0) end
				at = at.outer
			end
			own = one and shifts[one] or 0
			return own
		end
		for _, bit in ipairs(texts) do bit.y = baseline + whole_shift(text_boxes[bit]) end
		for _, bit in ipairs(atoms) do
			local own = atom_downs[bit]
			if own then bit.y = baseline + own.down + (whole_shift(own.box) - shift_of(own.box)) end
		end
		for _, one in ipairs(late) do one.bit.y = one.is_top and top or top + up + down - one.bit.h end

		-- The parts of the elements.
		local boxes = {}
		--: is(boxes, List(BoxBit))
		--: Part = { x0 = Number, x1 = Number, at = Number, has_left = Boolean, has_right = Boolean, depth = Number }
		local open = {}
		--: is(open, Map(InlineBox, Part))
		local order = {}
		--: is(order, List(InlineBox))
		local function close_box(one)
			--: is(one, InlineBox)
			--: returns()
			local part = open[one]
			if not part then return end
			local style, metrics = one.style, one.font.metrics(one.size)
			local above = (style.border_top.style == "none" or style.border_top.style == "hidden") and 0 or style.border_top.width
			local below = (style.border_bottom.style == "none" or style.border_bottom.style == "hidden") and 0 or style.border_bottom.width
			above, below = above + fixed(style.padding_top, room), below + fixed(style.padding_bottom, room)
			local y = baseline + whole_shift(one) - metrics.ascent - above
			boxes[#boxes + 1] = { x = left + part.x0, y = y, w = part.x1 - part.x0, h = metrics.ascent + metrics.descent + above + below, style = style, element = one.element, has_left = part.has_left, has_right = part.has_right, depth = part.depth }
			open[one] = nil
		end
		for i, one in ipairs(placed) do
			local chain = {}
			--: is(chain, List(InlineBox))
			local at = one.item.span.box
			while at do
				table.insert(chain, 1, at)
				at = at.outer
			end
			local x0, x1 = one.x0, one.x1
			-- From the outer ones to the inner ones, each with its own edges less.
			local at_left, at_right = lefts[i], rights[i]
			for depth, own in ipairs(chain) do
				local is_left, is_right = at_left ~= nil and at_left[own] == true, at_right ~= nil and at_right[own] == true
				local part = open[own]
				if not part or part.at ~= i - 1 then
					if part then close_box(own) else order[#order + 1] = own end
					part = { x0 = x0, x1 = x1, at = i, has_left = false, has_right = false, depth = depth }
					--: is(part, Part)
				end
				if is_left then
					local all_edge, own_margin = edge(own.style, true, room)
					part.x0, part.has_left = x0 + own_margin, true
					x0 = x0 + all_edge
				end
				part.x1, part.at = x1, i
				if is_right then
					local all_edge, own_margin = edge(own.style, false, room)
					part.x1, part.has_right = x1 - own_margin, true
					x1 = x1 - all_edge
				end
				open[own] = part
			end
		end
		for _, one in ipairs(order) do close_box(one) end
		table.sort(boxes, function(one, other)
			--: is(one, BoxBit); is(other, BoxBit)
			if one.depth ~= other.depth then return one.depth < other.depth end
			return one.x < other.x
		end)
		return { top = top, h = up + down, baseline = baseline, x = left, w = wide, texts = texts, atoms = atoms, boxes = boxes, from = para.start + (para.offs[s] or 0), to = para.start + (e >= s and para.offs[e + 1] or #para.text), is_rtl = rtl_base }
	end

	local function lay(width)
		--: is(width, Number)
		--: returns(Laid)
		ready()
		atom_sizes = {}
		local lines, top, widest = {}, 0, 0
		--: is(lines, List(Line))
		local room = width == huge and 0 or width
		if is_empty then return { width = width, h = 0, w = 0, lines = lines, first = nil, last = nil } end
		for number, para in ipairs(paras) do
			local s, n = 1, #para.cps
			if n > 0 or para.is_ended then
				repeat
					local indent = number == 1 and s == 1 and fixed(root.text_indent, room) or 0
					local e = line_end(para, s, width, room, indent)
					local line = make_line(para, s, e, width, room, indent, e >= n, top)
					-- Letters cut apart can be a little wider than together.
					local tries = 0
					while line.w + indent > width + 0.5 and tries < 4 and width < huge do
						local before = e - 1
						while before >= s and para.brk[before] ~= ALLOWED do before = before - 1 end
						if before < s then break end
						e, tries = before, tries + 1
						line = make_line(para, s, e, width, room, indent, e >= n, top)
					end
					-- One with nothing in it but spaces that count for nothing isn't there.
					if #line.texts > 0 or #line.atoms > 0 or #line.boxes > 0 or para.is_ended then
						lines[#lines + 1] = line
						top, widest = top + line.h, max(widest, line.x + line.w)
					end
					s = e + 1
				until s > n
			end
		end
		local first, last = lines[1], lines[#lines]
		return { width = width, h = top, w = widest, lines = lines, first = first and first.baseline, last = last and last.baseline }
	end

	local least_known, most_known = nil, 0
	--: is(least_known, Optional(Number))
	local function widths()
		--: returns(Number, Number)
		ready()
		if least_known then return least_known, most_known end
		local least, most = 0, 0
		for number, para in ipairs(paras) do
			local indent = number == 1 and root.text_indent.px or 0
			-- part: since the last place where a line may end.
			local x, spaces, part, held, has_any = indent, 0, indent, 0, false
			for i in ipairs(para.cps) do
				local span = para.spans[i]
				local style = span and span.style or root
				local open, close = edges(para.opens[i], true, 0), edges(para.closes[i], false, 0)
				local atom = span and span.atom
				local own_least, own_most = 0, 0
				if atom then own_least, own_most = atom.widths()
				else
					own_most = para.cps[i] == TAB and span and tab_after(style, x + spaces) or para.adv[i] or 0
					own_least = own_most
				end
				if span and span.is_mark and own_most == 0 then x, part = x + open + close, part + open + close
				elseif is_space(para, i) and collapses(style) then
					if has_any then spaces = spaces + own_most end
					x, part = x + open + close, part + open + close
					if has_any then held = held + own_most end
				elseif is_space(para, i) and wraps(style) then
					-- It hangs at the end of a line, so that it counts in the widest one only (CSS Text 3, 4.1.3).
					x, has_any = x + spaces + open + own_most + close, true
					spaces = 0
					part, held = part + open + close, held + own_least
				else
					x, has_any = x + spaces + open + own_most + close, true
					spaces = 0
					if (style.overflow_wrap == "anywhere" or style.word_break == "break-word") and wraps(style) and i > 1 and para.gb[i - 1] then
						least = max(least, part)
						part = 0
					end
					part, held = part + held + open + own_least + close, 0
				end
				least = max(least, part)
				if para.brk[i] == ALLOWED then
					if para.cps[i] == SHY and span and not atom then least = max(least, part + hyphen(span).width) end
					part, held = 0, 0
				end
			end
			most = max(most, x)
		end
		least_known, most_known = least, max(least, most)
		return least_known, most_known
	end

	return { text = table.concat(whole), is_empty = is_empty, widths = widths, lay = lay }
end

local JOINED = { Arab = true, Syrc = true, Nkoo = true, Mong = true, Mand = true, Phag = true, Rohg = true }
--: is(JOINED, Set(String))

-- Shapes code points first to last of an item. Letters that are apart get no ligatures.
function shape_item(para, item, first, last, rtl)
	--: is(para, Para); is(item, Item); is(first, Number); is(last, Number); is(rtl, Boolean)
	--: returns(Shaped)
	local span, face = item.span, item.face
	local glyphs, unsafe, width = {}, {}, 0
	--: is(glyphs, List(layouts.PositionedGlyph)); is(unsafe, Map(Number, Boolean))
	if not face then return { glyphs = glyphs, unsafe = unsafe, width = 0 } end
	local style, offs = span.style, para.offs
	local scale = span.size / face.units_per_em
	local function shape(a, b, into)
		--: is(a, Number); is(b, Number); is(into, List(layouts.PositionedGlyph))
		--: returns()
		local from = offs[a] or 0
		local q = rtl and b or a
		face.harfbuzz_font:shape(para.text, from, (offs[b + 1] or #para.text) - from, rtl, item.script, span.language, function(gid, cluster, advance, dx, dy, is_unsafe)
			if rtl then while q > a and (offs[q] or 0) > cluster do q = q - 1 end else while q < b and (offs[q + 1] or huge) <= cluster do q = q + 1 end end
			into[#into + 1] = { glyph_id = gid, cluster_offset = q - first, advance = advance * scale, drawing_offset = (dx ~= 0 or dy ~= 0) and { x = dx * scale, y = -dy * scale } or nil }
			if is_unsafe then unsafe[q] = true end
		end)
	end
	shape(first, last, glyphs)
	-- Letters that are joined in writing aren't pulled apart (CSS Text 3, 8.2.1).
	local letter_px = JOINED[item.script or ""] and 0 or style.letter_spacing
	if letter_px ~= 0 or style.word_spacing ~= 0 then
		-- Where a glyph stands for several letters, the text is cut between them. The rest stays together, as letters keep their distances
		-- (kerning).
		local function apart(from, to)
			--: is(from, Number); is(to, Number)
			--: returns()
			local own, has = {}, {}
			--: is(own, List(layouts.PositionedGlyph)); is(has, Set(Number))
			shape(from, to, own)
			for _, glyph in ipairs(own) do has[first + glyph.cluster_offset] = true end
			local at = from
			for k = from, to - 1 do
				if para.gb[k] and not has[k + 1] then
					apart(at, k)
					at = k + 1
				end
			end
			if at > from then return apart(at, to) end
			for i, glyph in ipairs(own) do if rtl then table.insert(glyphs, i, glyph) else glyphs[#glyphs + 1] = glyph end end
		end
		if letter_px ~= 0 then
			glyphs = {}
			apart(first, last)
		end
		-- After each letter; and more after each space.
		for i, glyph in ipairs(glyphs) do
			local after = glyphs[i + 1]
			if not after or after.cluster_offset ~= glyph.cluster_offset then
				local cp = para.cps[first + glyph.cluster_offset]
				local more = letter_px
				if cp == ZWSP or cp == SHY then more = 0 end
				if cp == SPACE or cp == NBSP then more = more + style.word_spacing end
				glyphs[i] = { glyph_id = glyph.glyph_id, cluster_offset = glyph.cluster_offset, advance = glyph.advance + more, drawing_offset = glyph.drawing_offset }
			end
		end
	end
	for _, glyph in ipairs(glyphs) do width = width + glyph.advance end
	return { glyphs = glyphs, unsafe = unsafe, width = width }
end

-- Places in it --------------------------------------------------------------------------------------------------------------------

-- The letters of a piece of text from left to right: the byte where each begins and the one after it, and where it is.
--: Letter = { from = Number, to = Number, x0 = Number, x1 = Number }
local letters_made = weak_map()
--: is(letters_made, Map(TextBit, List(Letter)))
local function letters(bit)
	--: is(bit, TextBit)
	--: returns(List(Letter))
	local known = letters_made[bit]
	if known then return known end
	local para, out, x = bit.para, {}, bit.x
	--: is(out, List(Letter))
	local run = bit.drawn.glyph_runs[1]
	local starts = {}
	--: is(starts, List({ cp = Number, x0 = Number, x1 = Number }))
	for _, glyph in ipairs(run and run.glyphs or {}) do
		local last = starts[#starts]
		if last and last.cp == glyph.cluster_offset then last.x1 = x + glyph.advance else starts[#starts + 1] = { cp = glyph.cluster_offset, x0 = x, x1 = x + glyph.advance } end
		x = x + glyph.advance
	end
	for i, one in ipairs(starts) do
		local after = starts[bit.rtl and i - 1 or i + 1]
		local first, last = bit.first + one.cp, after and bit.first + after.cp - 1 or bit.last
		-- Spaces that aren't there belong to nobody.
		while last > first and para.cps[last] == SPACE do last = last - 1 end
		-- Letters that one glyph stands for have the same part of it each.
		local parts, from = {}, first
		--: is(parts, List({ first = Number, last = Number }))
		for k = first, last do
			if para.gb[k] or k == last then
				parts[#parts + 1] = { first = from, last = k }
				from = k + 1
			end
		end
		local w = (one.x1 - one.x0) / max(1, #parts)
		for k = 1, #parts do
			local part = parts[bit.rtl and #parts + 1 - k or k]
			if part then out[#out + 1] = { from = para.start + (para.offs[part.first] or 0), to = para.start + (para.offs[part.last + 1] or #para.text), x0 = one.x0 + (k - 1) * w, x1 = one.x0 + k * w } end
		end
	end
	letters_made[bit] = out
	return out
end

function M.find_byte_at_point(laid, x, y)
	--: is(laid, Laid); is(x, Number); is(y, Number)
	--: returns(Number)
	local line = laid.lines[1]
	for _, one in ipairs(laid.lines) do if one.top <= y then line = one end end
	if not line then return 0 end
	local best, near = line.from, huge
	local function try(at, there)
		--: is(at, Number); is(there, Number)
		--: returns()
		local far = math.abs(there - x)
		if far < near then best, near = at, far end
	end
	for _, bit in ipairs(line.texts) do
		for _, one in ipairs(letters(bit)) do
			try(bit.rtl and one.to or one.from, one.x0)
			try(bit.rtl and one.from or one.to, one.x1)
		end
	end
	for _, bit in ipairs(line.atoms) do
		try(bit.from, bit.x)
		try(bit.from + 3, bit.x + bit.w)
	end
	return best
end

--: Stretch = { x0 = Number, x1 = Number }
function M.get_range_rectangles(laid, from, to)
	--: is(laid, Laid); is(from, Number); is(to, Number)
	--: returns(List(Rect))
	local out = {}
	--: is(out, List(Rect))
	for _, line in ipairs(laid.lines) do
		if line.to > from and line.from < to then
			local parts = {}
			--: is(parts, List(Stretch))
			for _, bit in ipairs(line.texts) do
				if bit.to > from and bit.from < to then
					for _, one in ipairs(letters(bit)) do if one.from < to and one.to > from then parts[#parts + 1] = { x0 = one.x0, x1 = one.x1 } end end
				end
			end
			for _, bit in ipairs(line.atoms) do if bit.from >= from and bit.from < to then parts[#parts + 1] = { x0 = bit.x, x1 = bit.x + bit.w } end end
			table.sort(parts, function(a, b)
				--: is(a, Stretch); is(b, Stretch)
				return a.x0 < b.x0
			end)
			local current = nil
			--: is(current, Optional(Rect))
			for _, part in ipairs(parts) do
				if current and part.x0 <= current.x + current.w + 0.5 then current.w = max(current.w, part.x1 - current.x)
				else
					local place = #out + 1
					out[place] = { x = part.x0, y = line.top, w = part.x1 - part.x0, h = line.h }
					current = out[place]
				end
			end
		end
	end
	return out
end
M.letters = letters

return M
