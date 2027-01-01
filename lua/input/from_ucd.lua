-- Writes lua/input/compose_data.lua, the Unicode data for dead keys without a Compose sequence (input.compose):
--
--   bin/luajit lua/input/from_ucd.lua UCD [OUTPUT-FILE]
--
-- UCD: A folder with UnicodeData.txt, CompositionExclusions.txt, DerivedGeneralCategory.txt (published in the folder extracted) and
-- Scripts.txt, all of the same version. See ucd.lua.
--
-- The tables that it writes:
--   combining_classes: Runs of code points with the same Canonical_Combining_Class other than 0: the first one, their number, the class.
--   decompositions: A code point, the length of its canonical decomposition, and the code points of the decomposition. These can be
--     decomposable themselves, as in UnicodeData.txt.
--   compositions: The first code point, the second one, and the one that NFC combines them to. Leaves out Full_Composition_Exclusion:
--     CompositionExclusions.txt, decompositions to one code point, and decompositions that start with a non-starter (UAX #15).
--   letter_ranges, greek_ranges: The first and the last code point of ranges with General_Category L*, and with Script=Greek.
local root = arg[0]:match("^(.*)lua/input/[^/]*$")
local formatted = loadfile(root .. "lua/pdog/formatted_text.lua")(root .. ".")
local ucd = dofile(root .. "lua/unicode/from_ucd/ucd.lua")(assert(arg[1], "lua/input/from_ucd.lua UCD [OUTPUT-FILE]"))
local output_path = arg[2] or root .. "lua/input/compose_data.lua"

-- Returns the ranges whose value is wanted, sorted, and with adjacent ones merged.
local function format_ranges(name, is_wanted)
	local wanted_ranges, merged_ranges = {}, {}
	for _, range in ipairs(ucd.read_ranges(name)) do
		if is_wanted(range.value) then wanted_ranges[#wanted_ranges + 1] = range end
	end
	table.sort(wanted_ranges, function(a, b) return a.first_code_point < b.first_code_point end)
	for _, range in ipairs(wanted_ranges) do
		local previous_range = merged_ranges[#merged_ranges]
		if previous_range and range.first_code_point <= previous_range.last_code_point + 1 then
			previous_range.last_code_point = math.max(previous_range.last_code_point, range.last_code_point)
		else
			merged_ranges[#merged_ranges + 1] = range
		end
	end
	local range_texts = {}
	for position, range in ipairs(merged_ranges) do range_texts[position] = ("0x%x, 0x%x"):format(range.first_code_point, range.last_code_point) end
	return range_texts
end

-- UnicodeData.txt is sorted by code point.
local combining_classes, combining_class_runs, canonical_decompositions = {}, {}, {}
for fields in ucd.iterate_rows("UnicodeData") do
	local code_point, combining_class = tonumber(fields[1], 16), tonumber(fields[4])
	if combining_class ~= 0 then
		combining_classes[code_point] = combining_class
		local last_run = combining_class_runs[#combining_class_runs]
		if last_run and last_run.first_code_point + last_run.count == code_point and last_run.combining_class == combining_class then
			last_run.count = last_run.count + 1
		else
			combining_class_runs[#combining_class_runs + 1] = { first_code_point = code_point, count = 1, combining_class = combining_class }
		end
	end
	if fields[6] ~= "" and fields[6]:sub(1, 1) ~= "<" then
		local decomposed_code_points = {}
		for hexadecimal in fields[6]:gmatch("%x+") do decomposed_code_points[#decomposed_code_points + 1] = tonumber(hexadecimal, 16) end
		canonical_decompositions[#canonical_decompositions + 1] = { code_point = code_point, parts = decomposed_code_points }
	end
end
local is_excluded = {}
for fields in ucd.iterate_rows("CompositionExclusions") do is_excluded[tonumber(fields[1], 16)] = true end

local combining_class_items, decomposition_items, composable_decompositions, composition_items = {}, {}, {}, {}
for position, run in ipairs(combining_class_runs) do combining_class_items[position] = ("0x%x, %d, %d"):format(run.first_code_point, run.count, run.combining_class) end
for position, decomposition in ipairs(canonical_decompositions) do
	local code_point_texts = {}
	for part_position, code_point in ipairs(decomposition.parts) do code_point_texts[part_position] = ("0x%x"):format(code_point) end
	decomposition_items[position] = ("0x%x, %d, %s"):format(decomposition.code_point, #decomposition.parts, table.concat(code_point_texts, ", "))
	if #decomposition.parts == 2 and not combining_classes[decomposition.parts[1]] and not is_excluded[decomposition.code_point] then composable_decompositions[#composable_decompositions + 1] = decomposition end
end
table.sort(composable_decompositions, function(a, b)
	if a.parts[1] ~= b.parts[1] then return a.parts[1] < b.parts[1] end
	return a.parts[2] < b.parts[2]
end)
for position, decomposition in ipairs(composable_decompositions) do composition_items[position] = ("0x%x, 0x%x, 0x%x"):format(decomposition.parts[1], decomposition.parts[2], decomposition.code_point) end
local letter_ranges = format_ranges("DerivedGeneralCategory", function(value) return value:find("^L[ultmo]$") end)
local greek_ranges = format_ranges("Scripts", function(value) return value == "Greek" end)

local version = ucd.read_version("DerivedGeneralCategory")
local file = assert(io.open(output_path, "wb"))
file:write(formatted(table.concat({ "-- Generated by lua/input/from_ucd.lua from the Unicode Character Database ", version, ".\n",
	"-- Do not edit; the generator documents the tables.\nreturn {\n",
	'\tversion = "', version, '",\n',
	"\tcombining_classes = {\n", ucd.format_items(combining_class_items, 6, "\t"), "\n\t},\n",
	"\tdecompositions = {\n", ucd.format_items(decomposition_items, 5, "\t"), "\n\t},\n",
	"\tcompositions = {\n", ucd.format_items(composition_items, 5, "\t"), "\n\t},\n",
	"\tletter_ranges = {\n", ucd.format_items(letter_ranges, 8, "\t"), "\n\t},\n",
	"\tgreek_ranges = {\n", ucd.format_items(greek_ranges, 8, "\t"), "\n\t},\n}\n" })))
file:close()
print(output_path, #combining_class_items .. " runs of combining classes, " .. #decomposition_items .. " decompositions, " .. #composition_items .. " compositions, " .. #letter_ranges .. " letter ranges")
