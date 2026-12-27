-- A layout given as a grid of rule names, line by line. A name that appears in several adjacent cells
-- covers all of them. Children are vertically centered in their rows. Children of one name are in the same place, as are
-- those that `over` puts where another is; a later child lies over an earlier one.
--
-- The sizes of columns and rows are calculated like the tracks of a CSS grid: CSS Grid Layout, 12.4 to 12.7
-- (https://www.w3.org/TR/css-grid-2/#algo-track-sizing).
local types = require("ui.lays.types")

local huge, max, min = math.huge, math.max, math.min

-- to_end: if there is more height than needed, it goes above the first line instead of being distributed among all lines.
-- over: names that aren't in `lines`, each with the name in `lines` whose place it has too.
--: Places = {
--:   kind = "places",
--:   to_end = Optional(Boolean),
--:   gap = Optional(Number),
--:   columns = List(types.Size),
--:   lines = List(List(String)),
--:   over = Optional(Map(String, String)),
--: }
-- The columns and rows that a name covers.
--: Span = { from = Number, to = Number, top = Number, bottom = Number }
-- The space that is needed in the tracks from first to last: at least a, preferably b.
--: Need = { first = Number, last = Number, a = Number, b = Number }
-- fixed: its size, or nil. share: its fraction of the remaining space, 0 if it's sized by its content.
--: Track = { fixed = Optional(Number), share = Number }

-- How much to add to the tracks from first to last so that they have `need` in total. from: their current sizes; to: the size up to which
-- each grows before the others grow beyond theirs.
local function parts(need, gap, first, last, from, to, tracks)
	--: is(need, Number)
	--: is(gap, Number)
	--: is(first, Number)
	--: is(last, Number)
	--: is(from, Map(Number, Number))
	--: is(to, Map(Number, Number))
	--: is(tracks, List(Track))
	local left, open, more = need - (last - first) * gap, 0, {}
	--: is(more, Map(Number, Number))
	for i = first, last do
		local track = tracks[i]
		left, more[i] = left - (from[i] or 0), 0
		if track and not track.fixed then open = open + 1 end
	end
	if left <= 0 or open == 0 then return more end
	-- Distributes the space equally up to each track's limit, and then equally beyond the limits.
	local growing = true
	while growing and left > 1e-9 do
		local able, part = 0, huge
		for i = first, last do
			local track, room = tracks[i], (to[i] or 0) - (from[i] or 0) - (more[i] or 0)
			if track and not track.fixed and room > 1e-9 then able, part = able + 1, min(part, room) end
		end
		growing = able > 0
		if growing then
			part = min(part, left / able)
			for i = first, last do
				local track, room = tracks[i], (to[i] or 0) - (from[i] or 0) - (more[i] or 0)
				if track and not track.fixed and room > 1e-9 then more[i], left = (more[i] or 0) + part, left - part end
			end
		end
	end
	if left > 1e-9 then
		for i = first, last do
			local track = tracks[i]
			if track and not track.fixed then more[i] = (more[i] or 0) + left / open end
		end
	end
	return more
end
--: is_function(parts, { Number, Number, Number, Number, Map(Number, Number), Map(Number, Number), List(Track) }, { Map(Number, Number) })

-- The minimum size of each track, and the size up to which it grows.
local function sized(tracks, gap, needs)
	--: is(tracks, List(Track))
	--: is(gap, Number)
	--: is(needs, List(Need))
	local base, limit, longest = {}, {}, 1
	--: is(base, Map(Number, Number))
	--: is(limit, Map(Number, Number))
	for i, track in ipairs(tracks) do base[i], limit[i] = track.fixed or 0, track.fixed or huge end
	local function shares(need)
		--: is(need, Need)
		local all = 0
		for i = need.first, need.last do
			local track = tracks[i]
			all = all + (track and track.share or 0)
		end
		return all
	end
	for _, need in ipairs(needs) do
		local i, track = need.first, tracks[need.first]
		longest = max(longest, need.last - i + 1)
		if i == need.last and track and not track.fixed and track.share == 0 then
			base[i] = max(base[i] or 0, need.a)
			limit[i] = max(limit[i] == huge and 0 or limit[i] or 0, need.b, base[i] or 0)
		end
	end
	-- Children that span several tracks, starting with those that span two. All with the same span start from the same sizes, and the largest result is used.
	local function grow(sizes, more)
		--: is(sizes, Map(Number, Number))
		--: is(more, Map(Number, Number))
		for i in ipairs(tracks) do sizes[i] = (sizes[i] or 0) + (more[i] or 0) end
	end
	for length = 2, longest do
		local more = {}
		--: is(more, Map(Number, Number))
		local function plan(got)
			--: is(got, Map(Number, Number))
			for i in ipairs(tracks) do more[i] = max(more[i] or 0, got[i] or 0) end
		end
		local function each(f)
			--: is(f, Function({ Need }, {}))
			for _, need in ipairs(needs) do
				if need.last - need.first + 1 == length and shares(need) == 0 then f(need) end
			end
		end
		each(function(need) plan(parts(need.a, gap, need.first, need.last, base, limit, tracks)) end)
		grow(base, more)
		for i in ipairs(tracks) do limit[i] = max(limit[i] or 0, base[i] or 0) end
		-- The same for the growth limits. Tracks without a limit so far can take all of the space.
		local free = {}
		--: is(free, List(Boolean))
		for i in ipairs(tracks) do free[i] = limit[i] == huge end
		for step = 1, 2 do
			local now, to = {}, {}
			--: is(now, Map(Number, Number))
			--: is(to, Map(Number, Number))
			for i in ipairs(tracks) do
				now[i] = limit[i] == huge and base[i] or limit[i] or 0
				to[i] = free[i] and huge or now[i] or 0
			end
			more = {}
			each(function(need) plan(parts(step == 1 and need.a or need.b, gap, need.first, need.last, now, to, tracks)) end)
			each(function(need)
				for i = need.first, need.last do
					if limit[i] == huge then limit[i] = now[i] or 0 end
				end
			end)
			for i in ipairs(tracks) do
				if limit[i] ~= huge then limit[i] = (limit[i] or 0) + (more[i] or 0) end
			end
		end
	end
	-- If a child covers any track with a share, only those tracks grow for it.
	local more = {}
	--: is(more, Map(Number, Number))
	for _, need in ipairs(needs) do
		local all, left = shares(need), need.a - (need.last - need.first) * gap
		for i = need.first, need.last do left = left - (base[i] or 0) end
		for i = need.first, need.last do
			local track = tracks[i]
			if track and track.share > 0 and left > 0 then more[i] = max(more[i] or 0, left * track.share / all) end
		end
	end
	grow(base, more)
	for i, track in ipairs(tracks) do
		if limit[i] == huge or track.share > 0 then limit[i] = base[i] or 0 end
	end
	return base, limit
end
--: is_function(sized, { List(Track), Number, List(Need) }, { Map(Number, Number), Map(Number, Number) })

return function(o)
	--: is(o, Places)
	local gap, lines, count, shares = o.gap or 0, o.lines, #o.columns, 0
	local spans, columns, rows = {}, {}, {}
	--: is(spans, Map(String, Span))
	--: is(columns, List(Track))
	--: is(rows, List(Track))
	for c, column in ipairs(o.columns) do
		local share = column.kind == "share" and column.of or 0
		columns[c], shares = { fixed = column.kind == "fixed" and column.size or nil, share = share }, shares + share
	end
	for l, line in ipairs(lines) do
		rows[l] = { share = 0 }
		for c, name in ipairs(line) do
			local s = spans[name]
			if s then s.from, s.to, s.bottom = min(s.from, c), max(s.to, c), l else
				spans[name] = { from = c, to = c, top = l, bottom = l }
			end
		end
	end
	for name, under in pairs(o.over or {}) do spans[name] = spans[under] or error("the arrangement has no place " .. under .. " for " .. name .. " to lie over", 0) end

	local function span_of(kids, i)
		--: is(kids, types.Kids)
		--: is(i, Number)
		local name = kids.names[i] or ""
		return spans[name] or error("the arrangement has no place for " .. name, 0)
	end
	--: is_function(span_of, { types.Kids, Number }, { Span })

	local function needs(kids)
		--: is(kids, types.Kids)
		local list = {}
		--: is(list, List(Need))
		for i = 1, kids.count do
			local s = span_of(kids, i)
			local a, b = kids.widths(i)
			local says, bare = kids.least(i)
			a = says or a
			-- As in CSS, the content of a child that covers a share and another column doesn't affect their minimum widths. Only its explicit
			-- minimum does, or else its padding.
			if s.to > s.from then
				for c = s.from, s.to do
					local column = columns[c]
					if column and column.share > 0 then a = says or bare end
				end
			end
			list[i] = { first = s.from, last = s.to, a = a, b = b }
		end
		return list
	end
	--: is_function(needs, { types.Kids }, { List(Need) })

	-- The widths of the columns. room: the width without gaps.
	local function widths(least, most, room)
		--: is(least, Map(Number, Number))
		--: is(most, Map(Number, Number))
		--: is(room, Number)
		local left, open = room, true
		for c = 1, count do left = left - (least[c] or 0) end
		while left > 1e-9 and open do
			local able, part = 0, huge
			for c = 1, count do
				local more = (most[c] or 0) - (least[c] or 0)
				if more > 1e-9 then able, part = able + 1, min(part, more) end
			end
			open = able > 0
			part = min(part, left / max(1, able))
			for c = 1, count do
				if (most[c] or 0) - (least[c] or 0) > 1e-9 then least[c], left = (least[c] or 0) + part, left - part end
			end
		end
		-- Columns whose longest word is wider than their share get that width, and the other shares divide the rest.
		local all, free, out, settled = shares, max(0, left), {}, shares == 0
		--: is(out, Map(Number, Boolean))
		for c, column in ipairs(columns) do
			if column.share > 0 then free = free + (least[c] or 0) end
		end
		while not settled do
			settled = true
			for c, column in ipairs(columns) do
				if column.share > 0 and not out[c] and (least[c] or 0) > free * column.share / max(all, 1) + 1e-9 then
					settled, out[c] = false, true
					free, all = free - (least[c] or 0), all - column.share
				end
			end
		end
		for c, column in ipairs(columns) do
			if column.share > 0 and not out[c] then least[c] = free * column.share / max(all, 1) end
		end
		return least
	end
	--: is_function(widths, { Map(Number, Number), Map(Number, Number), Number }, { Map(Number, Number) })

	local arrangement = {
		widths = function(kids)
			--: is(kids, types.Kids)
			local all = needs(kids)
			local least, most = sized(columns, gap, all)
			local a, b, one = max(0, count - 1) * gap, max(0, count - 1) * gap, 0
			-- With unlimited space, shares are proportional, so the one that needs the most determines their size.
			for c, column in ipairs(columns) do
				if column.share > 0 then one = max(one, (least[c] or 0) / max(1, column.share)) end
			end
			for _, need in ipairs(all) do
				local left, share = need.b - (need.last - need.first) * gap, 0
				for c = need.first, need.last do
					local column = columns[c]
					if column and column.share > 0 then share = share + column.share else left = left - (most[c] or 0) end
				end
				if share > 0 then one = max(one, left / max(1, share)) end
			end
			for c, column in ipairs(columns) do
				a, b = a + (least[c] or 0), b + (column.share > 0 and max(least[c] or 0, one * column.share) or most[c] or 0)
			end
			return a, b
		end,
		place = function(room, kids)
			--: is(room, types.Room)
			--: is(kids, types.Kids)
			local least, most = sized(columns, gap, needs(kids))
			local wide = widths(least, most, room.w - max(0, count - 1) * gap)
			local xs, x, hs, ws, high_needs = {}, 0, {}, {}, {}
			--: is(xs, List(Number))
			--: is(hs, List(Number))
			--: is(ws, List(Number))
			--: is(high_needs, List(Need))
			for c = 1, count do xs[c], x = x, x + (wide[c] or 0) + gap end
			for i = 1, kids.count do
				local s = span_of(kids, i)
				local w = (xs[s.to] or 0) + (wide[s.to] or 0) - (xs[s.from] or 0)
				local h = kids.height(i, w)
				ws[i], hs[i], high_needs[i] = w, h, { first = s.top, last = s.bottom, a = h, b = h }
			end
			local highs = sized(rows, gap, high_needs)
			local high = max(0, #lines - 1) * gap
			for l = 1, #lines do high = high + (highs[l] or 0) end
			local more, ys, y = max(0, (room.h or 0) - high) / max(1, #lines), {}, 0
			if o.to_end then more, y = 0, max(0, (room.h or 0) - high) end
			--: is(ys, List(Number))
			for l = 1, #lines do
				local h = (highs[l] or 0) + more
				highs[l], ys[l], y = h, y, y + h + gap
			end
			for i = 1, kids.count do
				local s = span_of(kids, i)
				local top = ys[s.top] or 0
				kids.put(i, xs[s.from] or 0, top + ((ys[s.bottom] or 0) + (highs[s.bottom] or 0) - top - (hs[i] or 0)) / 2, ws[i] or 0, nil)
			end
			return o.to_end and max(high, room.h or 0) or high + more * #lines
		end,
		css = function()
			local names, tracks = {}, {}
			--: is(names, List(String))
			--: is(tracks, List(String))
			for l, line in ipairs(lines) do names[l] = '"' .. table.concat(line, " ") .. '"' end
			for _, column in ipairs(o.columns) do
				if column.kind == "fixed" then tracks[#tracks + 1] = types.rem(column.size)
				elseif column.kind == "fit" then tracks[#tracks + 1] = "minmax(auto, max-content)"
				else tracks[#tracks + 1] = types.number(column.of) .. "fr" end
			end
			local css = { "display: grid", "grid-template: " .. table.concat(names, " ") .. " / " .. table.concat(tracks, " "),
				"align-items: center" }
			--: is(css, List(String))
			if o.to_end then css[#css + 1] = "align-content: end" end
			if gap > 0 then css[#css + 1] = "gap: " .. types.rem(gap) end
			return css
		end,
	}
	--: is(arrangement, types.Arrangement)
	return arrangement
end
