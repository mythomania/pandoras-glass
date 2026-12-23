-- Conformance tests of lua/unicode's algorithms against the
-- Unicode Character Database test files:
--
--   bin/luajit tests/unicode_conformance.lua <ucd-dir>
--
-- <ucd-dir> holds LineBreakTest.txt, auxiliary/GraphemeBreakTest.txt,
-- auxiliary/WordBreakTest.txt, BidiTest.txt and BidiCharacterTest.txt of
-- the version the tables were generated from, all in <ucd-dir> itself.
-- Prints the passed and failed cases of each file, the first failures in
-- detail, and exits non-zero when any case fails.
local here = arg[0]:match("^(.*)/[^/]*$") or "."
package.path = here .. "/../lua/?.lua;" .. package.path

local linebreak = require("unicode.linebreak")
local segment = require("unicode.segment")
local bidi = require("unicode.bidi")

local ucd = assert(arg[1], "usage: bin/luajit tests/unicode_conformance.lua <ucd-dir>")
local SHOW = 5
local failed_total = 0

local function lines(name)
	local f = assert(io.open(ucd .. "/" .. name, "r"))
	local it = f:lines()
	return function()
		local line = it()
		if not line then f:close() end
		return line
	end
end

local function report(name, pass, fail, failures)
	print(string.format("%-24s %7d passed %5d failed", name, pass, fail))
	for _, msg in ipairs(failures) do print("  " .. msg) end
	failed_total = failed_total + fail
end

-- A file of "÷ 0041 × 0308 ÷" lines: the breaks fn(cps, n, out) finds must
-- be the ÷ marks (out[i] truthy and not 0 is a break after cps[i]).
local function boundary_test(name, fn)
	local pass, fail, failures = 0, 0, {}
	for line in lines(name) do
		local body = line:gsub("#.*", "")
		if body:find("%S") then
			local cps, want = {}, {}
			for token in body:gmatch("%S+") do
				if token == "÷" or token == "×" then
					if #cps > 0 then want[#cps] = token == "÷" end
				else
					cps[#cps + 1] = tonumber(token, 16)
				end
			end
			want[#cps] = true
			local out = fn(cps, #cps, {})
			local ok = true
			for i = 1, #cps do
				local got = out[i] and out[i] ~= 0 and out[i] ~= linebreak.NONE
				if got ~= want[i] then ok = false end
			end
			if ok then
				pass = pass + 1
			else
				fail = fail + 1
				if #failures < SHOW then failures[#failures + 1] = line end
			end
		end
	end
	report(name, pass, fail, failures)
end

local function bidi_check(para, n, removed, want_levels, want_order)
	local lv = bidi.line_levels(para, 1, n)
	for i = 1, n do
		if not removed[i] and lv[i] ~= want_levels[i] then return false end
	end
	local order, k = {}, 0
	for _, i in ipairs(bidi.visual_order(para, 1, n)) do
		if not removed[i] then
			k = k + 1
			order[k] = i
		end
	end
	if k ~= #want_order then return false end
	for j = 1, k do
		if order[j] ~= want_order[j] then return false end
	end
	return true
end

local function numbers(s, offset)
	local list = {}
	for x in s:gmatch("%S+") do list[#list + 1] = x == "x" and "x" or tonumber(x) + (offset or 0) end
	return list
end

local function removed_of(levels)
	local r = {}
	for i, l in ipairs(levels) do r[i] = l == "x" end
	return r
end

local function bidi_test()
	local pass, fail, failures = 0, 0, {}
	local levels, order, removed
	local bases = { { 1, nil }, { 2, "ltr" }, { 4, "rtl" } }
	for line in lines("BidiTest.txt") do
		local body = line:gsub("#.*", "")
		local l = body:match("^@Levels:(.*)")
		local o = body:match("^@Reorder:(.*)")
		if l then
			levels = numbers(l)
			removed = removed_of(levels)
		elseif o then
			order = numbers(o, 1)
		elseif body:find(";") then
			local input, bits = body:match("^(.-);%s*(%x+)")
			local cls = {}
			for name in input:gmatch("%S+") do cls[#cls + 1] = assert(bidi.classes[name], name) end
			bits = tonumber(bits, 16)
			for _, b in ipairs(bases) do
				if bit.band(bits, b[1]) ~= 0 then
					local para = bidi.resolve(cls, #cls, b[2])
					if bidi_check(para, #cls, removed, levels, order) then
						pass = pass + 1
					else
						fail = fail + 1
						if #failures < SHOW then failures[#failures + 1] = line .. " (" .. tostring(b[2]) .. ")" end
					end
				end
			end
		end
	end
	report("BidiTest.txt", pass, fail, failures)
end

local function bidi_character_test()
	local pass, fail, failures = 0, 0, {}
	local bases = { [0] = "ltr", [1] = "rtl", [2] = nil }
	for line in lines("BidiCharacterTest.txt") do
		local body = line:gsub("#.*", "")
		local f = {}
		for field in (body .. ";"):gmatch("([^;]*);") do f[#f + 1] = field end
		if #f >= 5 then
			local cps = {}
			for hex in f[1]:gmatch("%x+") do cps[#cps + 1] = tonumber(hex, 16) end
			local levels = numbers(f[4])
			local para = bidi.paragraph(cps, #cps, bases[tonumber(f[2])])
			if para.level == tonumber(f[3]) and bidi_check(para, #cps, removed_of(levels), levels, numbers(f[5], 1)) then
				pass = pass + 1
			else
				fail = fail + 1
				if #failures < SHOW then failures[#failures + 1] = line end
			end
		end
	end
	report("BidiCharacterTest.txt", pass, fail, failures)
end

boundary_test("LineBreakTest.txt", linebreak.breaks)
boundary_test("GraphemeBreakTest.txt", segment.grapheme_breaks)
boundary_test("WordBreakTest.txt", segment.word_breaks)
bidi_test()
bidi_character_test()
os.exit(failed_total == 0 and 0 or 1)
