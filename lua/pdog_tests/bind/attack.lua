-- Random sequences of calls, writes, closing, and garbage collection, also from inside of callbacks, against a library that
-- aborts when it's used wrongly (victim.c). All arguments have the types that checked Lua would need.
--
--   luajit lua/pdog_tests/bind/run.lua attack <victim library> <seed> <steps> [gc]
--
-- gc: collects garbage all the time. Prints the seed if something is wrong.
local outside = ...
local collectgarbage = outside.collectgarbage
local path, seed, steps = outside.arguments[1], tonumber(outside.arguments[2]), tonumber(outside.arguments[3])
local gathers = outside.arguments[4] == "gc"
-- Only the core stays: the less there is in memory, the more often garbage is collected.
local bind = require("bind.core")(outside.for_bind())
local v, new
do
	local library = assert(require("bind.library")(outside.victim, outside.read, outside.platform))
	local derived = library:derive(outside.victim_names())
	assert(#derived.missing == 0)
	local loaded = bind.load(require("bind.wrappers").describe(derived.library), assert(bind.open(path, "victim")), "victim")
	v, new = {}, loaded.new
	for name, call in pairs(loaded.calls) do
		v[(name:gsub("%.", "_"))] = call
	end
end

-- Not math.random, so that a seed gives the same everywhere.
local state = seed * 7919 + 1
local function random(n)
	state = state * 48271 % (2 ^ 31 - 1)
	return math.floor(state / 65536) % n
end

-- What the core may say. Anything else is a mistake in it.
local EXPECTED = { "is closed", "this is released by", "the same length in both", "Keep a copy", "the same object twice", "one argument needs the other", "in use by a call", "can only be read", "^index ", "elements from", "no claim says",
	"overlap", "on purpose", "smaller memory", "as many as", "can't have a size", "too many calls", "too many callbacks",
	"at least", "is too large", "keeps it may change it", "what it needs itself", "only passed to a callback",
	"only passed to a callback", "a String of at most", "a whole number from", "a whole number of 32", "a number from", "only allowed flags", "one of the allowed values", "there are fewer than that", "has to return", "mustn't return", "it can't be larger than", "was called for it$", "an object that Lua created and owns", "has to be ", "mustn't be ", "C returned a length of" }
local function is_expected(why)
	for _, text in ipairs(EXPECTED) do
		if tostring(why):gsub("^[^:]*:%d+: ", ""):find(text) then
			return true
		end
	end
	return false
end
local succeeded, refused = 0, 0
local function try(f, ...)
	local ok, a, b, c = pcall(f, ...)
	if ok then
		succeeded = succeeded + 1
		return a, b, c
	end
	refused = refused + 1
	if not is_expected(a) then
		error("unexpected: " .. tostring(a), 0)
	end
	return nil, "refused"
end

local WORDS = { "a", "hello", ("x"):rep(100), ("long "):rep(400), "" }
local pools = { bytes = {}, views = {}, boxes = {}, groups = {}, hooks = {}, items = {}, floats = {}, slices = {}, films = {}, pictures = {}, parcels = {}, lockers = {}, drawers = {}, rows = {}, rasters = {} }
local LIMIT = 12
local function put(pool, value)
	if value ~= nil then
		pools[pool][random(LIMIT) + 1] = value
	end
end
-- One of a pool. There is always one, so that no argument has a wrong type.
local function any(pool)
	local list = pools[pool]
	local at = random(LIMIT) + 1
	for index = at, at + LIMIT do
		local value = list[(index - 1) % LIMIT + 1]
		if value ~= nil then
			return value
		end
	end
end
local ODD = { -1, 0, 0.5, 1, 2, 3, 7, 1e9, 2 ^ 31, 2 ^ 32 - 1, 2 ^ 32, 2 ^ 53, -2 ^ 31, 1 / 0, -1 / 0, 0 / 0 }
local function odd()
	return random(3) == 0 and ODD[random(#ODD) + 1] or random(12)
end
local function wrong(what)
	error("wrong: " .. what, 0)
end

local act
local depth = 0
-- Whether the pools are being emptied, after which nothing may create an object any more.
local has_started_cleanup = false
-- What a callback does: sometimes nothing, sometimes anything, sometimes it fails.
local function inside(box)
	depth = depth + 1
	if box then
		if random(4) == 0 then
			put("boxes", box)
		end
		try(v.v_box_sum, box)
		if random(4) == 0 then
			try(v.v_group_add, any("groups"), box)
		end
	end
	if depth < 4 then
		for _ = 1, random(3) do
			act()
		end
	end
	depth = depth - 1
	if random(6) == 0 then
		error("on purpose", 0)
	end
end
local function visit(box)
	inside(box)
	return random(20) - 2
end
local function note(text, items)
	if text and text ~= "odd" then
		wrong("the text of a note")
	end
	if items then
		for index = 0, items:size() - 1 do
			items:get_weight(index)
		end
		put("items", items)
	end
	inside(nil)
end

local actions = {
	function() put("bytes", new.Bytes(random(4) == 0 and 0 or random(300))) end,
	function() local size = odd() put("bytes", size ~= 1e9 and try(new.Bytes, size) or nil) end,
	function() put("views", bind.memory.view(WORDS[random(#WORDS) + 1])) end,
	function() put("items", new.v_item_t(random(5))) end,
	function() put("floats", new.Floats(random(5))) end,
	function() put("slices", new.v_slice_t(random(4))) end,
	function() try(any("bytes").write_string, any("bytes"), odd(), WORDS[random(#WORDS) + 1]) end,
	function()
		local bytes = any("bytes")
		local at, value = odd(), random(256)
		local _, why = try(bytes.set, bytes, at, value)
		if not why and bytes:get(at) ~= value then
			wrong("what was written isn't there")
		end
	end,
	function() try(any("bytes").get, any("bytes"), odd()) end,
	function()
		local bytes = any("bytes")
		put("bytes", try(bytes.subarray, bytes, odd(), odd()))
	end,
	function() try(any("bytes").copy, any("bytes"), odd(), any(random(2) == 0 and "views" or "bytes"), odd(), odd()) end,
	function() try(any("views").text, any("views"), odd(), odd()) end,
	function()
		local items = any("items")
		try(items.set_weight, items, odd(), odd())
		try(items.set_share, items, odd(), odd())
		try(items.get_kind, items, odd())
	end,
	function() put("floats", try(any("floats").subarray, any("floats"), odd(), odd())) end,
	function()
		local slices = any("slices")
		try(slices.set_bytes, slices, odd(), random(4) > 0 and any("bytes") or nil)
	end,
	function() try(v.v_gather, any("slices")) end,
	function() try(v.v_scatter, any("slices"), random(256)) end,
	function() try(v.v_items_fill, any("items")) end,
	function() try(v.v_items_sum, any("items")) end,
	function() try(v.v_add, any("floats"), any("floats")) end,
	function() try(v.v_flags, odd(), odd(), odd() / 4) end,

	function() put("boxes", try(v.v_box_create, any(random(3) == 0 and "views" or "bytes"))) end,
	function() put("boxes", try(v.v_box_copy, any(random(3) == 0 and "views" or "bytes"))) end,
	function() try(v.v_box_sum, any("boxes")) end,
	function() put("views", try(v.v_box_bytes, any("boxes"))) end,
	function() try(v.v_box_fill, any("boxes"), any("bytes")) end,
	function() try(v.v_box_first, any("boxes")) end,
	function() try(v.v_box_name, any("boxes")) end,
	function()
		local box = any("boxes")
		local _, why = try(v.v_box_destroy, box)
		if not why and box:is_open() then
			wrong("open after it was closed")
		end
	end,

	function() put("groups", v.v_group_create()) end,
	function() try(v.v_group_add, any("groups"), any("boxes")) end,
	function() try(v.v_group_add, any("groups"), any("boxes")) end,
	function() put("boxes", try(v.v_group_get, any("groups"), odd())) end,
	function() put("boxes", try(v.v_group_peek, any("groups"), odd())) end,
	function() try(v.v_group_count, any("groups")) end,
	function() try(v.v_group_grow, any("groups")) end,
	function() put("items", try(v.v_group_item, any("groups"))) end,
	function() try(v.v_group_label, any("groups")) end,
	function() put("boxes", try(v.v_box_inner, any("boxes"))) end,
	function() try(v.v_group_destroy, any("groups")) end,
	function() try(v.v_group_finish, any("groups")) end,

	function() put("hooks", v.v_hooks_create()) end,
	function() try(v.v_hooks_on_visit, any("hooks"), visit) end,
	function() try(v.v_hooks_on_note, any("hooks"), note) end,
	function() try(v.v_hooks_run, any("hooks"), any("groups"), random(5)) end,
	function() try(v.v_hooks_run, any("hooks"), any("groups"), random(5)) end,
	function() if random(3) == 0 then try(v.v_hooks_destroy, any("hooks")) end end,

	function() put("films", v.v_film_new()) end,
	function() put("films", (select(2, try(v.v_film_open, odd() < 5 and random(9) - 4 or 1)))) end,
	function() try(v.v_film_add, any("films"), random(20)) end,
	function() try(v.v_film_turn, any("films"), random(6) - 1) end,
	function() try(v.v_film_size, any("films")) end,
	function() try(v.v_film_long, any("films")) end,
	function() if random(3) == 0 then try(v.v_film_end, any("films")) end end,
	function()
		local done, text = try(v.v_film_tell, any("films"))
		if done and text ~= "somebody" then
			wrong("the text of a film")
		end
	end,
	function()
		local film, width = any("films"), odd()
		local _, why = try(v.v_film_t_set_width, film, width)
		if not why and v.v_film_t_width(film) ~= width then
			wrong("a field isn't what was written")
		end
	end,
	function() try(v.v_film_t_set_state, any("films"), odd()) end,
	function() try(v.v_film_t_rate_set_num, any("films"), odd()) end,
	function() try(v.v_film_tell_not, any("films")) end,
	function()
		local film = any("films")
		local rows = try(v.v_film_t_rows, film, odd())
		if rows and rows:text(0, rows:size()) ~= ("rows"):sub(1, rows:size()) then
			wrong("the rows of a film")
		end
	end,
	function() try(v.v_film_t_sizes, any("films"), odd()) end,
	function() try(v.v_film_t_maker_name, any("films")) end,
	function() put("pictures", try(v.v_film_t_pictures, any("films"), odd())) end,
	function()
		local title = try(v.v_picture_t_title, any("pictures"))
		if title and title ~= "a title" and title ~= "refused" then
			wrong("the title of a picture")
		end
	end,

	function() put("parcels", v.v_parcel_new()) end,
	function() try(v.v_parcel_fill, any("parcels"), odd()) end,
	function() try(v.v_parcel_fill, any("parcels"), random(5)) end,
	function() if random(4) == 0 then try(v.v_parcel_end, any("parcels")) end end,
	function() try(v.v_parcel_t_holds_set_number, any("parcels"), odd()) end,
	function() try(v.v_parcel_t_tag_picture_width, any("parcels")) end,
	function()
		local text = try(v.v_parcel_t_holds_text, any("parcels"))
		if text and text ~= "in the parcel" then
			wrong("the text of a parcel")
		end
	end,
	function()
		local parcel = any("parcels")
		local name = try(v.v_parcel_t_holds_maker_name, parcel)
		if name and (name ~= "its maker" or v.v_parcel_t_holds_maker_year(parcel) ~= 2001) then
			wrong("the maker of a parcel")
		end
	end,
	function()
		local parcel, sum = any("parcels"), 0
		for index = 0, random(100) do
			local text = try(v.v_parcel_t_holds_list_slips_text, parcel, index % 4)
			local name = try(v.v_parcel_t_holds_list_slips_maker_name, parcel, index % 4)
			local other = try(v.v_parcel_t_others_text, parcel, index % 3)
			if text and text ~= "a text" or name and name ~= "a slip" or other and other ~= "a text" then
				wrong("a slip")
			end
			sum = sum + (try(v.v_parcel_t_holds_loose, parcel) or 0)
		end
		return sum
	end,
	function()
		local parcel = any("parcels")
		local bytes, colors = try(v.v_parcel_t_stamp_bytes_0, parcel), try(v.v_parcel_t_stamp_bytes_1, parcel)
		if bytes and (bytes:size() < 5 or bytes:text(0, bytes:size()):find("[^\xab]")) or colors and colors:text(0, 16):find("[^\xcd]") then
			wrong("a stamp")
		end
	end,

	function() put("lockers", v.v_locker_create()) end,
	function()
		try(v.v_locker_set_destruction_callback, any("lockers"), function()
			depth = depth + 1
			if depth < 4 and not has_started_cleanup then act() end
			depth = depth - 1
		end)
	end,
	function() put("drawers", try(v.v_locker_drawer, any("lockers"))) end,
	function() try(v.v_locker_look, any("lockers")) end,
	function() try(v.v_drawer_look, any("drawers")) end,
	function() try(v.v_drawer_empty, any("drawers")) end,
	function() if random(3) == 0 then try(v.v_empty_two_lockers, any("boxes"), any("lockers"), any("lockers")) end end,
	function() if random(3) == 0 then try(v.v_locker_destroy, any("lockers")) end end,
	function() put("rows", new.v_row_buffer_t(1)) end,
	function() try(any("rows").set_row_bytes, any("rows"), 0, random(2) == 0 and new.Bytes(4096 * random(4)) or any("bytes")) end,
	function() try(any("rows").set_row_count, any("rows"), 0, random(3) == 0 and 2 ^ (40 + random(14)) or random(4)) end,
	function()
		try(v.v_sum_first_bytes_of_rows, any("rows"), function(row)
			inside(nil)
			return row
		end)
	end,
	function()
		local report, output = new.v_report_t(1), new.v_report_output_t(1)
		local is_written = try(v.v_report_write, report, function()
			try(v.v_report_get_number, report)
			inside(nil)
			return 0
		end, output)
		if is_written == 1 and output:get_output_bytes(0):text(0, 6) ~= "report" then wrong("the output of a report") end
	end,
	function() put("rasters", new.v_raster_t(1)) end,
	function()
		local raster, returns_failure = any("rasters"), random(4) == 0
		local is_made, error_number = try(v.v_raster_make, raster, returns_failure, random(20) == 0)
		if error_number ~= "refused" and is_made == returns_failure then
			wrong("whether a raster was made")
		end
		local cells = raster:get_cell_bytes(0)
		if cells and cells:text(0, cells:size()) ~= ("g"):rep(12) then
			wrong("the cells of a raster")
		end
	end,

	-- Often enough to be compiled.
	function()
		local film, sum = any("films"), 0
		for index = 0, random(100) do
			sum = sum + (try(v.v_film_t_sizes, film, index % 4) or 0) + (try(v.v_film_t_width, film) or 0)
		end
		return sum
	end,
	function()
		local box = any("boxes")
		for _ = 1, random(100) do
			try(v.v_box_first, box)
		end
	end,
	function()
		local group = any("groups")
		for index = 0, random(100) do
			local one = try(v.v_group_get, group, index % 8)
			if one and index % 3 == 0 then
				try(v.v_box_destroy, one)
			end
		end
	end,

	function() pools[({ "bytes", "views", "boxes", "groups", "hooks", "items", "slices", "films", "pictures", "parcels", "lockers", "drawers", "rows", "rasters" })[random(14) + 1]][random(LIMIT) + 1] = nil end,
	function() pools.boxes[random(LIMIT) + 1] = nil end,
	function() pools.groups[random(LIMIT) + 1] = nil end,
	function() collectgarbage("step", random(200)) end,
	function() if random(10) == 0 then collectgarbage() end end,
	function() bind.count() end,
}

local makers = {
	{ pool = "bytes", make = function() return new.Bytes(8) end },
	{ pool = "views", make = function() return bind.memory.view("view") end },
	{ pool = "boxes", make = function() return v.v_box_copy(bind.memory.view("own")) end },
	{ pool = "groups", make = v.v_group_create },
	{ pool = "hooks", make = v.v_hooks_create },
	{ pool = "items", make = function() return new.v_item_t(2) end },
	{ pool = "floats", make = function() return new.Floats(3) end },
	{ pool = "slices", make = function() return new.v_slice_t(1) end },
	{ pool = "films", make = v.v_film_new },
	{ pool = "parcels", make = v.v_parcel_new },
	{ pool = "lockers", make = v.v_locker_create },
	{ pool = "drawers", make = function() return v.v_locker_drawer(v.v_locker_create()) end },
	{ pool = "rows", make = function() return new.v_row_buffer_t(1) end },
	{ pool = "rasters", make = function() return new.v_raster_t(1) end },
	{ pool = "pictures", make = function()
		local film = v.v_film_new()
		v.v_film_add(film, 1)
		return v.v_film_t_pictures(film, 0)
	end },
}
-- So that each pool has something.
local function refill()
	for _, one in ipairs(makers) do
		if any(one.pool) == nil then
			put(one.pool, one.make())
		end
	end
end

function act()
	refill()
	actions[random(#actions) + 1]()
end

if gathers then
	collectgarbage("setpause", 0)
	collectgarbage("setstepmul", 1000000)
end
local ok, why = xpcall(function()
	for _ = 1, steps do
		act()
	end
	has_started_cleanup = true
	for _, pool in pairs(pools) do
		for index = 1, LIMIT do
			pool[index] = nil
		end
	end
	-- Compiled code can keep an object that was the same each time it ran.
	outside.forget_compiled()
	for _ = 1, 4 do
		collectgarbage()
		bind.count()
	end
	if bind.count() ~= 0 or v.v_alive() ~= 0 then
		wrong(bind.count() .. " objects left here, and " .. v.v_alive() .. " in C")
	end
end, outside.traceback)
if not ok then
	outside.print("seed " .. seed .. ": " .. tostring(why))
	outside.exit(false)
end
outside.print(("seed %d: %d calls, %d refused"):format(seed, succeeded, refused))
