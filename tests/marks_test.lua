-- What is said about things and kept outside of them, finding by it, and one search across many places.
local finding = require("finding.finding")
local in_file = require("marks.in_file")
local marks = require("marks.mark")
local neighbors = require("neighbors")
local property = require("finding.property")
local results = require("results")
local support = ...
local eq = support.eq

local function async(world, value) return function(told) return results.later(world.tools, told, value.is and value or results.done(value)) end end
local function told_of(world, note) return function(thing, told)
	local own = note(thing)
	return results.later(world.tools, told, own and results.done(own) or results.failed("it isn't one"))
end end

-- Pages are tables with an address, games have none: a game is found again by its title among those there are.
local function kinds(world, games)
	return marks.one_of(world.tools, {
		{ name = "page", note = told_of(world, function(thing) return thing.address end), find = function(note, told) return async(world, { address = note })(told) end },
		{ name = "game", note = told_of(world, function(thing) return thing.launch and thing.title end), find = function(note, told)
			for _, one in ipairs(games) do if one.title == note then return async(world, one)(told) end end
			return async(world, results.failed("it no longer exists"))(told)
		end },
	})
end

local GAMES = { { title = "Mines", launch = function() end } }
local PAGE = { address = "https://example.org/?a=1&b=\"2\"" }
local IMPLS, CHECKS = {}, {}
local function shelf_in(form, kind_of, file_name) return function(world)
	local own, games = world.directory(), { GAMES[1] }
	return { own = own, games = games, file_name = file_name, shelf = in_file.open({ tools = world.tools, folder = world.folder(own.path), file_name = file_name, name = "Mine", kind = kind_of(world, games), form = form }) }
end end
IMPLS.as_lines = shelf_in(require("marks.lines"), kinds, "marks.jsonl")
IMPLS.as_browsers_do = shelf_in(require("marks.netscape"), function(world)
	return { name = "page", note = told_of(world, function(thing) return thing.address end), find = function(note, told) return async(world, { address = note })(told) end }
end, "bookmarks.html")

local function put(world, own, thing, properties) return world.value(function(told) return own.shelf.put_on({ thing = thing, properties = properties }, told) end) end
local function find(world, own, wanted) return world.value(function(told) return own.shelf.find(wanted, told) end).items end
local function tagged(text) return { words = "", conditions = { { is = "text is", name = "tag", text = text } } } end

