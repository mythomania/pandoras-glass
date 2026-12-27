-- Where the letters of an SVG text are (SVG 2, 11), as outlines. The letters themselves come from outside: the process that reads the file has no fonts.
--
--   texts.key(families, weight, is_italic, language, text), texts.unkey(key) -> the same five: a text that is shaped in one go
--   texts.placed(element, style, place) -> List(Piece): a <text>, one Piece for all that looks the same. text-anchor, x, y, dx, dy, rotate, textLength and <textPath> count, but no vertical writing
--   texts.boxed(element, style, x, y, w, h, place) -> List(Piece): the words of the HTML in a <foreignObject>, wrapped, each paragraph in one look
local affine = require("draw.affine")
local harfbuzz = require("text.harfbuzz")
local paths = require("svg.paths")
local style = require("svg.style")
local tree = require("pages.tree")

local M = {}

--: local Element = tree.Element
--: local Path = paths.Path
--: local Style = style.Style
-- For letters that are 1 high, with y downwards from the baseline. at: the first byte of what the glyph is for. advance: how far it moves what comes next, from left to right
--: Glyph = { at = Number, advance = Number, x = Number, y = Number, path = Path }
--: Shaped = { glyphs = List(Glyph), ascent = Number, descent = Number, x_height = Number }
--: Box = { x0 = Number, y0 = Number, x1 = Number, y1 = Number }
--: Piece = { path = Path, style = Style, box = Box }
-- find: nil if the text isn't shaped yet. path: of an element that <textPath> names. font_px: the size of the letters
--: Size = { w = Number, h = Number }
--: Place = { view = Size, language = String, font_px = Function({ Style }, { Number }), style = Function({ Element, Optional(Style) }, { Style }), find = Function({ String }, { Optional(Shaped) }), path = Function({ Optional(String) }, { Optional(Path) }) }

local cos, max, min, sin, sqrt = math.cos, math.max, math.min, math.sin, math.sqrt
local BETWEEN = "\31"

function M.key(families, weight, is_italic, language, text)
	--: is(families, String); is(weight, Number); is(is_italic, Boolean); is(language, String); is(text, String)
	return table.concat({ families, ("%d"):format(weight), is_italic and "1" or "0", language, text }, BETWEEN)
end
--: is_function(M.key, { String, Number, Boolean, String, String }, { String })

function M.unkey(key)
	--: is(key, String)
	local families, weight, italic, language, text = key:match("^([^\31]*)\31(%d+)\31([01])\31([^\31]*)\31(.*)$")
	return families or "", tonumber(weight) or 400, italic == "1", language or "", text or ""
end
--: is_function(M.unkey, { String }, { String, Number, Boolean, String, String })

local function key_of(own, language, text)
	--: is(own, Style); is(language, String); is(text, String)
	local weight, slant = own["font-weight"] or "400", own["font-style"] or "normal"
	local heavy = weight == "bold" and 700 or weight == "bolder" and 700 or weight == "lighter" and 300 or tonumber(weight) or 400
	return M.key(((own["font-family"] or "sans-serif"):gsub("%c", " ")), max(1, min(1000, heavy)), slant:find("^italic") ~= nil or slant:find("^oblique") ~= nil, (language:gsub("%c", "")), (text:gsub("%c", " ")))
end
--: is_function(key_of, { Style, String, String }, { String })

local function box_of(path)
	--: is(path, Path)
	local x0, y0, x1, y1 = paths.box(path)
	return { x0 = x0 or 0, y0 = y0 or 0, x1 = x1 or 0, y1 = y1 or 0 }
end
--: is_function(box_of, { Path }, { Box })

local function append(to, path)
	--: is(to, Path); is(path, Path)
	local count = #to
	for i = 1, #path do to[count + i] = path[i] or 0 end
end

-- Which part of a text of one look each run is. x, y, dx, dy, rotate: those of its characters that have some, by their number in the run.
--: Run = { text = String, style = Style, x = Map(Number, Number), y = Map(Number, Number), dx = Map(Number, Number), dy = Map(Number, Number), rotate = Map(Number, Number), along = Optional(Path), from = Optional(Number), length = Optional(Number), is_stretched = Boolean }

