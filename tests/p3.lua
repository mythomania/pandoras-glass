-- An ICC profile of Display P3: that of sRGB (media.profiles) with other colorants, adapted to D50.
local function number(value) value = math.floor(value * 65536 + 0.5) % 2 ^ 32 return string.char(math.floor(value / 2 ^ 24), math.floor(value / 65536) % 256, math.floor(value / 256) % 256, value % 256) end
local out = require("media.profiles").srgb()
for _, one in ipairs({ { 0.43607, 0.22249, 0.01392, 0.51512, 0.24120, -0.00105 }, { 0.38515, 0.71687, 0.09708, 0.29198, 0.69225, 0.04189 }, { 0.14307, 0.06061, 0.71410, 0.15710, 0.06657, 0.78407 } }) do
	local from, to = out:find(number(one[1]) .. number(one[2]) .. number(one[3]), 1, true)
	out = out:sub(1, from - 1) .. number(one[4]) .. number(one[5]) .. number(one[6]) .. out:sub(to + 1)
end
return out
