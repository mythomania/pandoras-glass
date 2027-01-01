-- The operator dictionary of MathML Core, and the direction in which operators stretch.
--
-- The lists come from operator-dictionary.json in the Web Platform Tests (mathml/support), which is generated from MathML Core, appendix B.
-- The directions are in B.3.
local utf8 = require("unicode.utf8")

local M = {}

-- left_space, right_space: in 1/18 em.
--: Properties = { left_space = Number, right_space = Number, is_stretchy = Boolean, is_symmetric = Boolean, is_large = Boolean, has_movable_limits = Boolean }

local DEFAULT_PROPERTIES = { left_space = 5, right_space = 5, is_stretchy = false, is_symmetric = false, is_large = false, has_movable_limits = false }
--: is(DEFAULT_PROPERTIES, Properties)

-- ranges: hexadecimal code points. words: operators of several characters.
--: Category = { form = String, properties = Properties, ranges = String, words = String }
local function create_category(form, left_space, right_space, flags, ranges, words)
	--: is(form, String); is(left_space, Number); is(right_space, Number); is(flags, String)
	--: is(ranges, String); is(words, String)
	--: returns(Category)
	local properties = { left_space = left_space, right_space = right_space, is_stretchy = flags:find("stretchy", 1, true) ~= nil, is_symmetric = flags:find("symmetric", 1, true) ~= nil,
		is_large = flags:find("large", 1, true) ~= nil, has_movable_limits = flags:find("movable", 1, true) ~= nil }
	--: is(properties, Properties)
	return { form = form, properties = properties, ranges = ranges, words = words }
end

local CATEGORIES = {
	create_category("postfix", 0, 0, "", "0021-0022 0025-0027 0060 00A8 00B0 00B2-00B4 00B8-00B9 02CA-02CB 02D8-02DA 02DD 0311 2019-201B 201D-201F 2032-2037 2057 20DB-20DC 23CD", "!! ++ -- ||"),
	create_category("prefix", 0, 0, "", "0021 002B 002D 00AC 00B1 2018 201C 2200-2201 2203-2204 2207 2212-2213 221F-2222 2234-2235 223C 22BE-22BF 2310 2319 2795-2796 27C0 299B-29AF 2AEC-2AED", "||"),
	create_category("infix", 5, 5, "", "003C-003E 007C 2196-2199 21AF 21B6-21B8 21BA-21BB 21D6-21D9 21F1-21F2 2208-220D 221D 2223-2226 2237 2239-223E 2241-228B 228F-2292 229C 22A2-22A3 22A6-22B8 22C8 22CD " ..
		"22D0-22D1 22D4-22ED 22F2-22FF 2301 237C 238B 2798 279A 27A7 27B2 27B4 27B6-27B7 27B9 27C2 27F2-27F3 2921-2933 2938-2941 2976-297B 2981-2982 29B6-29B7 29B9 29C0-29C1 " ..
		"29CE-29D3 29DF 29E1 29E3-29E6 29F4 2A66-2ADA 2ADE-2AEB 2AEE 2AF2-2AF5 2AF7-2AFA 2B00-2B03 2B08-2B0B 2B3F 2B4D-2B4F 2B5A-2B5F 2B66-2B69 2B6E-2B6F 2B76-2B79 2B88-2B8F " ..
		"2B94 2BB0-2BB7 2BD1", "!= *= += -= -> // /= := <= == >= ||"),
	create_category("infix", 3, 3, "", "0025 002A 002E 003F-0040 005E 00B7 00D7 2022 2043 2217-2219 2240 2297 2299-229B 22A0-22A1 22BA 22C4-22C7 22C9-22CC 2305-2306 27CB 27CD 29C6-29C8 29D4-29D7 29E2 " ..
		"2A1D-2A1E 2A2F-2A37 2A3B-2A3D 2A3F 2A50 2A64-2A65 2ADC-2ADD 2AFE", "** <>"),
	create_category("infix", 4, 4, "", "002B 002D 002F 00B1 00F7 2044 2212-2216 2227-222A 2236 2238 228C-228E 2293-2296 2298 229D-229F 22BB-22BD 22CE-22CF 22D2-22D3 2795-2797 29B8 29BC 29C4-29C5 29F5-29FB " ..
		"2A1F-2A2E 2A38-2A3A 2A3E 2A40-2A4F 2A51-2A63 2ADB 2AF6 2AFB 2AFD", "&&"),
	create_category("prefix", 0, 0, "stretchy symmetric", "0028 005B 007B-007C 2016 2308 230A 2329 2772 27E6 27E8 27EA 27EC 27EE 2980 2983 2985 2987 2989 298B 298D 298F 2991 2993 2995 2997 2999 29D8 29DA 29FC", ""),
	create_category("postfix", 0, 0, "stretchy symmetric", "0029 005D 007C-007D 2016 2309 230B 232A 2773 27E7 27E9 27EB 27ED 27EF 2980 2984 2986 2988 298A 298C 298E 2990 2992 2994 2996 2998-2999 29D9 29DB 29FD", ""),
	create_category("infix", 0, 3, "", "002C 003A-003B", ""),
	create_category("infix", 0, 0, "", "005C 005F 2061-2064 2206", ""),
	create_category("postfix", 0, 0, "stretchy", "005E-005F 007E 00AF 02C6-02C7 02C9 02CD 02DC 02F7 0302 203E 2322-2323 23B4-23B5 23DC-23E1 1EEF0-1EEF1", ""),
	create_category("prefix", 3, 0, "", "2145-2146 2202 221A-221C", ""),
	create_category("infix", 5, 5, "stretchy", "2190-2195 219A-21AE 21B0-21B5 21B9 21BC-21D5 21DA-21F0 21F3-21FF 2794 2799 279B-27A1 27A5-27A6 27A8-27AF 27B1 27B3 27B5 27B8 27BA-27BE 27F0-27F1 27F4-27FF 2900-2920 " ..
		"2934-2937 2942-2975 297C-297F 2B04-2B07 2B0C-2B11 2B30-2B3E 2B40-2B4C 2B60-2B65 2B6A-2B6D 2B70-2B73 2B7A-2B7D 2B80-2B87 2B95 2BA0-2BAF 2BB8", ""),
	create_category("prefix", 3, 3, "symmetric large movable", "220F-2211 22C0-22C3 2A00-2A0A 2A1D-2A1E 2AFC 2AFF", ""),
	create_category("prefix", 3, 3, "symmetric large", "222B-2233 2A0B-2A1C", ""),
}
--: is(CATEGORIES, List(Category))

