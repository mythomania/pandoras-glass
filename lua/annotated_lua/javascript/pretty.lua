-- Text that breaks its lines where they get too long, after Wadler's "A prettier printer" (2003), as the program Prettier
-- does it.
--
-- pretty(doc) -> text, marks. marks: { line, column, at }[], both from 0, columns in units of UTF-16: where in the text what
--   comes from the byte `at` of the source begins
-- A doc is a text without line ends, a list of docs, or one of
--   { line = " " }: that text, or a new line if the group around it is broken. { hard = true }: always a new line
--   { indent = doc }. { group = doc }: broken only if it doesn't fit on the line
--   { flat = doc, full = doc }: the first if it fits on the line, else the second
--   { broken = text }: only there if the group around it is broken. { mark = at }
local WIDTH, TAB = 110, 4

local pretty = {}

-- The length in units of UTF-16.
local function units(text)
	local _, others = text:gsub("[\128-\191]", "")
	local _, pairs_of_two = text:gsub("[\240-\247]", "")
	return #text - others + pairs_of_two
end
pretty.units = units

-- Whether these, the last first, fit into the room up to the next new line.
local function fits(room, first, rest)
	local waiting, index = { first }, #rest
	while room >= 0 do
		local one = table.remove(waiting)
		if not one then
			if index == 0 then
				return true
			end
			one, index = rest[index], index - 1
		end
		local doc, is_flat = one[1], one[2]
		if type(doc) == "string" then
			room = room - units(doc)
		elseif doc.line then
			if not is_flat then
				return true
			end
			room = room - #doc.line
		elseif doc.hard then
			return not is_flat
		elseif doc.indent then
			waiting[#waiting + 1] = { doc.indent, is_flat }
		elseif doc.group then
			waiting[#waiting + 1] = { doc.group, is_flat }
		elseif doc.flat then
			waiting[#waiting + 1] = { is_flat and doc.flat or doc.full, is_flat }
		elseif not doc.broken and not doc.mark then
			for at = #doc, 1, -1 do
				waiting[#waiting + 1] = { doc[at], is_flat }
			end
		end
	end
	return false
end

function pretty.print(doc)
	local out, marks = {}, {}
	local line, column, width, is_new = 0, 0, 0, true
	-- { doc, is_flat, depth }
	local waiting = { { doc, false, 0 } }
	local function put(text)
		out[#out + 1] = text
		column, width = column + units(text), width + units(text)
	end
	while #waiting > 0 do
		local one = table.remove(waiting)
		local is_flat, depth = one[2], one[3]
		doc = one[1]
		if type(doc) == "string" then
			if is_new and doc ~= "" then
				out[#out + 1] = ("\t"):rep(depth)
				column, width, is_new = depth, depth * TAB, false
			end
			put(doc)
		elseif doc.line and is_flat then
			put(doc.line)
		elseif doc.line or doc.hard then
			out[#out + 1] = "\n"
			line, column, width, is_new = line + 1, 0, 0, true
		elseif doc.indent then
			waiting[#waiting + 1] = { doc.indent, is_flat, depth + 1 }
		elseif doc.group then
			local room = WIDTH - (is_new and depth * TAB or width)
			waiting[#waiting + 1] = { doc.group, is_flat or fits(room, { doc.group, true }, waiting), depth }
		elseif doc.flat then
			local room = WIDTH - (is_new and depth * TAB or width)
			local does_fit = is_flat or fits(room, { doc.flat, true }, waiting)
			waiting[#waiting + 1] = { does_fit and doc.flat or doc.full, does_fit, depth }
		elseif doc.broken then
			if not is_flat then
				put(doc.broken)
			end
		elseif doc.mark then
			marks[#marks + 1] = { line, is_new and depth or column, doc.mark }
		else
			for at = #doc, 1, -1 do
				waiting[#waiting + 1] = { doc[at], is_flat, depth }
			end
		end
	end
	return table.concat(out), marks
end

return pretty
