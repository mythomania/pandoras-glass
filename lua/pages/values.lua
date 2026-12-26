-- The values of CSS that several properties have in common: lengths, colors, numbers.
--
--   values.length(words, o) -> a Sum, or nil if it isn't one that we know. o: which kinds are allowed
--   values.color(words) -> a Color, or nil. Of HTML's old attributes: values.old_color(text), or nil
--   values.word(words) -> the only word of a value, small, or nil. values.parts(words) -> what stands between the spaces, each as words
--   values.at(sum, making) -> a Length, for an element
--   values.is_wrong(name, words) -> whether no browser takes this as the value of a property. If that isn't certain, it's false
local css = require("pages.css")
local known_values = require("pages.known_values")

local M = {}

--: local Word = css.Word
-- What a length is made of, by unit: "px", "%", "em", "rem", "ch", "ex", "vw", "vh". All others come down to these. For a plain number in calc(): "".
--: Sum = Map(String, Number)
-- percent: of what the property says.
--: Length = { px = Number, percent = Number }
-- What a length needs to know: the size of the text, of that of the root and how large what is seen is. zero: how wide "0" is, in heights of the text
--: Scale = { font = Number, root = Number, w = Number, h = Number, zero = Number }
-- argb: nil: the color of the text, or one of those that go by whether the page is light or dark: "canvas", "canvastext" or "linktext"; or "body": that of its text.
--: Color = { argb = Optional(Number), system = Optional(String) }
--: Kinds = { percent = Optional(Boolean), negative = Optional(Boolean), number = Optional(Boolean), old = Optional(Boolean) }

local floor, max, min = math.floor, math.max, math.min

-- CSS Values 4, 6: how many of the second one of the first is.
local UNITS = { px = { "px", 1 }, cm = { "px", 96 / 2.54 }, mm = { "px", 96 / 25.4 }, q = { "px", 96 / 101.6 }, ["in"] = { "px", 96 }, pt = { "px", 96 / 72 }, pc = { "px", 16 },
	em = { "em", 1 }, __qem = { "em", 1 }, rem = { "rem", 1 }, ch = { "ch", 1 }, vw = { "vw", 1 }, vh = { "vh", 1 }, ["%"] = { "%", 1 } }
--: is(UNITS, Map(String, { String, Number }))
-- Those that browsers know besides.
local OTHER_UNITS = {}
--: is(OTHER_UNITS, Set(String))
for one in ("ex ic cap lh rlh rex rch ric rcap vmin vmax vi vb svw svh svi svb svmin svmax lvw lvh lvi lvb lvmin lvmax dvw dvh dvi dvb dvmin dvmax cqw cqh cqi cqb cqmin cqmax deg rad grad turn s ms hz khz dpi dpcm dppx x fr"):gmatch("%S+") do OTHER_UNITS[one] = true end

function M.word(words)
	--: is(words, List(Word))
	local one = words[1]
	if one and #words == 1 and one.kind == "ident" then return one.text:lower() end
	return nil
end
--: is_function(M.word, { List(Word) }, { Optional(String) })

function M.parts(words)
	--: is(words, List(Word))
	return css.split(words, "space")
end
--: is_function(M.parts, { List(Word) }, { List(List(Word)) })

local function added(a, b, sign)
	--: is(a, Sum); is(b, Sum); is(sign, Number)
	local out = {}
	--: is(out, Sum)
	for unit, value in pairs(a) do out[unit] = value end
	for unit, value in pairs(b) do out[unit] = (out[unit] or 0) + sign * value end
	return out
end
--: is_function(added, { Sum, Sum, Number }, { Sum })
local function times(a, by)
	--: is(a, Sum); is(by, Number)
	local out = {}
	--: is(out, Sum)
	for unit, value in pairs(a) do out[unit] = value * by end
	return out
end
--: is_function(times, { Sum, Number }, { Sum })
-- What a sum is if it is a plain number.
local function plain(a)
	--: is(a, Sum)
	for unit in pairs(a) do if unit ~= "" then return nil end end
	return a[""] or 0
end
--: is_function(plain, { Sum }, { Optional(Number) })

