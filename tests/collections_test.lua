-- The collections: the same tests for each impl of lua/files/collection.lua, with real programs and servers. TMSU and VERSITYGW say where these are.
local neighbors = require("neighbors")
local property = require("finding.property")
local results = require("results")
local support = ...

-- make(world) -> { collection, again() -> another Collection of the same, by a program that knows nothing of this one, given(i): the properties that the i-th new file needs,
--   keeps: which it can have besides texts, is_shared: whether its files can have several with one name that aren't tags, leave(): what it needs is gone,
--   place: the folder that it's in, others(names): what the other program that this is made for says about a file: its properties as "NAME=VALUE" or "NAME" }
local IMPLS, CHECKS = {}, {}

local ODD, ODD_VALUE = "odd name (é)=<1>", "a \"b\" 'c' \\ and not (d) / é 100% #x"
-- What S3 has for tags: letters, digits, spaces and + - = . _ : / @
local S3_ODD, S3_VALUE = "odd name:+=/@", "a+b = c/d.e_f:@ -"
local function text(name, value) return { is = "text", name = name, text = value } end
local function nothing() return {} end
local function namer()
	local count = 0
	return function()
		count = count + 1
		return "new " .. count
	end
end

function IMPLS.in_our_store(world)
	local path = world.directory().path .. "/things"
	local open = require("linux.stores")({ c = support.libc, memory = support.memory, library = support.rows, architecture = support.architecture, root = support.root, socket = world.sockets, files = support.files,
		random = world.tools.random, unix_time = world.tools.unix_time, now_ms = world.tools.now_ms, log = function() end })
	local function start()
		local keeper = assert(open(path))
		world.finally(keeper.close)
		-- As a program does it that shares its store: it looks before whatever it does.
		local tools = { now_ms = world.tools.now_ms, wake = function(f, at) world.tools.wake(function()
			keeper.notice()
			f()
		end, at) end }
		return require("collections.in_store")({ tools = tools, store = keeper.person, kind = "file", content_field = "content",
			tag_field = "tagged", tag_kind = "tag", fields = { artist = "text", [ODD] = "text", year = "number", at = "time", good = "yes or no", mood = "text", blue = "text" } })
	end
	return { collection = start(), again = start, given = nothing, keeps = { number = true, time = true, ["yes or no"] = true } }
end
local function disk(world)
	local own = world.directory()
	own.folder = world.folder(own.path)
	-- Not all of them are at the top.
	support.run(5, "mkdir", "-p", own.path .. "/below/further")
	return own
end
function IMPLS.of_a_disk(world)
	local own = disk(world)
	local function start() return require("collections.of_folder")({ tools = world.tools, folder = world.folder(own.path), name_new_file = namer() }) end
	return { collection = start(), again = start, given = nothing, keeps = {}, place = own, leave = function() assert(support.run(5, "mv", own.path, own.path .. "-gone")) world.finally(function() support.run(5, "mv", own.path .. "-gone", own.path) end) end,
		others = function(name)
			local all = {}
			for i, one in ipairs(assert(support.files.attributes(own.path .. "/" .. name))) do all[i] = one.name .. (one.text ~= "" and "=" .. one.text or "") end
			return all
		end }
end
function IMPLS.of_tmsu(world)
	local own, path = disk(world), world.need("tmsu", "TMSU")
	local home = world.home
	local function run(...)
		local ok, printed = support.run(20, "env", "-i", "HOME=" .. home, "TMSU_DB=" .. own.path .. "/.tmsu/db", ...)
		assert(ok, printed)
		return printed
	end
	run("sh", "-c", 'cd "$1" && "$2" init', "sh", own.path, path)
	local function start()
		return require("collections.tmsu")({ tools = world.tools, program = assert(world.commands.open(path)), place = world.commands.place(own.path, "write"), folder = world.folder(own.path), name_new_file = namer() })
	end
	return { collection = start(), again = start, given = nothing, keeps = {}, is_shared = true, place = own, run = function(...) return run(path, ...) end,
		leave = function() assert(support.run(5, "mv", own.path .. "/.tmsu/db", own.path .. "/.tmsu/gone")) end,
		others = function(name)
			local all = {}
			for line in run(path, "tags", "-1", "--name=never", own.path .. "/" .. name):gmatch("[^\n]+") do all[#all + 1] = (line:gsub("\\(.)", "%1")) end
			return all
		end }
end
function IMPLS.in_s3(world)
	local port, connect = world.s3()
	local reach, is_away = world.to(port), false
	local function start()
		local connection = connect({ name = reach.name, open = function(done) return (is_away and world.to(1) or reach).open(done) end })
		return require("collections.in_s3")({ tools = world.tools, connection = connection, bucket = "things", key_property = "key" })
	end
	local collection = start()
	return { collection = collection, odd = S3_ODD, odd_value = S3_VALUE, again = function() return (start()) end, given = function(i) return { text("key", ("songs/%d b?#%%41&é+;=.txt"):format(i)) } end, keeps = {},
		leave = function() is_away = true end }
end

local function add(world, own, i, content, properties, collection)
	local all = own.given(i)
	for _, one in ipairs(properties) do all[#all + 1] = one end
	return world.value(function(told) return (collection or own.collection).add_file({ content = content, properties = all }, told) end)
end
local function find(world, collection, query) return world.value(function(told) return results.list_all(function(listed) return collection.find({ words = query.words or "", conditions = query }, listed) end, told) end) end
-- The contents of what is found, in the order of the alphabet.
local function contents(world, collection, query)
	local all = {}
	for i, one in ipairs(find(world, collection, query)) do all[i] = world.value(one.read) end
	table.sort(all)
	return table.concat(all, " ")
end
local function shown(properties, but)
	local all = {}
	for _, one in ipairs(properties) do
		if not (but and but[one.name]) then all[#all + 1] = one.name .. "=" .. one.is .. ":" .. tostring(one.text or one.number or one.unix_seconds or one.is_so) end
	end
	table.sort(all)
	return table.concat(all, ", ")
end
-- What every object has.
local OWN = { key = true, ["Content-Type"] = true }
local function properties(world, file) return shown(world.value(file.list_properties), OWN) end
local function is(name, value) return { is = "text is", name = name, text = value } end
local function tagged(value) return is("tag", value) end
local function has(name) return { is = "has", name = name } end
local function no(condition) return { is = "not", condition = condition } end
local function any(...) return { is = "any of", conditions = { ... } } end
local function from_to(name, from, to) return { is = "number from to", name = name, from = from, to = to } end
local RED, ANN = property.tag("red"), text("artist", "Ann")
local ALL = {}

function CHECKS.each_kind_of_query_finds_the_same(world, own, eq)
	local collection, ODD, ODD_VALUE = own.collection, own.odd or ODD, own.odd_value or ODD_VALUE
	eq(contents(world, collection, ALL), "")
	add(world, own, 1, "one", { RED, ANN, property.tag("Blue sky") })
	add(world, own, 2, "two", { RED, text("artist", "Bob Ann"), text("mood", "2014") })
	add(world, own, 3, "three", { text(ODD, ODD_VALUE), text("artist", "ANN") })
	add(world, own, 4, "four", {})
	local EXPECTED = {
		{ ALL, "four one three two" }, { { any() }, "" },
		{ { tagged("red") }, "one two" }, { { tagged("RED") }, "one two" }, { { has("tag") }, "one two" }, { { tagged("blue SKY") }, "one" }, { { tagged("blue") }, "" }, { { tagged("artist") }, "" },
		{ { has("artist") }, "one three two" }, { { has("nothing has this") }, "" }, { { { tagged("red") } }, "" }, { { has("Artist") }, "" },
		-- As whoever looks for it means it.
		{ { is("artist", "ann") }, "one three" }, { { is("artist", "Bob") }, "" }, { { is("nothing has this", "x") }, "" },
		{ { { is = "text has words", name = "artist", words = "ann BOB" } }, "two" }, { { { is = "text has words", name = "tag", words = "sky" } }, "one" }, { { words = "ann" }, "one three two" }, { { words = "ann sky" }, "one" },
		{ { words = "ann", tagged("red"), no(has("mood")) }, "one" },
		{ { has(ODD) }, "three" }, { { is(ODD, ODD_VALUE) }, "three" }, { { is(ODD, "a") }, "" },
		{ { no(tagged("red")) }, "four three" }, { { no(is("artist", "ann")) }, "four two" }, { { no(has("nothing has this")) }, "four one three two" }, { { no(no(is("artist", "ann"))) }, "one three" },
		{ { tagged("red"), is("artist", "ann") }, "one" }, { { tagged("red"), tagged("blue sky") }, "one" }, { { tagged("red"), has(ODD) }, "" }, { { no(has("tag")), no(is("artist", "ann")) }, "four" },
		{ { any(tagged("blue sky"), is("artist", "bob ann")) }, "one two" }, { { any(no(has("tag")), is("artist", "bob ann")) }, "four three two" }, { { any(tagged("red")) }, "one two" },
		{ { any(tagged("red"), has(ODD)), no(is("artist", "bob ann")) }, "one three" },
		-- A text is no number, whatever it looks like.
		{ { from_to("mood", 1, 9999) }, "" }, { { is("mood", "2014") }, "two" }, { { from_to("artist") }, "" },
	}
	for i, one in ipairs(EXPECTED) do
		local found = contents(world, collection, one[1])
		if found ~= one[2] then error(("%d: “%s” instead of “%s”"):format(i, found, one[2])) end
	end
	-- A program that knows nothing of this one finds the same.
	local again = own.again()
	for i = 1, #EXPECTED, 4 do eq(contents(world, again, EXPECTED[i][1]), EXPECTED[i][2]) end
	local names = "," .. table.concat(world.value(collection.list_property_names), ",") .. ","
	for _, name in ipairs({ "tag", "artist", ODD, "mood" }) do assert(names:find("," .. name .. ",", 1, true), names) end
	assert(not names:find(",red,", 1, true), names)
end

function CHECKS.a_file_found_for_several_reasons_is_told_once(world, own, eq)
	local collection = own.collection
	local file = add(world, own, 1, "one", { RED, ANN })
	local other = add(world, own, 2, "two", { RED })
	local found = find(world, collection, { any(has("tag"), tagged("red"), has("artist"), no(has("mood"))) })
	eq(#found, 2)
	local by_tag, by_artist = find(world, collection, { tagged("red") }), find(world, collection, { has("artist") })
	eq(#by_tag, 2)
	eq(#by_artist, 1)
	eq(by_artist[1].is_same_as(file), true)
	eq(file.is_same_as(by_artist[1]), true)
	eq(by_artist[1].is_same_as(other), false)
	eq((by_tag[1].is_same_as(file) and 1 or 0) + (by_tag[2].is_same_as(file) and 1 or 0), 1)
	if own.place then
		-- One file at two places.
		support.run(5, "ln", own.place.path .. "/new 1", own.place.path .. "/below/further/same")
		if own.run then own.run("tag", own.place.path .. "/below/further/same", "red", "mood=calm") end
		eq(contents(world, collection, { tagged("red") }), "one two")
		eq(contents(world, own.again(), ALL), "one two")
	end
end

function CHECKS.taking_a_tag_away_leaves_the_file_and_deleting_it_does_not(world, own, eq)
	local collection = own.collection
	local file = add(world, own, 1, "one", { RED })
	add(world, own, 2, "two", { RED })
	world.value(function(told) return file.remove_property(RED, told) end)
	eq(contents(world, collection, { tagged("red") }), "two")
	eq(contents(world, collection, ALL), "one two")
	eq(contents(world, own.again(), { no(tagged("red")) }), "one")
	eq(world.value(file.read), "one")
	eq(properties(world, file), "")
	-- There's nothing to do, which isn't a failure.
	world.value(function(told) return file.remove_property(RED, told) end)
	world.value(function(told) return file.remove_property(text("nothing has this", "x"), told) end)
	world.value(function(told) return file.set_property(RED, told) end)
	eq(contents(world, collection, { tagged("red") }), "one two")
	world.value(file.delete_everywhere)
	eq(contents(world, collection, ALL), "two")
	eq(contents(world, own.again(), { tagged("red") }), "two")
	eq(world.ask(file.read).is, "failed")
	eq(world.ask(function(told) return file.set_property(RED, told) end).is, "failed")
	eq(world.ask(file.list_properties).is, "failed")
	-- What comes to its place has nothing of it.
	eq(properties(world, add(world, own, 1, "again", {})), "")
	if own.place then
		own.place.write("new 1", "somebody else's")
		eq(contents(world, collection, { tagged("red") }), "two")
	end
end

function CHECKS.values_are_kept_or_refused(world, own, eq)
	local collection, ODD_VALUE = own.collection, own.odd_value or ODD_VALUE
	local VALUES = { { { is = "number", name = "year", number = 2014.5 }, from_to("year", 2014.5, 2014.5), from_to("year", 2015) },
		{ { is = "time", name = "at", unix_seconds = 1700000000 }, { is = "time from before", name = "at", from_unix_seconds = 1700000000, before_unix_seconds = 1700000001 },
			{ is = "time from before", name = "at", before_unix_seconds = 1700000000 } },
		{ { is = "yes or no", name = "good", is_so = false }, { is = "is so", name = "good", is_so = false }, { is = "is so", name = "good", is_so = true } } }
	local file = add(world, own, 1, "one", {})
	for i, one in ipairs(VALUES) do
		local this_property = one[1]
		local set = world.ask(function(told) return file.set_property(this_property, told) end)
		local given = own.given(i + 1)
		given[#given + 1] = this_property
		local added = world.ask(function(told) return collection.add_file({ content = this_property.name, properties = given }, told) end)
		if own.keeps[this_property.is] then
			eq(set.is, "done")
			eq(added.is, "done")
			eq(#find(world, collection, { one[2] }), 2)
			eq(#find(world, collection, { has(this_property.name) }), 2)
			eq(#find(world, collection, { one[3] }), 0)
			eq(shown(world.value(added.value.list_properties)), shown({ this_property }))
		else
			for _, result in ipairs({ set, added }) do
				eq(result.is, "failed")
				assert(result.why:find(this_property.is, 1, true), result.why)
			end
			-- Nothing is half there.
			eq(contents(world, collection, ALL), "one")
		end
	end
	-- The only one with this name.
	world.value(function(told) return file.set_property(ANN, told) end)
	world.value(function(told) return file.set_property(text("artist", ODD_VALUE), told) end)
	eq(contents(world, collection, { is("artist", "Ann") }), "")
	eq(contents(world, collection, { is("artist", ODD_VALUE) }), "one")
	-- With another value it's another one.
	world.value(function(told) return file.remove_property(ANN, told) end)
	eq(contents(world, collection, { has("artist") }), "one")
	local given = own.given(9)
	given[#given + 1], given[#given + 2] = text("mood", "calm"), text("mood", "old")
	local twice = world.ask(function(told) return collection.add_file({ content = "twice", properties = given }, told) end)
	eq(twice.is, own.is_shared and "done" or "failed")
	eq(contents(world, collection, { is("mood", "old") }), own.is_shared and "twice" or "")
	eq(contents(world, collection, { is("mood", "calm") }), own.is_shared and "twice" or "")
	world.value(function(told) return file.set_property(text("mood", "calm"), told) end)
	-- What is there already.
	world.value(function(told) return file.add_another_property(text("mood", "calm"), told) end)
	local another = world.ask(function(told) return file.add_another_property(text("mood", "new"), told) end)
	eq(another.is, own.is_shared and "done" or "failed")
	world.value(function(told) return file.set_property(text("mood", "newer"), told) end)
	world.value(function(told) return file.remove_property(text("artist", own.odd_value or ODD_VALUE), told) end)
	eq(contents(world, collection, { is("mood", "newer"), no(is("mood", "calm")), no(is("mood", "new")), no(has("artist")) }), "one")
end

function CHECKS.a_file_can_have_several_tags(world, own, eq)
	local file = add(world, own, 1, "one", { RED, property.tag("blue") })
	world.value(function(told) return file.add_another_property(property.tag("green"), told) end)
	world.value(function(told) return file.add_another_property(RED, told) end)
	world.value(function(told) return file.set_property(ANN, told) end)
	eq(properties(world, file), "artist=text:Ann, tag=text:blue, tag=text:green, tag=text:red")
	world.value(function(told) return file.remove_property(property.tag("blue"), told) end)
	eq(contents(world, own.collection, { tagged("green"), tagged("red") }), "one")
	eq(contents(world, own.collection, { tagged("blue") }), "")
	world.value(function(told) return file.set_property(property.tag("only"), told) end)
	eq(properties(world, file), "artist=text:Ann, tag=text:only")
end

function CHECKS.somebody_else_changes_it_in_between(world, own, eq)
	local collection, other = own.collection, own.again()
	local file = add(world, own, 1, "one", { RED })
	local theirs = find(world, other, { tagged("red") })[1]
	world.value(function(told) return theirs.set_property(ANN, told) end)
	world.value(function(told) return theirs.remove_property(RED, told) end)
	eq(contents(world, collection, { tagged("red") }), "")
	eq(properties(world, file), "artist=text:Ann")
	-- Both are kept.
	world.value(function(told) return file.set_property(text("mood", "calm"), told) end)
	eq(properties(world, theirs), "artist=text:Ann, mood=text:calm")
	-- A File is of the content that it was told with, and one that somebody else replaced can't be replaced unseen. What was said about it stays.
	local now = world.value(function(told) return theirs.replace("somebody else's words", told) end)
	eq(theirs.is_same_as(now), true)
	eq(world.ask(function(told) return file.replace("mine", told) end).is, "failed")
	eq(world.ask(function(told) return file.read_part({ from_byte = 0, count_bytes = 3 }, told) end).is, "failed")
	eq(contents(world, collection, { has("mood") }), "somebody else's words")
	eq(properties(world, now), "artist=text:Ann, mood=text:calm")
	-- And one that they deleted.
	world.value(now.delete_everywhere)
	eq(contents(world, collection, ALL), "")
	eq(world.ask(function(told) return file.set_property(RED, told) end).is, "failed")
	eq(world.ask(function(told) return file.replace("mine", told) end).is, "failed")
	eq(contents(world, collection, ALL), "")
end

function CHECKS.several_changes_at_once_are_all_kept(world, own, eq)
	local file = add(world, own, 1, "one", {})
	local count, problem = 0, nil
	for _, one in ipairs({ RED, ANN, text("mood", "calm"), property.tag("blue") }) do
		file.add_another_property(one, function(result)
			count = count + 1
			if result.is ~= "done" then problem = result.why or result.is end
		end)
	end
	world.run(function() return count == 4 end)
	eq(problem, nil)
	eq(properties(world, file), "artist=text:Ann, mood=text:calm, tag=text:blue, tag=text:red")
end

function CHECKS.large_files_come_in_pieces(world, own, eq)
	local collection = own.collection
	-- More than one part of an upload to S3.
	local piece, count = ("0123456789abcdef"):rep(2 ^ 16), 11
	local given = own.given(1)
	given[#given + 1] = RED
	local writing = world.value(function(told) return collection.add_file_in_pieces(given, told) end)
	for _ = 1, count do world.value(function(told) return writing.write(piece, told) end) end
	eq(contents(world, collection, { tagged("red") }), "")
	local file = world.value(writing.finish)
	eq(file.size_bytes, #piece * count)
	eq(properties(world, file), "tag=text:red")
	local found = find(world, collection, { tagged("red") })[1]
	eq(found.is_same_as(file), true)
	eq(found.size_bytes, #piece * count)
	eq(world.value(function(told) return found.read_part({ from_byte = #piece * 9 + 3, count_bytes = 5 }, told) end), "34567")
	eq(world.value(function(told) return found.read_part({ from_byte = #piece * count - 2, count_bytes = 5 }, told) end), "ef")
	eq(world.value(function(told) return found.read_part({ from_byte = #piece * count, count_bytes = 5 }, told) end), "")
	local again = world.value(function(told) return found.replace_in_pieces({ size_bytes = nil }, told) end)
	for _ = 1, count - 1 do world.value(function(told) return again.write(piece, told) end) end
	local now = world.value(again.finish)
	eq(now.size_bytes, #piece * (count - 1))
	eq(properties(world, now), "tag=text:red")
	-- Given up, nothing has happened.
	local left = world.value(function(told) return collection.add_file_in_pieces(own.given(2), told) end)
	world.value(function(told) return left.write("half", told) end)
	world.value(left.give_up)
	eq(#find(world, collection, ALL), 1)
end

function CHECKS.what_is_gone_is_not_an_empty_answer(world, own, eq)
	local collection = own.collection
	local file = add(world, own, 1, "one", { RED })
	-- Stopped at once, it's told all the same, and only once.
	local told, times = nil, 0
	collection.find({ words = "", conditions = { tagged("red") } }, function(result) told, times = result, times + 1 end).stop()
	world.run(function() return told end)
	eq(contents(world, collection, { tagged("red") }), "one")
	eq(times, 1)
	if not own.leave then return end
	own.leave()
	for _, start in ipairs({ function(done) return collection.find({ words = "", conditions = { tagged("red") } }, done) end, function(done) return collection.find(property.anything, done) end, function(done) return file.set_property(property.tag("blue"), done) end,
		file.list_properties, function(done) return collection.add_file({ content = "two", properties = own.given(2) }, done) end }) do
		local result = world.ask(start)
		-- With TMSU, a file without tags needs only the folder.
		if not (own.run and result.is == "done" and result.value.read) then assert(result.is == "failed" or result.is == "not now", result.is) end
	end
end

local tests = neighbors.each(support, IMPLS, CHECKS)

-- What other programs see of it, and what they say is seen here.
function CHECKS.others(world, own, eq)
	local file = add(world, own, 1, "one", { RED, text("artist", ODD_VALUE), text(ODD, "x=y") })
	local seen = own.others("new 1")
	table.sort(seen)
	eq(table.concat(seen, "\n"), "artist=" .. ODD_VALUE .. "\n" .. ODD .. "=x=y\nred")
	return file
end
local function only(name, of, check)
	tests[name] = neighbors.each(support, { [of] = IMPLS[of] }, { it = check })["it_" .. of]
end
only("on_a_disk_properties_are_extended_attributes", "of_a_disk", function(world, own, eq)
	local file = CHECKS.others(world, own, eq)
	own.place.write("below/further/deep", "deep")
	assert(support.files.set_attribute(own.place.path .. "/below/further/deep", "xdg.tags", "a,b"))
	eq(contents(world, own.collection, { is("xdg.tags", "a,b") }), "deep")
	eq(world.ask(function(told) return file.set_property(text("artist", ""), told) end).is, "failed")
	-- More than a disk takes, which it says itself.
	eq(world.ask(function(told) return file.set_property(text("artist", ("x"):rep(70000)), told) end).is, "failed")
	eq(properties(world, file):find("artist=text:a", 1, true) ~= nil, true)
end)
only("tags_of_tmsu_itself_are_properties", "of_tmsu", function(world, own, eq)
	local file = CHECKS.others(world, own, eq)
	own.place.write("below/further/a b:=\\c", "deep")
	own.place.write("below/plain", "plain")
	own.run("tag", own.place.path .. "/below/further/a b:=\\c", "red", "a\\ b=c\\=d")
	own.run("tag", own.place.path .. "/below/plain", "red")
	eq(contents(world, own.collection, { tagged("red") }), "deep one plain")
	eq(contents(world, own.collection, { is("a b", "c=d") }), "deep")
	eq(contents(world, own.collection, { tagged("red"), no(has("a b")) }), "one plain")
	-- What another tag implies is there as long as that one is.
	own.run("imply", "red", "color")
	eq(contents(world, own.collection, { tagged("color") }), "deep one plain")
	eq(world.ask(function(told) return file.remove_property(property.tag("color"), told) end).is, "failed")
	world.value(function(told) return file.remove_property(RED, told) end)
	eq(contents(world, own.collection, { tagged("color") }), "deep plain")
	-- What TMSU can't have, it says itself.
	eq(world.ask(function(told) return file.set_property(property.tag("and"), told) end).is, "failed")
	eq(world.ask(function(told) return file.set_property(text("mood", "two\nlines"), told) end).is, "failed")
end)
only("objects_have_a_key_and_what_came_with_them", "in_s3", function(world, own, eq)
	local collection = own.collection
	local function new(...) return { content = "one", properties = { ... } } end
	local key = text("key", "a/b c/d?")
	local file = world.value(function(told) return collection.add_file(new(key, text("Content-Type", "text/x-made-up"), text("x-amz-meta-made-by", "a program"), RED), told) end)
	local expected = "Content-Type=text:text/x-made-up, key=text:a/b c/d?, tag=text:red, x-amz-meta-made-by=text:a program"
	eq(shown(world.value(file.list_properties)), expected)
	eq(contents(world, collection, { is("key", "a/b c/d?") }), "one")
	eq(contents(world, collection, { is("key", "a/b c") }), "")
	eq(contents(world, collection, { is("x-amz-meta-made-by", "a program") }), "one")
	eq(world.ask(function(told) return collection.add_file(new(key), told) end).is, "failed")
	local without = world.ask(function(told) return collection.add_file(new(RED), told) end)
	eq(without.is, "failed")
	assert(without.why:find("key", 1, true), without.why)
	-- As it is already, or not at all.
	world.value(function(told) return file.set_property(key, told) end)
	for _, name in ipairs({ "key", "Content-Type", "x-amz-meta-made-by" }) do eq(world.ask(function(told) return file.set_property(text(name, "other"), told) end).is, "failed") end
	eq(world.ask(function(told) return file.remove_property(key, told) end).is, "failed")
	eq(shown(world.value(world.value(function(told) return file.replace("two", told) end).list_properties)), expected)
end)
only("our_store_has_only_the_fields_that_it_was_told_of", "in_our_store", function(world, own, eq)
	local file = add(world, own, 1, "one", {})
	for _, one in ipairs({ text("unknown", "x"), text("year", "2014"), { is = "number", name = "artist", number = 1 }, property.tag("") }) do
		eq(world.ask(function(told) return file.set_property(one, told) end).is, "failed")
		eq(world.ask(function(told) return own.collection.add_file({ content = "two", properties = { one } }, told) end).is, "failed")
	end
	eq(contents(world, own.collection, ALL), "one")
end)

return tests
