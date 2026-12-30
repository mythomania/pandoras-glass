-- Numbers as texts, for comparing LuaJIT with what lua/annotated_lua/javascript makes of this.
--
-- run(seed, count, line) calls line with each of count random numbers in a few forms, and with seed 1 with the edges, too.
local M = {}

-- Powers of two. Below 1e-23 and from 1e53, LuaJIT sometimes rounds the last digit wrongly, so nothing random goes there.
local HIGHEST, LOWEST = 120, 74
local EDGES = { 0, -0, 1 / 0, -1 / 0, 0 / 0, -(0 / 0), 5e-324, 2.2250738585072014e-308, 1.7976931348623157e308, 0.1 + 0.2,
	1e13, 1e14, 1e15, 1e16, 1e17, 1e20, 1e21, 1e22, 1e100, 99999999999999, 99999999999999.5, 100000000000001, 9.99999999999995,
	0.1, 0.0001, 0.00001, 0.000099999999999999995, 0.000001, 0.0000001, 9007199254740993, 10000000000000.5, 10000000000001.5,
	1000000000000.25, 1000000000000.75, -2.5, 1 / 3, -2 / 3 }

function M.run(seed, count, line)
	--: is(seed, Number)
	--: is(count, Number)
	--: is(line, Function({ String }, {}))
	--: returns()
	local state = seed
	-- A whole number from 0 to below - 1.
	local function random(below)
		--: is(below, Number)
		--: returns(Number)
		state = (state * 48271) % 2147483647
		return state % below
	end
	-- By multiplying, as the last digit of ^ can differ.
	local function scaled(n, by, times)
		--: is(n, Number)
		--: is(by, Number)
		--: is(times, Number)
		--: returns(Number)
		for _ = 1, times do n = n * by end
		return n
	end
	local function show(n)
		--: is(n, Number)
		--: returns()
		line(n .. " " .. tostring(-n) .. (" %s "):format(n) .. table.concat({ n, -n }, ","))
	end
	if seed == 1 then
		for _, n in ipairs(EDGES) do show(n) end
	end
	for _ = 1, count do
		local whole = random(1000000) * 10000000 + random(10000000)
		show(whole)
		show(whole + 0.5) -- between two of 14 digits, if it has 13
		show(10 * (10000000000000 + whole) + 5)
		show(whole + random(16) / 16)
		show(random(100000) / scaled(1, 10, random(12)))
		show(scaled(whole + 1, 2, random(HIGHEST)))
		show(scaled(whole + 1, 0.5, random(LOWEST)))
	end
end

return M