-- Whether lengths and plain numbers aren't added to each other.
local function fits(a, b)
	--: is(a, Sum); is(b, Sum)
	return (plain(a) ~= nil) == (plain(b) ~= nil)
end

local sum

local function value_at(words, at)
	--: is(words, List(Word)); is(at, Number)
	local word = words[at]
	if not word then return nil, at end
	if word.kind == "number" then return { [""] = word.number }, at + 1
	elseif word.kind == "percent" then return { ["%"] = word.number }, at + 1
	elseif word.kind == "dimension" then
		local unit = UNITS[word.unit]
		if not unit then return nil, at end
		return { [unit[1]] = word.number * unit[2] }, at + 1
	elseif word.kind == "(" or word.kind == "function" and (word.text == "calc" or word.text == "-webkit-calc") then
		local inside, after = css.group(words, at)
		return sum(css.trimmed(inside)), after
	end
	return nil, at
end
--: is_function(value_at, { List(Word), Number }, { Optional(Sum), Number })

local function sign_at(words, at)
	--: is(words, List(Word)); is(at, Number)
	local word = words[at]
	local is_spaced = word ~= nil and word.kind == "space"
	if is_spaced then at = at + 1 end
	word = words[at]
	return word and word.kind or "", at, is_spaced
end

function sum(words)
	--: is(words, List(Word))
	local function product(at)
		--: is(at, Number)
		local left, next_at = value_at(words, at)
		while left do
			local sign, sign_is_at = sign_at(words, next_at)
			if sign ~= "*" and sign ~= "/" then break end
			local after = words[sign_is_at + 1]
			local right, past = value_at(words, after and after.kind == "space" and sign_is_at + 2 or sign_is_at + 1)
			if not right then return nil, at end
			local a, b = plain(left), plain(right)
			if sign == "*" and b then left = times(left, b) elseif sign == "*" and a then left = times(right, a) elseif sign == "/" and b and b ~= 0 then left = times(left, 1 / b) else return nil, at end
			next_at = past
		end
		return left, next_at
	end
	--: is_function(product, { Number }, { Optional(Sum), Number })
	local all, at = product(1)
	while all and at <= #words do
		local sign, sign_is_at, is_spaced = sign_at(words, at)
		local after = words[sign_is_at + 1]
		if sign == "" then break end
		if sign ~= "+" and sign ~= "-" or not is_spaced or not after or after.kind ~= "space" then return nil end
		local right, past = product(sign_is_at + 2)
		if not right or not fits(all, right) then return nil end
		all, at = added(all, right, sign == "+" and 1 or -1), past
	end
	return all
end
--: is_function(sum, { List(Word) }, { Optional(Sum) })

function M.length(words, o)
	--: is(words, List(Word)); is(o, Kinds)
	local word = words[1]
	if not word or #words > 1 and word.kind ~= "function" then return nil end
	if word.kind == "(" then return nil end
	local found, after = value_at(words, 1)
	if not found or after <= #words then return nil end
	local number = plain(found)
	if number then
		if o.number then return found end
		-- Only 0 needs no unit; in old pages, other numbers are pixels.
		if word.kind == "function" or number ~= 0 and not o.old then return nil end
		found = { px = number }
		--: is(found, Sum)
	end
	if found["%"] and not o.percent then return nil end
	if not o.negative and word.kind ~= "function" then
		for _, value in pairs(found) do if value < 0 then return nil end end
	end
	return found
end
--: is_function(M.length, { List(Word), Kinds }, { Optional(Sum) })

function M.at(all, scale)
	--: is(all, Sum); is(scale, Scale)
	return { px = (all.px or 0) + (all.em or 0) * scale.font + (all.rem or 0) * scale.root + (all.ch or 0) * scale.font * scale.zero + (all.vw or 0) * scale.w / 100 + (all.vh or 0) * scale.h / 100,
		percent = all["%"] or 0 }
end
--: is_function(M.at, { Sum, Scale }, { Length })

-- Colors ------------------------------------------------------------------------------------------------------------------

