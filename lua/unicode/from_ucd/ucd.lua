-- Reads files of the Unicode Character Database, for the scripts that generate Lua data from them.
--
--   local ucd = dofile(root .. "lua/unicode/from_ucd/ucd.lua")(folder)
--
-- folder: Contains the files of one version from https://www.unicode.org/Public/<version>/ucd/, without their subfolders. Only the files
-- from extracted/ can also be in a subfolder with this name.
--
-- The functions take file names without ".txt".
local MAX_CODE_POINT = 0x10FFFF

return function(folder)
	local ucd = {}

	local function read_lines(file_name)
		local file = io.open(folder .. "/" .. file_name .. ".txt", "rb") or assert(io.open(folder .. "/extracted/" .. file_name .. ".txt", "rb"))
		return file:lines()
	end

	local function split_fields(text)
		local fields = {}
		for field in (text .. ";"):gmatch("%s*([^;]-)%s*;") do fields[#fields + 1] = field end
		return fields
	end

	local function range_from_fields(fields, property)
		local first_digits, last_digits = (fields[1] or ""):match("^(%x+)%.*(%x*)$")
		if not first_digits or property and fields[2] ~= property then return nil end
		return {
			first_code_point = tonumber(first_digits, 16), last_code_point = tonumber(last_digits ~= "" and last_digits or first_digits, 16),
			value = fields[property and 3 or 2] or true,
		}
	end

	-- Returns the Unicode version in the first line of a file, or "unknown".
	function ucd.read_version(file_name) return read_lines(file_name)():match("%-(%d+%.%d+%.%d+)%.txt") or "unknown" end

	-- Returns an iterator over the lines with data. It returns the list of fields, without the spaces around them and without comments.
	function ucd.iterate_rows(file_name)
		local next_line = read_lines(file_name)
		return function()
			for line in next_line do
				local text = line:match("^[^#]*")
				if text:find("%S") then return split_fields(text) end
			end
		end
	end

	-- Returns a list of { first_code_point, last_code_point, value }, in the order of the file.
	-- property: Only read lines of the form "range; property; value". The value is true for binary properties. If nil, the lines have the
	-- form "range; value".
	function ucd.read_ranges(file_name, property)
		local ranges = {}
		for fields in ucd.iterate_rows(file_name) do ranges[#ranges + 1] = range_from_fields(fields, property) end
		return ranges
	end

	-- Returns the value of each code point by its number. Code points that the file doesn't list have the value of its "@missing" lines, or
	-- else
	-- default_value. property: As in read_ranges.
	function ucd.read_values(file_name, default_value, property)
		local values = {}
		for code_point = 0, MAX_CODE_POINT do values[code_point] = default_value end
		local function set_range(range)
			for code_point = range.first_code_point, range.last_code_point do values[code_point] = range.value end
		end
		for line in read_lines(file_name) do
			local missing_text = line:match("^#%s*@missing:%s*([^#]*)")
			local range = missing_text and range_from_fields(split_fields(missing_text), property)
			if range then set_range(range) end
		end
		for _, range in ipairs(ucd.read_ranges(file_name, property)) do set_range(range) end
		return values
	end

	-- Returns the items as lines of a Lua table.
	function ucd.format_items(items, items_per_line, indentation)
		local lines = {}
		for index = 1, #items, items_per_line do
			lines[#lines + 1] = indentation .. table.concat(items, ", ", index, math.min(index + items_per_line - 1, #items)) .. ","
		end
		return table.concat(lines, "\n")
	end

	return ucd
end
