-- What is said about things and kept outside of them, finding by it, and one search across many places.
local finding = require("search.searchable")
local in_file = require("resource_annotations.file_shelf")
local marks = require("resource_annotations.mark")
local neighbors = require("pdog_tests.neighbors")
local property = require("search.property")
local results = require("results")
local support = ...
local eq = support.eq

local function async(world, value) return function(told) return results.deliver_later(world.tools, told, value.discriminator and value or results.success(value)) end end
local function noting(note) return function(thing)
	local own = note(thing)
	if own then return own end
	return nil, "it isn't one"
end end

-- Pages are tables with an address, games have none: a game is found again by its title among those there are.
local function kinds(world, games)
	return marks.one_of(world.tools, {
		{ name = "page", note = noting(function(thing) return thing.address end), find = function(note, told) return async(world, { address = note })(told) end },
		{ name = "game", note = noting(function(thing) return thing.launch and thing.title end), find = function(note, told)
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
IMPLS.as_lines = shelf_in(require("resource_annotations.json_lines"), kinds, "marks.jsonl")
IMPLS.as_browsers_do = shelf_in(require("resource_annotations.netscape"), function(world)
	return { name = "page", note = noting(function(thing) return thing.address end), find = function(note, told) return async(world, { address = note })(told) end }
end, "bookmarks.html")

local function put(world, own, thing, properties) return world.value(function(told) return own.shelf.put_on({ thing = thing, properties = properties }, told) end) end
local function find(world, own, wanted) return world.value(function(told) return own.shelf.find_items(wanted, told) end).items end
local function tagged(text) return { { discriminator = "text is", name = "tag", text = text } } end

function CHECKS.one_page(world, own)
	eq(#find(world, own, {}), 0)
	local mark = put(world, own, PAGE, { property.create_title_property("A <b> & \"c\" ä"), property.create_tag_property("blue"), property.create_tag_property("to read"), property.create_note_property("one\ntwo &amp;"), { discriminator = "time", name = "added_at", unix_seconds = 1772442000 } })
	eq(world.value(mark.open).address, PAGE.address)
	eq(world.ask(function(told) return own.shelf.put_on({ thing = PAGE, properties = {} }, told) end).discriminator, "failed")
	put(world, own, { address = "https://example.org/2" }, { property.create_title_property("Second"), property.create_tag_property("blue") })
	local all = find(world, own, tagged("BLUE"))
	eq(#all, 2)
	eq(property.list_texts(all[1].properties, "title")[1], "A <b> & \"c\" ä")
	eq(property.list_texts(all[1].properties, "note")[1], "one\ntwo &amp;")
	eq(table.concat(property.list_texts(all[1].properties, "tag"), "|"), "blue|to read")
	eq(world.value(all[1].open).address, PAGE.address)
	eq(#find(world, own, property.conditions_from_search_text("TWO Ä")), 1)
	eq(#find(world, own, { { discriminator = "time from before", name = "added_at", before_unix_seconds = 1772442000 } }), 0)
	eq(#find(world, own, { { discriminator = "not", condition = { discriminator = "has", name = "note" } } }), 1)
	eq(#world.value(function(told) return own.shelf.list_marks_of(PAGE, told) end).value, 1)
	local changed = world.value(function(told) return mark.change({ property.create_title_property("New"), property.create_tag_property("green") }, told) end)
	eq(world.ask(function(told) return mark.change({}, told) end).discriminator, "failed")
	eq(#find(world, own, tagged("blue")), 1)
	eq(#find(world, own, tagged("green")), 1)
	world.value(changed.take_out)
	eq(world.ask(changed.take_out).discriminator, "failed")
	eq(#find(world, own, {}), 1)
	eq(#world.value(function(told) return own.shelf.list_marks_of(PAGE, told) end).value, 0)
end

function CHECKS.what_not_everything_can_hold(world, own)
	local rating = { discriminator = "number", name = "rating", number = 4.5 }
	if own.file_name == "bookmarks.html" then
		eq(world.ask(function(told) return own.shelf.put_on({ thing = PAGE, properties = { rating } }, told) end).discriminator, "failed")
		eq(world.ask(function(told) return own.shelf.put_on({ thing = PAGE, properties = { property.create_tag_property("a,b") } }, told) end).discriminator, "failed")
		eq(world.ask(function(told) return own.shelf.put_on({ thing = GAMES[1], properties = {} }, told) end).discriminator, "failed")
		eq(#find(world, own, {}), 0)
		return
	end
	local mark = put(world, own, GAMES[1], { rating, property.create_tag_property("a,b"), { discriminator = "yes or no", name = "finished", is_true = false } })
	eq(world.value(mark.open), GAMES[1])
	eq(#find(world, own, { { discriminator = "number from to", name = "rating", min_number = 4 } }), 1)
	eq(#find(world, own, { { discriminator = "number from to", name = "rating", max_number = 4 } }), 0)
	eq(#find(world, own, { { discriminator = "any of", conditions = { { discriminator = "is so", name = "finished", is_true = true }, { discriminator = "text is", name = "tag", text = "a,b" } } } }), 1)
	-- The thing is gone, what was said about it isn't.
	own.games[1] = nil
	eq(world.ask(mark.open).discriminator, "failed")
	eq(#find(world, own, {}), 1)
	eq(world.ask(function(told) return own.shelf.put_on({ thing = { neither = true }, properties = {} }, told) end).discriminator, "failed")
end

-- What is on a shelf and can't be understood, as others have written it, is told beside what is found.
function CHECKS.what_cannot_be_read_is_told(world, own)
	put(world, own, PAGE, { property.create_title_property("Whole") })
	local text = own.own.read(own.file_name)
	own.own.write(own.file_name, own.file_name == "bookmarks.html" and text:gsub("</DL>", "    <DT><A NAME=\"x\">Broken</A>\n</DL>") or "nonsense\n\n" .. text .. '{"note":"page x","properties":[{"name":"a"}]}\n')
	local found = world.value(function(told) return own.shelf.find_items(property.conditions_from_search_text("whole"), told) end)
	eq(#found.items, 1)
	local lost = {}
	for i, one in ipairs(found.data_losses) do lost[i] = one.lost_item_description .. ": " .. one.reason end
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
	local all = find(world, own, {})
	eq(#all, 3)
	eq(property.list_texts(all[1].properties, "title")[1], "A's")
	eq(property.list_texts(all[1].properties, "folder")[1], "News & more")
	eq(property.list_texts(all[1].properties, "note")[1], "about it")
	eq(#property.list_texts(all[3].properties, "folder"), 0)
	put(world, own, PAGE, { property.create_title_property("D") })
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
			return results.deliver_later(tools, told, results.success_with_list_page(parts[i], parts[i + 1] and part(i + 1) or nil))
		end end
		return part(1)
	end
	local function named(text) return { property.create_title_property(text) } end
	local slow, is_stopped = nil, false
	local sources = {
		{ name = "songs", searchable_source = finding.create_searchable_from_list(listing({ "red song" }, { "blue" }, { "another red" }), named) },
		{ name = "away", searchable_source = { find_items = function(_, told) return results.deliver_later(tools, told, results.failed("no network")) end } },
		{ name = "slow", searchable_source = { find_items = function(_, told)
			slow = told
			return { cancel = function() is_stopped = true end }
		end } },
		{ name = "games", searchable_source = finding.map_results(finding.create_searchable_from_list(function(told) return results.deliver_later(tools, told, results.success_with_list_page({ { title = "Red game" } }, nil, { { lost_item_description = "x.desktop", reason = "no title" } })) end, function(one) return named(one.title) end), function(one) return one.title end) },
	}
	local all = finding.combine_sources(tools, sources)
	local heard, lost = {}, {}
	local function hear(part)
		for _, one in ipairs(part.data_losses) do lost[#lost + 1] = one.lost_item_description .. ": " .. one.reason end
		for _, one in ipairs(part.items) do heard[#heard + 1] = one.source_name .. ": " .. (one.discriminator == "found" and one.item or one.source_error_result.error_message) end
		return part.list_more
	end
	local wanted = property.conditions_from_search_text("red")
	local more = hear(world.value(function(told) return all.find_items(wanted, told) end))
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
	tools.schedule(function() slow(results.success_with_list_page({ "red and slow" }, nil)) end, tools.now_ms() + 20)
	world.run(function() return last end)
	eq(hear(last.value), nil)
	eq(heard[5], "slow: red and slow")
	eq(#world.value(function(told) return finding.combine_sources(tools, {}).find_items(wanted, told) end).items, 0)
	local running = all.find_items(wanted, function() end)
	running.cancel()
	eq(is_stopped, true)
	-- A search across everything is a place like any other.
	local outer = finding.combine_sources(tools, { { name = "all", searchable_source = finding.combine_sources(tools, { sources[1] }) } })
	eq(world.value(function(told) return outer.find_items(wanted, told) end).items[1].item.item, "red song")
	world.close()
end

return tests