-- CSS Color 4, 6.1.
local NAMED = {}
--: is(NAMED, Map(String, Number))
for name, code in ([[aliceblue f0f8ff antiquewhite faebd7 aqua 00ffff aquamarine 7fffd4 azure f0ffff beige f5f5dc bisque ffe4c4 black 000000 blanchedalmond ffebcd blue 0000ff blueviolet 8a2be2 brown a52a2a
	burlywood deb887 cadetblue 5f9ea0 chartreuse 7fff00 chocolate d2691e coral ff7f50 cornflowerblue 6495ed cornsilk fff8dc crimson dc143c cyan 00ffff darkblue 00008b darkcyan 008b8b darkgoldenrod b8860b
	darkgray a9a9a9 darkgreen 006400 darkgrey a9a9a9 darkkhaki bdb76b darkmagenta 8b008b darkolivegreen 556b2f darkorange ff8c00 darkorchid 9932cc darkred 8b0000 darksalmon e9967a darkseagreen 8fbc8f
	darkslateblue 483d8b darkslategray 2f4f4f darkslategrey 2f4f4f darkturquoise 00ced1 darkviolet 9400d3 deeppink ff1493 deepskyblue 00bfff dimgray 696969 dimgrey 696969 dodgerblue 1e90ff firebrick b22222
	floralwhite fffaf0 forestgreen 228b22 fuchsia ff00ff gainsboro dcdcdc ghostwhite f8f8ff gold ffd700 goldenrod daa520 gray 808080 green 008000 greenyellow adff2f grey 808080 honeydew f0fff0 hotpink ff69b4
	indianred cd5c5c indigo 4b0082 ivory fffff0 khaki f0e68c lavender e6e6fa lavenderblush fff0f5 lawngreen 7cfc00 lemonchiffon fffacd lightblue add8e6 lightcoral f08080 lightcyan e0ffff lightgoldenrodyellow
	fafad2 lightgray d3d3d3 lightgreen 90ee90 lightgrey d3d3d3 lightpink ffb6c1 lightsalmon ffa07a lightseagreen 20b2aa lightskyblue 87cefa lightslategray 778899 lightslategrey 778899 lightsteelblue b0c4de
	lightyellow ffffe0 lime 00ff00 limegreen 32cd32 linen faf0e6 magenta ff00ff maroon 800000 mediumaquamarine 66cdaa mediumblue 0000cd mediumorchid ba55d3 mediumpurple 9370db mediumseagreen 3cb371
	mediumslateblue 7b68ee mediumspringgreen 00fa9a mediumturquoise 48d1cc mediumvioletred c71585 midnightblue 191970 mintcream f5fffa mistyrose ffe4e1 moccasin ffe4b5 navajowhite ffdead navy 000080
	oldlace fdf5e6 olive 808000 olivedrab 6b8e23 orange ffa500 orangered ff4500 orchid da70d6 palegoldenrod eee8aa palegreen 98fb98 paleturquoise afeeee palevioletred db7093 papayawhip ffefd5 peachpuff ffdab9
	peru cd853f pink ffc0cb plum dda0dd powderblue b0e0e6 purple 800080 rebeccapurple 663399 red ff0000 rosybrown bc8f8f royalblue 4169e1 saddlebrown 8b4513 salmon fa8072 sandybrown f4a460 seagreen 2e8b57
	seashell fff5ee sienna a0522d silver c0c0c0 skyblue 87ceeb slateblue 6a5acd slategray 708090 slategrey 708090 snow fffafa springgreen 00ff7f steelblue 4682b4 tan d2b48c teal 008080 thistle d8bfd8
	tomato ff6347 turquoise 40e0d0 violet ee82ee wheat f5deb3 white ffffff whitesmoke f5f5f5 yellow ffff00 yellowgreen 9acd32]]):gmatch("(%a+)%s+(%x+)") do NAMED[name] = 0xFF000000 + (tonumber(code, 16) or 0) end

local function byte_of(value) return floor(max(0, min(value, 255)) + 0.5) end

function M.argb(red, green, blue, solid)
	return byte_of(solid * 255) * 0x1000000 + byte_of(red) * 0x10000 + byte_of(green) * 0x100 + byte_of(blue)