local HORIZONTAL_RANGES = "003D 005E-005F 007E 00AF 02C6-02C7 02C9 02CD 02DC 02F7 0302 0332 203E 20D0-20D1 20D6-20D7 20E1 2190 2192 2194 2198-219E 21A0 21A2-21A4 21A6 21A9-21AE 21B4 21B9 " ..
		"21BC-21BD 21C0-21C1 21C4 21C6-21C7 21C9 21CB-21D0 21D2 21D4 21DA-21DD 21E0 21E2 21E4-21E6 21E8 21F0 21F4 21F6-21FF 2322-2323 23B4-23B5 23DC-23E1 2500 2794 2799 " ..
		"279B-27A1 27A5-27A6 27A8-27AF 27B1 27B3 27B5 27B8 27BA-27BE 27F4-27FF 2900-2907 290C-2911 2914-2920 2942-2948 294A-294B 294E 2950 2952-2953 2956-2957 295A-295B " ..
		"295E-295F 2962 2964 2966-296D 2970-2975 297C-297D 2B04-2B05 2B0C 2B30-2B3E 2B40-2B4C 2B60 2B62 2B64 2B6A 2B6C 2B70 2B72 2B7A 2B7C 2B80 2B82 2B84 2B86 2B95 FE35-FE38 " ..
		"1EEF0-1EEF1"

local function for_each_code_point(ranges, on_code_point)
	--: is(ranges, String); is(on_code_point, Function({ Number }, {}))
	--: returns()
	for first_hex, last_hex in ranges:gmatch("(%x+)%-?(%x*)") do
		local first_code_point = tonumber(first_hex, 16) or 0
		for code_point = first_code_point, tonumber(last_hex, 16) or first_code_point do on_code_point(code_point) end
	end
end

-- The keys are such as "infix +".
local properties_by_form_and_text = {}
--: is(properties_by_form_and_text, Map(String, Properties))
for _, listed_category in ipairs(CATEGORIES) do
	for_each_code_point(listed_category.ranges, function(code_point) properties_by_form_and_text[listed_category.form .. " " .. utf8.encode_code_point(code_point)] = listed_category.properties end)
	for word in listed_category.words:gmatch("%S+") do properties_by_form_and_text[listed_category.form .. " " .. word] = listed_category.properties end
end
local is_horizontal = {}
--: is(is_horizontal, Set(Number))
for_each_code_point(HORIZONTAL_RANGES, function(code_point) is_horizontal[code_point] = true end)

-- form: "prefix", "infix" or "postfix".
-- is_form_explicit: whether the attribute `form` says so. If not, the form was derived from the position, and the other forms are tried
-- too.
function M.get_properties(text, form, is_form_explicit)
	--: is(text, String); is(form, String); is(is_form_explicit, Boolean)
	--: returns(Properties)
	local properties = properties_by_form_and_text[form .. " " .. text]
	if not properties and not is_form_explicit then properties = properties_by_form_and_text["infix " .. text] or properties_by_form_and_text["postfix " .. text] or properties_by_form_and_text["prefix " .. text] end
	return properties or DEFAULT_PROPERTIES
end

-- Returns nil if the dictionary doesn't have the operator in this form.
function M.find_properties(text, form)
	--: is(text, String); is(form, String)
	--: returns(Optional(Properties))
	return properties_by_form_and_text[form .. " " .. text]
end

function M.is_horizontally_stretchy(code_point)
	--: is(code_point, Number)
	--: returns(Boolean)
	return is_horizontal[code_point] or false
end

return M
