-- What changed (things.changes), keys in order (things.sorted), and plain data as text (things.plain).
local changes = require("things.changes")
local plain = require("things.plain")
local sorted = require("things.sorted")

local T = {}

local function eq(got, want, what)
	--: is(what, Optional(String))
	if got ~= want then error((what or "") .. ": expected " .. tostring(want) .. ", got " .. tostring(got), 2) end
end

function T.a_reader_is_told_once_of_what_it_read()
	local noted, told = changes.new(), 0
	local reader = changes.reader(function() told = told + 1 end)
	local function read()
		noted:read("a")
		return true
	end
	--: is_function(read, {}, { Boolean })
	changes.reading(reader, read)
	noted:wrote("b") eq(told, 0, "another key")
	noted:wrote("a") noted:wrote("a") eq(told, 1, "once")
	noted:wrote("a") eq(told, 1, "until it has read again")
	changes.reading(reader, read)
	changes.forget(reader)
	noted:wrote("a") eq(told, 1, "forgotten")
	eq(next(noted.readers), nil, "nothing is left of it")
end
--: is_function(T.a_reader_is_told_once_of_what_it_read, {}, {})

function T.what_was_written_since()
	local noted = changes.new()
	noted:wrote("a")
	local version = noted.version
	noted:wrote("b") noted:wrote("c")
	eq(table.concat(noted:since(version) or {}, " "), "b c")
	for _ = 1, 5000 do noted:wrote("d") end
	eq(noted:since(version), nil, "too long ago")
end
--: is_function(T.what_was_written_since, {}, {})

-- Numbers that look random and are the same each time.
local function numbers(seed)
	--: is(seed, Number)
	return function(count)
		--: is(count, Number)
		seed = (seed * 16807) % 2147483647
		return seed % count + 1
	end
end
--: is_function(numbers, { Number }, { Function({ Number }, { Number }) })

function T.sorted_is_the_same_as_sorting_all_of_it()
	local words, noted, random = {}, changes.new(), numbers(5)
	--: is(words, Map(String, String))
	for i = 1, 300 do words["k" .. i] = "word " .. random(80) end
	local function keys()
		local all = {}
		--: is(all, List(String))
		for key in pairs(words) do all[#all + 1] = key end
		return all
	end
	--: is_function(keys, {}, { List(String) })
	local index, wanted = sorted.new(noted, keys, function(key) return words[key] end), ""
	for step = 1, 200 do
		-- One, a few, or more than are moved one by one.
		for _ = 1, ({ 1, 5, 60 })[random(3)] or 1 do
			local key = "k" .. random(320)
			words[key] = random(4) > 1 and "Word " .. random(80) or nil
			noted:wrote(key)
		end
		if random(3) == 1 then
			wanted = ({ "", "word 1", "word 12", "7" })[random(4)] or ""
		end
		local all = keys()
		table.sort(all, function(a, b)
			--: is(a, String)
			--: is(b, String)
			return (words[a] or ""):lower() .. "\0" .. a < (words[b] or ""):lower() .. "\0" .. b
		end)
		local n = 0
		for _, key in ipairs(all) do
			if (words[key] or ""):lower():find(wanted, 1, true) then
				n = n + 1
				eq(index:key_at(wanted, n), key, "step " .. step .. ", place " .. n)
				eq(index:index_of(wanted, key), n, "index")
			end
		end
		eq(index:count(wanted), n, "count")
	end
end
--: is_function(T.sorted_is_the_same_as_sorting_all_of_it, {}, {})

function T.what_is_gone_has_the_place_where_it_was()
	local words, noted = { a = "a", b = "b", c = "c", d = "d" }, changes.new()
	--: is(words, Map(String, String))
	local wanted = ""
	local index = sorted.new(noted, function() return { "a", "b", "c", "d" } end, function(key) return words[key] end)
	local function place(key)
		--: is(key, String)
		local at, there = index:index_of(wanted, key)
		return at .. (there and "" or " gone")
	end
	--: is_function(place, { String }, { String })
	words.b = nil
	noted:wrote("b")
	eq(place("b"), "2 gone") eq(index:key_at(wanted, 2), "c")
	words.d = nil
	noted:wrote("d")
	eq(place("d"), "3 gone") eq(index:count(wanted), 2)
	words.b = "b"
	noted:wrote("b")
	eq(place("b"), "2") eq(place("d"), "4 gone")
	-- What a search leaves out after it was changed was where it was, not where it would be now.
	words.a, words.b, words.c = "x a", "x b", "x c"
	noted:wrote("a") noted:wrote("b") noted:wrote("c")
	wanted = "x"
	eq(index:count(wanted), 3)
	words.b = "z"
	noted:wrote("b")
	eq(place("b"), "2 gone") eq(index:count(wanted), 2)
	wanted = "" eq(place("b"), "3")
end
--: is_function(T.what_is_gone_has_the_place_where_it_was, {}, {})

function T.plain_data_as_text_and_back()
	local value = { text = "a \"quote\", \\ and\nline\r\0001 “ü”", list = { 1, 2.5, -1e300, 0.1 }, ["end"] = true, empty = {},
		inner = { ["not a word"] = false, [7] = "seven" } }
	--: is(value, plain.Value)
	local text = plain.write(value)
	local back = plain.read(text)
	assert(back ~= nil)
	eq(plain.write(back), text)
	assert(type(back) == "table")
	eq(back.text, "a \"quote\", \\ and\nline\r\0001 “ü”")
end
--: is_function(T.plain_data_as_text_and_back, {}, {})

function T.what_isnt_plain_data_is_refused()
	for _, text in ipairs({ "", "{", "{ 1, 2", '"no end', "os.exit()", "{ a = 1 }", "1 2", "{ [1 = 2 }", '{ ["a"] = }' }) do
		local value, why = plain.read(text)
		eq(value, nil, text)
		assert(why)
	end
end
--: is_function(T.what_isnt_plain_data_is_refused, {}, {})

return T