end

local function of_hex(text)
	--: is(text, String)
	if text:find("%X") then return nil end
	if #text == 3 or #text == 4 then text = text:gsub(".", "%0%0") end
	if #text == 6 then return 0xFF000000 + (tonumber(text, 16) or 0) end
	if #text ~= 8 then return nil end
	return (tonumber(text:sub(7), 16) or 0) * 0x1000000 + (tonumber(text:sub(1, 6), 16) or 0)
end
--: is_function(of_hex, { String }, { Optional(Number) })

-- hue: in turns.
local function of_hue(hue, saturation, lightness)
	local function part(n)
		local k = (n + hue * 12) % 12
		return lightness - saturation * min(lightness, 1 - lightness) * max(-1, min(k - 3, 9 - k, 1))
	end
	return part(0) * 255, part(8) * 255, part(4) * 255
end

local TURNS = { deg = 360, grad = 400, rad = 2 * math.pi, turn = 1 }
--: is(TURNS, Map(String, Number))

local function of_function(name, words)
	--: is(name, String); is(words, List(Word))
	local numbers, kinds, commas, slashes = {}, {}, 0, 0
	--: is(numbers, List(Number)); is(kinds, List(String))
	local slash_after = 0
	for _, word in ipairs(words) do
		local kind = word.kind
		if kind == "number" or kind == "percent" or kind == "dimension" then
			local turn = TURNS[word.unit]
			if kind == "dimension" and not turn then return nil end
			numbers[#numbers + 1], kinds[#kinds + 1] = kind == "dimension" and word.number / (turn or 1) or word.number, kind
		elseif kind == "ident" and word.text:lower() == "none" then numbers[#numbers + 1], kinds[#kinds + 1] = 0, "none"
		elseif kind == "," then commas = commas + 1
		elseif kind == "/" then slashes, slash_after = slashes + 1, #numbers
		elseif kind ~= "space" then return nil end
	end
	local a, b, c, solid = numbers[1], numbers[2], numbers[3], numbers[4] or 1
	if not a or not b or not c or #numbers > 4 then return nil end
	if commas > 0 then
		if commas ~= #numbers - 1 or slashes > 0 then return nil end
		for _, kind in ipairs(kinds) do if kind == "none" then return nil end end
	elseif slashes ~= (#numbers == 4 and 1 or 0) or slashes == 1 and slash_after ~= 3 then return nil end
	if kinds[4] == "percent" then solid = solid / 100 elseif kinds[4] == "dimension" then return nil end
	solid = max(0, min(solid, 1))
	if name == "rgb" or name == "rgba" then
		for i = 1, 3 do
			if kinds[i] == "dimension" or commas > 0 and kinds[i] ~= kinds[1] then return nil end
		end
		return M.argb(kinds[1] == "percent" and a * 2.55 or a, kinds[2] == "percent" and b * 2.55 or b, kinds[3] == "percent" and c * 2.55 or c, solid)
	end
	if kinds[1] == "percent" or kinds[2] == "dimension" or kinds[3] == "dimension" or commas > 0 and (kinds[2] ~= "percent" or kinds[3] ~= "percent") then return nil end
	local red, green, blue = of_hue((kinds[1] == "dimension" and a or a / 360) % 1, max(0, min(b / 100, 1)), max(0, min(c / 100, 1)))
	return M.argb(red, green, blue, solid)
end
--: is_function(of_function, { String, List(Word) }, { Optional(Number) })

function M.color(words)
	--: is(words, List(Word))
	local word = words[1]
	if not word then return nil end
	if word.kind == "function" then
		local inside, after = css.group(words, 1)
		if after <= #words or not (word.text == "rgb" or word.text == "rgba" or word.text == "hsl" or word.text == "hsla") then return nil end
		local argb = of_function(word.text, inside)
		return argb and { argb = argb } or nil
	end
	if #words > 1 then return nil end
	if word.kind == "hash" then
		local argb = of_hex(word.text)
		return argb and { argb = argb } or nil
	end
	local name = M.word(words)
	if not name then return nil end
	if name == "currentcolor" then return { argb = nil } end
	if name == "transparent" then return { argb = 0 } end
	if name == "canvas" or name == "canvastext" or name == "linktext" then return { system = name } end
	if name == "-internal-quirk-inherit" then return { system = "body" } end
	if name == "-webkit-link" then return { system = "linktext" } end
	local argb = NAMED[name]
	return argb and { argb = argb } or nil
end
--: is_function(M.color, { List(Word) }, { Optional(Color) })

-- The HTML standard, "rules for parsing a legacy color value".
function M.old_color(text)
	--: is(text, String)
	text = text:match("^[ \t\r\n\f]*(.-)[ \t\r\n\f]*$") or ""
	if text == "" or text:lower() == "transparent" then return nil end
	local named = NAMED[text:lower()]
	if named then return named end
	if text:find("^#%x%x%x$") then return of_hex(text:sub(2)) end
	-- What isn't in the first plane of Unicode counts as two zeros, every other sign that is no hex digit as one.
	text = text:gsub("[\240-\244][\128-\191]*", "00"):sub(1, 512)
	local out, count = {}, 0
	--: is(out, List(String))
	for one in text:gmatch("[%z\1-\127\194-\239][\128-\191]*") do
		count = count + 1
		if count > 128 then break end
		out[count] = one
	end
	if out[1] == "#" then table.remove(out, 1) end
	for i, one in ipairs(out) do if not one:find("^%x$") then out[i] = "0" end end
	while #out == 0 or #out % 3 ~= 0 do out[#out + 1] = "0" end
	local size, digits = #out / 3, table.concat(out)
	local parts = { digits:sub(1, size), digits:sub(size + 1, 2 * size), digits:sub(2 * size + 1) }
	if size > 8 then for i, one in ipairs(parts) do parts[i] = one:sub(-8) end end
	while #(parts[1] or "") > 2 do
		local all_zero = true
		for _, one in ipairs(parts) do all_zero = all_zero and one:sub(1, 1) == "0" end
		if not all_zero then break end
		for i, one in ipairs(parts) do parts[i] = one:sub(2) end
	end
	local value = 0
	for _, one in ipairs(parts) do value = value * 256 + (tonumber(one:sub(1, 2), 16) or 0) end
	return 0xFF000000 + value
end
--: is_function(M.old_color, { String }, { Optional(Number) })

-- What a single word is called in pages.known_values; nil if it's of a kind that wasn't asked for.
local function kind_of(word)
	--: is(word, Word)
	local kind, number = word.kind, word.number
	if kind == "ident" then return word.text:lower() end
	if kind == "number" then return number == 0 and "<zero>" or number < 0 and "<negative-number>" or number == math.floor(number) and "<number>" or nil end
	if kind == "percent" then return number < 0 and "<negative-percent>" or "<percent>" end
	if kind == "dimension" and UNITS[word.unit] then return number < 0 and "<negative>" or "<length>" end
	if kind == "hash" then return #word.text == 3 and "<color>" or nil end
	if kind == "string" then return "<string>" end
	return nil
end
--: is_function(kind_of, { Word }, { Optional(String) })

function M.is_wrong(name, words)
	--: is(name, String); is(words, List(Word))
	local first = words[1]
	if not first then return true end
	local depth = 0
	for _, word in ipairs(words) do
		local kind = word.kind
		if kind == "function" or kind == "(" then depth = depth + 1
		elseif kind == ")" then
			depth = depth - 1
			if depth < 0 then return true end
		elseif kind == "bad" or kind == "=" or depth == 0 and (kind == ":" or kind == "!" or kind == "{" or kind == "}" or kind == "]") then return true
		elseif kind == "dimension" and not UNITS[word.unit] and not OTHER_UNITS[word.unit] then return true end
	end
	local taken, own = known_values.taken[name], kind_of(first)
	return #words == 1 and taken ~= nil and own ~= nil and known_values.asked[own] == true and not taken[own]
end
--: is_function(M.is_wrong, { String, List(Word) }, { Boolean })

return M
