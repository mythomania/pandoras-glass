-- Reads the files of the Unicode Character Database, for the tools here that make Lua data from it.
--
--   dofile(root .. "lua/unicode/from_ucd/ucd.lua")(folder) -> ucd. folder: files of one version, from https://www.unicode.org/Public/<version>/ucd/, all in it
--     itself; what is in extracted/ there may also be in such a folder here
--   ucd.version(name) -> the version that the first line of the file says, or "unknown". name: without .txt, as in all of these
--   ucd.rows(name) -> an iterator over the lines with data: the fields of each, without the spaces around them and the comment
--   ucd.ranges(name, property) -> a list of { first, last, value }, in the order of the file. property?: only the lines "range; property; value" of this one.
--     Their value is true if the property is one that code points just have
--   ucd.values(name, default, property) -> the value of each code point, from 0: of ranges, else what the file says of those that are missing, else default
--
--   ucd.list(items, per_line, indentation) -> numbers or texts as the lines of a Lua table
local LAST = 0x10FFFF

return function(folder)
	local ucd = {}

	local function lines(name)
		local file = io.open(folder .. "/" .. name .. ".txt", "rb") or assert(io.open(folder .. "/extracted/" .. name .. ".txt", "rb"))
		return file:lines()
	end

	local function fields_of(text)
		local fields = {}
		for field in (text .. ";"):gmatch("%s*([^;]-)%s*;") do fields[#fields + 1] = field end
		return fields
	end

	local function range_of(fields, property)
		local first, last = (fields[1] or ""):match("^(%x+)%.*(%x*)$")
		if not first or property and fields[2] ~= property then return nil end
		return { first = tonumber(first, 16), last = tonumber(last ~= "" and last or first, 16), value = fields[property and 3 or 2] or true }
	end

	function ucd.version(name) return lines(name)():match("%-(%d+%.%d+%.%d+)%.txt") or "unknown" end

	function ucd.rows(name)
		local next_line = lines(name)
		return function()
			for line in next_line do
				local text = line:match("^[^#]*")
				if text:find("%S") then return fields_of(text) end
			end
		end
	end

	function ucd.ranges(name, property)
		local ranges = {}
		for fields in ucd.rows(name) do ranges[#ranges + 1] = range_of(fields, property) end
		return ranges
	end

	function ucd.values(name, default, property)
		local values = {}
		for cp = 0, LAST do values[cp] = default end
		local function set(range)
			for cp = range.first, range.last do values[cp] = range.value end
		end
		for line in lines(name) do
			local missing = line:match("^#%s*@missing:%s*([^#]*)")
			local range = missing and range_of(fields_of(missing), property)
			if range then set(range) end
		end
		for _, range in ipairs(ucd.ranges(name, property)) do set(range) end
		return values
	end

	function ucd.list(items, per_line, indentation)
		local out = {}
		for i = 1, #items, per_line do
			out[#out + 1] = indentation .. table.concat(items, ", ", i, math.min(i + per_line - 1, #items)) .. ","
		end
		return table.concat(out, "\n")
	end

	return ucd
end