function M.placed(element, own, place)
	--: is(element, Element); is(own, Style); is(place, Place)
	local runs, count = {}, 0 --: is(runs, List(Run))
	-- What an element says for its characters: lists from its first one on.
	--: Lists = { first = Number, x = List(Number), y = List(Number), dx = List(Number), dy = List(Number), rotate = List(Number) }
	local open, ends_in_space = {}, true --: is(open, List(Lists))
	local function lengths(text, base, px)
		--: is(text, Optional(String)); is(base, Number); is(px, Number)
		local all = {} --: is(all, List(Number))
		for one in (text or ""):gmatch("[^%s,]+") do all[#all + 1] = style.length(one, base, px) or 0 end
		return all
	end
	--: is_function(lengths, { Optional(String), Number, Number }, { List(Number) })
	local go
	local depth = 0
	function go(at, its, along, from)
		--: is(at, Element); is(its, Style); is(along, Optional(Path)); is(from, Optional(Number))
		if its.display == "none" then return end
		depth = depth + 1
		if depth > 60 then error("its elements are too deep in one another", 0) end
		local px, said = place.font_px(its), at.attributes
		local lists = { first = count + 1, x = lengths(said.x, place.view.w, px), y = lengths(said.y, place.view.h, px), dx = lengths(said.dx, place.view.w, px), dy = lengths(said.dy, place.view.h, px), rotate = {} } --: is(lists, Lists)
		for _, one in ipairs(paths.numbers(said.rotate or "")) do lists.rotate[#lists.rotate + 1] = one end
		-- What a whole line is moved by.
		local shift = its["baseline-shift"]
		if at ~= element and shift and shift ~= "baseline" then
			local by = shift == "super" and px / 3 or shift == "sub" and -px / 5 or style.length(shift, px, px) or 0
			lists.dy[1] = (lists.dy[1] or 0) - by
		end
		open[#open + 1] = lists
		local is_kept = said["xml:space"] == "preserve" or (its["white-space"] or ""):find("^pre") ~= nil or (its["white-space"] == nil and element.attributes["xml:space"] == "preserve")
		for _, node in ipairs(at.nodes) do
			if node.is == "text" then
				local text = node.text:gsub("[\t\r\n]", " ")
				if not is_kept then
					text = text:gsub(" +", " ")
					if ends_in_space then text = text:gsub("^ ", "") end
				end
				if text ~= "" then
					ends_in_space = text:sub(-1) == " "
					local run = { text = text, style = its, x = {}, y = {}, dx = {}, dy = {}, rotate = {}, along = along, from = from, length = nil, is_stretched = said.lengthAdjust == "spacingAndGlyphs" } --: is(run, Run)
					if said.textLength then run.length = style.length(said.textLength, place.view.w, px) end
					from = nil
					local own_count = 0
					for _ in text:gmatch("[^\128-\191]") do
						own_count, count = own_count + 1, count + 1
						-- The innermost element that says something counts.
						for i = #open, 1, -1 do
							local one = open[i]
							if one then
								local k = count - one.first + 1
								run.x[own_count], run.y[own_count] = run.x[own_count] or one.x[k], run.y[own_count] or one.y[k]
								run.dx[own_count], run.dy[own_count] = run.dx[own_count] or one.dx[k], run.dy[own_count] or one.dy[k]
								run.rotate[own_count] = run.rotate[own_count] or one.rotate[min(k, #one.rotate)]
							end
						end
					end
					runs[#runs + 1] = run
				end
			elseif node.name == "tspan" or node.name == "a" then go(node, place.style(node, its), along, from)
			elseif node.name == "textPath" then
				local path = place.path(node.attributes.href)
				if path then
					local start = node.attributes.startOffset
					-- A share of a path that isn't measured yet is one below 0.
					local offset = start and start:find("%%") and -1 - style.number(start, 0) or style.length(start, 0, px) or 0
					go(node, place.style(node, its), path, offset)
				end
			end
		end
		open[#open] = nil
		depth = depth - 1
	end
	--: is_function(go, { Element, Style, Optional(Path), Optional(Number) }, {})
	go(element, own, nil, nil)
	local last = runs[#runs]
	if last and element.attributes["xml:space"] ~= "preserve" and not (last.style["white-space"] or ""):find("^pre") then last.text = last.text:gsub(" $", "") end

	local pieces, x, y = {}, 0, 0 --: is(pieces, List(Piece))
	-- What is moved together by text-anchor: from one place that is said to the next.
	--: Placed = { path = Path, piece = Piece, x = Number, y = Number, turn = Number, advance = Number, size = Number }
	local chunk, chunk_x, anchor, along, along_from, wide, stretched = {}, 0, "start", nil, 0, nil, false --: is(chunk, List(Placed)); is(along, Optional(Path)); is(wide, Optional(Number))
	local function finish()
		local count_of, own_width = #chunk, x - chunk_x
		if count_of == 0 then return end
		local scale, between = 1, 0
		if wide and own_width > 0 then
			if stretched then scale = wide / own_width elseif count_of > 1 then between = (wide - own_width) / (count_of - 1) end
			own_width = wide
			x = chunk_x + wide
		end
		local shift = anchor == "middle" and -own_width / 2 or anchor == "end" and -own_width or 0
		local lines = along and paths.flattened(along, { a = 1, b = 0, c = 0, d = 1, e = 0, f = 0 }, 0.05)
		local total = 0
		if lines then
			for _, line in ipairs(lines) do for i = 3, #line.points - 1, 2 do total = total + sqrt(((line.points[i] or 0) - (line.points[i - 2] or 0)) ^ 2 + ((line.points[i + 1] or 0) - (line.points[i - 1] or 0)) ^ 2) end end
			if along_from < 0 then along_from = (-1 - along_from) * total end
		end
		for i, one in ipairs(chunk) do
			local left = chunk_x + (one.x - chunk_x) * scale + (i - 1) * between + shift
			local turn, by = math.rad(one.turn), nil --: is(by, Optional(harfbuzz.Affine))
			if lines then
				-- The middle of a letter is on the path, and those that find no room aren't shown.
				local far = left + along_from + one.advance * scale / 2
				if far >= 0 and far <= total then
					local gone = 0
					for _, line in ipairs(lines) do
						local points = line.points
						for k = 3, #points - 1, 2 do
							local ax, ay, bx, by_ = points[k - 2] or 0, points[k - 1] or 0, points[k] or 0, points[k + 1] or 0
							local size = sqrt((bx - ax) ^ 2 + (by_ - ay) ^ 2)
							if not by and size > 0 and far <= gone + size + 1e-9 then
								local t, dx, dy = (far - gone) / size, (bx - ax) / size, (by_ - ay) / size
								local base = { a = dx, b = dy, c = -dy, d = dx, e = ax + (bx - ax) * t, f = ay + (by_ - ay) * t } --: is(base, harfbuzz.Affine)
								by = affine.times(base, { a = one.size * scale, b = 0, c = 0, d = one.size, e = -one.advance * scale / 2, f = one.y })
							end
							gone = gone + size
						end
					end
				end
			else
				local co, si = cos(turn) * one.size, sin(turn) * one.size
				by = { a = co * scale, b = si * scale, c = -si, d = co, e = left, f = one.y }
			end
			if by then append(one.piece.path, paths.moved(one.path, by)) end
		end
		chunk = {}
	end

	for _, run in ipairs(runs) do
		local its, px = run.style, place.font_px(run.style)
		local shaped = place.find(key_of(its, place.language, run.text))
		if run.along ~= along or run.from then
			finish()
			along = run.along
			if run.from then x, y, along_from = 0, 0, run.from end
			chunk_x = x
		end
		if #chunk == 0 then anchor, chunk_x, wide, stretched = its["text-anchor"] or "start", x, nil, false end
		if run.length then wide, stretched = run.length, run.is_stretched end
		if shaped then
			local piece = { path = {}, style = its, box = { x0 = 0, y0 = 0, x1 = 0, y1 = 0 } } --: is(piece, Piece)
			local spacing, words = style.length(its["letter-spacing"], 0, px) or 0, style.length(its["word-spacing"], 0, px) or 0
			local base, down = its["dominant-baseline"] or its["alignment-baseline"] or "auto", 0
			if base == "middle" then down = shaped.x_height / 2 elseif base == "central" then down = (shaped.ascent - shaped.descent) / 2
			elseif base == "hanging" then down = shaped.ascent * 0.8 elseif base == "text-before-edge" or base == "text-top" or base == "before-edge" then down = shaped.ascent
			elseif base == "text-after-edge" or base == "text-bottom" or base == "after-edge" or base == "ideographic" then down = -shaped.descent end
			-- Which character begins at which byte.
			local number_at, n = {}, 0 --: is(number_at, Map(Number, Number))
			for at in run.text:gmatch("()[^\128-\191]") do
				n = n + 1
				number_at[tonumber(at) or 0] = n
			end
			local line_x, line_y, was = x, y, 0
			local function underline()
				local decoration = (its["text-decoration"] or "") .. " " .. (its["text-decoration-line"] or "")
				if x <= line_x or along then return end
				for name, at in pairs({ underline = 0.12, ["line-through"] = -shaped.x_height * 0.55, overline = -shaped.ascent * 0.9 }) do
					if decoration:find(name, 1, true) then
						-- It's a letter without an advance, so that text-anchor moves it, too.
						local bar = paths.rectangle(0, at + down, (x - line_x) / px, 0.06, 0, 0)
						local drawn = { path = bar, piece = piece, x = line_x, y = line_y, turn = 0, advance = 0, size = px } --: is(drawn, Placed)
						chunk[#chunk + 1] = drawn
					end
				end
			end
			for _, glyph in ipairs(shaped.glyphs) do
				local number = number_at[glyph.at] or 0
				if number ~= was then
					local to_x, to_y = run.x[number], run.y[number]
					if to_x or to_y then
						underline()
						finish()
						x, y = to_x or x, to_y or y
						chunk_x, anchor, line_x, line_y = x, its["text-anchor"] or "start", x, y
					end
					x, y = x + (run.dx[number] or 0), y + (run.dy[number] or 0)
					if x ~= line_x and line_x == chunk_x and #chunk == 0 then line_x = x end
					line_y = y
					was = number
				end
				local advance = glyph.advance * px
				local path = glyph.path
				if down ~= 0 or glyph.x ~= 0 or glyph.y ~= 0 then path = paths.moved(path, { a = 1, b = 0, c = 0, d = 1, e = glyph.x, f = glyph.y + down }) end
				chunk[#chunk + 1] = { path = path, piece = piece, x = x, y = y, turn = run.rotate[number] or 0, advance = advance, size = px }
				x = x + advance + spacing
				if words ~= 0 and run.text:sub(glyph.at, glyph.at) == " " then x = x + words end
			end
			underline()
			pieces[#pieces + 1] = piece
		end
	end
	finish()
	local out = {} --: is(out, List(Piece))
	for _, piece in ipairs(pieces) do
		if #piece.path > 0 then
			piece.box = box_of(piece.path)
			out[#out + 1] = piece
		end
	end
	return out
end
--: is_function(M.placed, { Element, Style, Place }, { List(Piece) })

local BLOCKS = { div = true, p = true, li = true, ul = true, ol = true, table = true, tr = true, h1 = true, h2 = true, h3 = true, h4 = true, h5 = true, h6 = true, body = true, section = true, pre = true, blockquote = true } --: is(BLOCKS, Set(String))
local BOLD = { b = true, strong = true, h1 = true, h2 = true, h3 = true, h4 = true, h5 = true, h6 = true, th = true } --: is(BOLD, Set(String))

function M.boxed(element, own, left, top, w, h, place)
	--: is(element, Element); is(own, Style); is(left, Number); is(top, Number); is(w, Number); is(h, Number); is(place, Place)
	--: Paragraph = { text = String, style = Style }
	local paragraphs, current, is_middle, is_centered = {}, nil, false, false --: is(paragraphs, List(Paragraph)); is(current, Optional(Paragraph))
	local go
	function go(at, its, depth)
		--: is(at, Element); is(its, Style); is(depth, Number)
		if depth > 60 or its.display == "none" then return end
		local written = at.attributes.style or ""
		if written:find("align%-items:[^;]*center") or written:find("vertical%-align:%s*middle") then is_middle = true end
		if written:find("justify%-content:[^;]*center") then is_centered = true end
		if BLOCKS[at.name] or at.name == "br" then current = nil end
		for _, node in ipairs(at.nodes) do
			if node.is == "text" then
				local text = node.text:gsub("%s+", " ")
				local one = current
				if one then one.text = one.text .. text
				elseif text ~= "" and text ~= " " then
					local new = { text = text, style = its } --: is(new, Paragraph)
					current, paragraphs[#paragraphs + 1] = new, new
				end
			elseif node.name ~= "style" and node.name ~= "script" then
				local inner = place.style(node, its)
				if BOLD[node.name] and not inner["font-weight"] then inner["font-weight"] = "700" end
				if (node.name == "i" or node.name == "em") and not inner["font-style"] then inner["font-style"] = "italic" end
				go(node, inner, depth + 1)
			end
		end
		if BLOCKS[at.name] then current = nil end
	end
	--: is_function(go, { Element, Style, Number }, {})
	go(element, own, 0)
	local pieces, y = {}, 0 --: is(pieces, List(Piece))
	for _, one in ipairs(paragraphs) do
		-- HTML has its color where SVG has a fill.
		local its = {} --: is(its, Style)
		for name, value in pairs(one.style) do its[name] = value end
		its.fill, its.stroke = its.color or "black", "none"
		local text, px = one.text:match("^%s*(.-)%s*$") or "", place.font_px(its)
		local shaped = place.find(key_of(its, place.language, text))
		if shaped then
			local spoken = its["line-height"]
			local factor = tonumber(spoken)
			local high = factor and factor * px or style.length(spoken, px, px) or 1.2 * px
			local wraps = not (its["white-space"] or ""):find("nowrap", 1, true) and its["white-space"] ~= "pre"
			local align = its["text-align"] or is_centered and "center" or "start"
			local path = {} --: is(path, Path)
			local glyphs, first = shaped.glyphs, 1
			while first <= #glyphs do
				local stop, wide, space, wide_at_space = #glyphs, 0, 0, 0
				for i = first, #glyphs do
					local glyph = glyphs[i]
					if glyph then
						if text:sub(glyph.at, glyph.at) == " " and i > first then space, wide_at_space = i, wide end
						wide = wide + glyph.advance * px
						-- A box that was measured with another font is a little too small for this one.
						if wraps and wide > w * 1.02 + 0.5 and space > 0 then
							stop, wide = space, wide_at_space
							break
						end
					end
				end
				local x = left + (align == "center" and (w - wide) / 2 or (align == "right" or align == "end") and w - wide or 0)
				local base = y + (high - (shaped.ascent + shaped.descent) * px) / 2 + shaped.ascent * px
				for i = first, stop do
					local glyph = glyphs[i]
					if glyph then
						append(path, paths.moved(glyph.path, { a = px, b = 0, c = 0, d = px, e = x + glyph.x * px, f = base + glyph.y * px }))
						x = x + glyph.advance * px
					end
				end
				y, first = y + high, stop + 1
			end
			if #path > 0 then pieces[#pieces + 1] = { path = path, style = its, box = box_of(path) } end
		end
	end
	local down = top + (is_middle and (h - y) / 2 or 0)
	for _, piece in ipairs(pieces) do
		piece.path = paths.moved(piece.path, { a = 1, b = 0, c = 0, d = 1, e = 0, f = down })
		piece.box = box_of(piece.path)
	end
	return pieces
end
--: is_function(M.boxed, { Element, Style, Number, Number, Number, Number, Place }, { List(Piece) })

return M