function CHECKS.one_page(world, own)
	eq(#find(world, own, property.anything), 0)
	local mark = put(world, own, PAGE, { property.title("A <b> & \"c\" ä"), property.tag("blue"), property.tag("to read"), property.note("one\ntwo &amp;"), { is = "time", name = "added_at", unix_seconds = 1772442000 } })
	eq(world.value(mark.open).address, PAGE.address)
	eq(world.ask(function(told) return own.shelf.put_on({ thing = PAGE, properties = {} }, told) end).is, "failed")
	put(world, own, { address = "https://example.org/2" }, { property.title("Second"), property.tag("blue") })
	local all = find(world, own, tagged("BLUE"))
	eq(#all, 2)
	eq(property.texts(all[1].properties, "title")[1], "A <b> & \"c\" ä")
	eq(property.texts(all[1].properties, "note")[1], "one\ntwo &amp;")
	eq(table.concat(property.texts(all[1].properties, "tag"), "|"), "blue|to read")
	eq(world.value(all[1].open).address, PAGE.address)
	eq(#find(world, own, { words = "TWO Ä", conditions = {} }), 1)
	eq(#find(world, own, { words = "", conditions = { { is = "time from before", name = "added_at", before_unix_seconds = 1772442000 } } }), 0)
	eq(#find(world, own, { words = "", conditions = { { is = "not", condition = { is = "has", name = "note" } } } }), 1)
	eq(#world.value(function(told) return own.shelf.list_marks_of(PAGE, told) end).value, 1)
	local changed = world.value(function(told) return mark.change({ property.title("New"), property.tag("green") }, told) end)
	eq(world.ask(function(told) return mark.change({}, told) end).is, "failed")
	eq(#find(world, own, tagged("blue")), 1)
	eq(#find(world, own, tagged("green")), 1)
	world.value(changed.take_out)
	eq(world.ask(changed.take_out).is, "failed")
	eq(#find(world, own, property.anything), 1)
	eq(#world.value(function(told) return own.shelf.list_marks_of(PAGE, told) end).value, 0)
end

function CHECKS.what_not_everything_can_hold(world, own)
	local rating = { is = "number", name = "rating", number = 4.5 }
	if own.file_name == "bookmarks.html" then
		eq(world.ask(function(told) return own.shelf.put_on({ thing = PAGE, properties = { rating } }, told) end).is, "failed")
		eq(world.ask(function(told) return own.shelf.put_on({ thing = PAGE, properties = { property.tag("a,b") } }, told) end).is, "failed")
		eq(world.ask(function(told) return own.shelf.put_on({ thing = GAMES[1], properties = {} }, told) end).is, "failed")
		eq(#find(world, own, property.anything), 0)
		return
	end
	local mark = put(world, own, GAMES[1], { rating, property.tag("a,b"), { is = "yes or no", name = "finished", is_so = false } })
	eq(world.value(mark.open), GAMES[1])
	eq(#find(world, own, { words = "", conditions = { { is = "number from to", name = "rating", from = 4 } } }), 1)
	eq(#find(world, own, { words = "", conditions = { { is = "number from to", name = "rating", to = 4 } } }), 0)
	eq(#find(world, own, { words = "", conditions = { { is = "any of", conditions = { { is = "is so", name = "finished", is_so = true }, { is = "text is", name = "tag", text = "a,b" } } } } }), 1)
	-- The thing is gone, what was said about it isn't.
	own.games[1] = nil
	eq(world.ask(mark.open).is, "failed")
	eq(#find(world, own, property.anything), 1)
	eq(world.ask(function(told) return own.shelf.put_on({ thing = { neither = true }, properties = {} }, told) end).is, "failed")
end

-- What is on a shelf and can't be understood, as others have written it, is told beside what is found.
function CHECKS.what_cannot_be_read_is_told(world, own)
	put(world, own, PAGE, { property.title("Whole") })
	local text = own.own.read(own.file_name)
	own.own.write(own.file_name, own.file_name == "bookmarks.html" and text:gsub("</DL>", "    <DT><A NAME=\"x\">Broken</A>\n</DL>") or "nonsense\n\n" .. text .. '{"note":"page x","properties":[{"name":"a"}]}\n')
	local found = world.value(function(told) return own.shelf.find({ words = "whole", conditions = {} }, told) end)
	eq(#found.items, 1)
	local lost = {}
	for i, one in ipairs(found.losses) do lost[i] = one.what .. ": " .. one.why end
	eq(table.concat(lost, ", "), own.file_name == "bookmarks.html" and "a bookmark: it has no address" or "line 1: it isn't a valid mark, a property in line 4: it isn't a property")
	world.value(found.items[1].take_out)
	assert(own.own.read(own.file_name):find(own.file_name == "bookmarks.html" and "Broken" or "nonsense", 1, true))
end

local tests = neighbors.each(support, IMPLS, CHECKS)

function tests.bookmarks_of_a_browser()
	local world = neighbors.new(support)
	local own = IMPLS.as_browsers_do(world)
	-- As Firefox writes them, with made-up pages.
	local text = "<!DOCTYPE NETSCAPE-Bookmark-file-1>\n<!-- This is an automatically generated file. -->\n<TITLE>Bookmarks</TITLE>\n<H1>Bookmarks Menu</H1>\n\n<DL><p>\n    <DT><H3 ADD_DATE=\"1\">News &amp; more</H3>\n    <DL><p>\n        <DT><A HREF=\"https://example.org/a\" ADD_DATE=\"1600000000\" ICON=\"data:x\" TAGS=\"x,y\">A&#39;s</A>\n        <DD>about it\n        <DT><A HREF=\"https://example.org/b\">B</A>\n    </DL><p>\n    <HR>    <DT><A HREF=\"place:sort=8\">C</A>\n</DL>\n"
	own.own.write("bookmarks.html", text)
	local all = find(world, own, property.anything)
	eq(#all, 3)
	eq(property.texts(all[1].properties, "title")[1], "A's")
	eq(property.texts(all[1].properties, "folder")[1], "News & more")
	eq(property.texts(all[1].properties, "note")[1], "about it")
	eq(#property.texts(all[3].properties, "folder"), 0)
	put(world, own, PAGE, { property.title("D") })
	world.value(all[2].take_out)
	local after = own.own.read("bookmarks.html")
	eq(after, (text:gsub("        <DT><A HREF=\"https://example.org/b\">B</A>\n", ""):gsub("</DL>\n$", function() return "    <DT><A HREF=\"https://example.org/?a=1&amp;b=&quot;2&quot;\">D</A>\n</DL>\n" end)))
	world.close()
end

function tests.across_everything()
	local world = neighbors.new(support)
	local tools = world.tools
	local function listing(...)
		local parts = { ... }
		local function part(i) return function(told)
			return results.later(tools, told, results.part(parts[i], parts[i + 1] and part(i + 1) or nil))
		end end
		return part(1)
	end
	local function named(text) return { property.title(text) } end
	local slow, is_stopped = nil, false
	local sources = {
		{ name = "songs", findable = finding.by_looking(listing({ "red song" }, { "blue" }, { "another red" }), named) },
		{ name = "away", findable = { find = function(_, told) return results.later(tools, told, results.failed("no network")) end } },
		{ name = "slow", findable = { find = function(_, told)
			slow = told
			return { stop = function() is_stopped = true end }
		end } },
		{ name = "games", findable = finding.changed(finding.by_looking(function(told) return results.later(tools, told, results.part({ { title = "Red game" } }, nil, { { what = "x.desktop", why = "no title" } })) end, function(one) return named(one.title) end), function(one) return one.title end) },
	}
	local all = finding.all(tools, sources)
	local heard, lost = {}, {}
	local function hear(part)
		for _, one in ipairs(part.losses) do lost[#lost + 1] = one.what .. ": " .. one.why end
		for _, one in ipairs(part.items) do heard[#heard + 1] = one.source_name .. ": " .. (one.is == "found" and one.thing or one.result.why) end
		return part.list_more
	end
	local wanted = { words = "red", conditions = {} }
	local more = hear(world.value(function(told) return all.find(wanted, told) end))
	while #heard < 3 do more = hear(world.value(more)) end
	table.sort(heard)
	eq(table.concat(heard, ", "), "away: no network, games: Red game, songs: red song")
	eq(table.concat(lost, ", "), "games: x.desktop: no title")
	-- The rest of the songs is only asked for now.
	more = hear(world.value(more))
	eq(heard[4], "songs: another red")
	assert(more, "one of them isn't done")
	local last = nil
	more(function(result) last = result end)
	tools.wake(function() slow(results.part({ "red and slow" }, nil)) end, tools.now_ms() + 20)
	world.run(function() return last end)
	eq(hear(last.value), nil)
	eq(heard[5], "slow: red and slow")
	eq(#world.value(function(told) return finding.all(tools, {}).find(wanted, told) end).items, 0)
	local running = all.find(wanted, function() end)
	running.stop()
	eq(is_stopped, true)
	-- A search across everything is a place like any other.
	local outer = finding.all(tools, { { name = "all", findable = finding.all(tools, { sources[1] }) } })
	eq(world.value(function(told) return outer.find(wanted, told) end).items[1].thing.thing, "red song")
	world.close()
end

return tests
