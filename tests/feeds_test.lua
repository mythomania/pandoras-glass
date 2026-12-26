-- Feeds: the same tests for Atom, RSS and JSON Feed as a site sends them, and for yt-dlp with a made-up channel, which it knows as one of the sites without a way of their own.
local json = require("web.json")
local made_up_site = require("made_up_site")
local neighbors = require("neighbors")
local support = ...
local eq = support.eq

local SOUND = ("made up sound "):rep(5000)
local WRITE = {}
local function rss_date(day) return ("%02d Mar 2026 10:00:00 +0200"):format(day) end
function WRITE.rss(entries, base)
	local items = {}
	for i, one in ipairs(entries) do
		items[i] = ('<item><title>%s</title><link>%s/%s</link><guid isPermaLink="false">%s</guid><category>tea</category><dc:creator>Ann</dc:creator><pubDate>%s</pubDate><description>&lt;p>About &lt;b>%s&lt;/b> &amp;amp; more</description>'
			.. '<enclosure url="%s/%s.mp3" length="%d" type="audio/mpeg"/><itunes:duration>01:02</itunes:duration></item>'):format(one.title, base, one.id, one.id, rss_date(one.day), one.title, base, one.id, #SOUND)
	end
	return "application/rss+xml", '<rss version="2.0" xmlns:itunes="http://www.itunes.com/dtds/podcast-1.0.dtd" xmlns:dc="http://purl.org/dc/elements/1.1/"><channel><title>Tea talk</title><link>/tea</link><description>All of it</description>' .. table.concat(items) .. "</channel></rss>"
end
function WRITE.atom(entries, base)
	local items = {}
	for i, one in ipairs(entries) do
		items[i] = ('<entry><title>%s</title><id>%s</id><link href="%s"/><category term="tea"/><author><name>Ann</name></author><published>2026-03-%02dT10:00:00+02:00</published><updated>2026-05-01T00:00:00Z</updated><content type="html">&lt;p>About &lt;b>%s&lt;/b> &amp;amp; more</content>'
			.. '<link rel="enclosure" href="%s.mp3" length="%d" type="audio/mpeg"/></entry>'):format(one.title, one.id, one.id, one.day, one.title, one.id, #SOUND)
	end
	return "application/atom+xml", '<feed xmlns="http://www.w3.org/2005/Atom"><title>Tea talk</title><subtitle>All of it</subtitle><id>1</id><link href="/tea"/><updated>2026-05-01T00:00:00Z</updated>' .. table.concat(items) .. "</feed>"
end
function WRITE.json(entries, base)
	local items = {}
	for i, one in ipairs(entries) do
		items[i] = ('{"id":"%s","title":"%s","url":"%s/%s","content_html":"<p>About <b>%s</b> &amp; more","tags":["tea"],"authors":[{"name":"Ann"}],"date_published":"2026-03-%02dT10:00:00+02:00","attachments":[{"url":"%s.mp3","mime_type":"audio/mpeg","size_in_bytes":%d,"duration_in_seconds":62}]}')
			:format(one.id, one.title, base, one.id, one.title, one.day, one.id, #SOUND)
	end
	return "application/feed+json", ('{"version":"https://jsonfeed.org/version/1.1","title":"Tea talk","description":"All of it","home_page_url":"/tea","items":[%s]}'):format(table.concat(items, ","))
end

local function site(world, format)
	local own = { entries = { { id = "two", title = "Green", day = 2 }, { id = "one", title = "Black", day = 1 } }, asked = 0, same = 0 }
	own.serving = made_up_site(world, function(request)
		if request.target == "/feed" then
			if own.is_busy then return 503, {}, "" end
			own.asked = own.asked + 1
			local kind, text = WRITE[format](own.entries, "http://127.0.0.1:" .. own.serving.port)
			local tag = ('"%d"'):format(#own.entries)
			if request.headers["if-none-match"] == tag then
				own.same = own.same + 1
				return 304, { ETag = tag }, ""
			end
			return 200, { ["Content-Type"] = kind, ETag = tag }, text
		end
		if request.target:find("%.mp3$") then return 200, { ["Content-Type"] = "audio/mpeg" }, SOUND end
		if request.target == "/two" or request.target == "/one" then
			return 200, { ["Content-Type"] = "text/html" }, ('<html><head><title>%s</title></head><body><video src="%s.mp3"></video></body></html>'):format(request.target, request.target)
		end
		return 404, {}, "nothing"
	end)
	own.address = "http://127.0.0.1:" .. own.serving.port .. "/feed"
	return own
end

local IMPLS, CHECKS = {}, {}
local formats
local function fetched(world, format)
	local own = site(world, format)
	local function text(name) return support.read(support.root .. "/data/net/" .. name) end
	formats = formats or require("net.feeds").formats({ text("atom.rnc"), text("rss.added.rnc") })
	local visitor = require("net.visiting")({ tools = world.tools, headers = {}, keeps_cookies = false, reach_of = function(_, _, port) return world.to(port) end })
	return { site = own, says_all = true, feed = require("feeds.fetched")({ tools = world.tools, visitor = visitor, formats = formats, address = own.address, read_html = require("pages.html").reader(text("html-entities.txt")), every_ms = 50 }) }
end
for format in pairs(WRITE) do IMPLS["as_" .. format] = function(world) return fetched(world, format) end end
function IMPLS.by_yt_dlp(world)
	local own, there = site(world, "rss"), world.directory()
	local program = assert(world.commands.open(world.need("yt-dlp", "YT_DLP")))
	return { site = own, feed = require("feeds.yt_dlp")({ tools = world.tools, program = program, environment = { "PATH=/nonexistent", "HOME=" .. world.home, "PYTHONDONTWRITEBYTECODE=1" }, address = own.address,
		place = world.commands.place(there.path, "write"), folder = world.folder(there.path), every_ms = 50 }) }
end

function CHECKS.what_it_has(world, own)
	local about = world.value(own.feed.read_about)
	eq(about.title, "Tea talk")
	if own.says_all then
		eq(about.text, "All of it")
		eq(about.page_address, own.site.address:gsub("feed$", "tea"))
	end
	local all = world.value(own.feed.list_entries).items
	eq(#all, 2)
	local first = all[1]
	eq(first.title, "Green")
	assert(first.text:find("Green", 1, true), first.text)
	if own.says_all then
		eq(first.text, "About Green & more")
		eq(first.page_address, own.site.address:gsub("feed$", "two"))
		eq(first.authors[1], "Ann")
		eq(first.tags[1], "tea")
		eq(first.published_at_unix_seconds, 1772438400)
	end
end

function CHECKS.what_there_is_to_hear(world, own)
	local entry = world.value(own.feed.list_entries).items[1]
	local media = world.value(entry.list_media)
	eq(#media, 1)
	eq(media[1].is, "sound")
	assert(media[1].size_bytes == nil or media[1].size_bytes == #SOUND)
	local there = world.directory()
	local result, last = nil, nil
	local running = media[1].save({ folder = world.folder(there.path), name = "saved.mp3" }, function(one) result = one end)
	if running.follow_progress then running.follow_progress(function(progress) last = progress.done end) end
	world.run(function() return result end)
	eq(result.is, "done", result.why)
	assert(there.read("saved.mp3") == SOUND, "it isn't what it was")
	eq(last, #SOUND)
	-- What is there stays.
	eq(world.ask(function(told) return media[1].save({ folder = world.folder(there.path), name = "saved.mp3" }, told) end).is, "failed")
end

function CHECKS.hearing_of_new_ones(world, own)
	local heard, state = {}, ""
	local running = own.feed.follow_new_entries({ started = function(gap) state = gap.can_have_missed_some and "started again" or "started" end, interrupted = function() state = "interrupted" end, heard = function(entry) heard[#heard + 1] = entry.title end })
	world.run(function() return state == "started" end)
	eq(#heard, 0)
	table.insert(own.site.entries, 1, { id = "three", title = "White", day = 3 })
	table.insert(own.site.entries, 1, { id = "four", title = "Red", day = 4 })
	world.run(function() return #heard == 2 end)
	eq(table.concat(heard, " "), "White Red")
	own.site.is_busy = true
	world.run(function() return state == "interrupted" end)
	own.site.is_busy = false
	world.run(function() return state == "started" end)
	own.site.entries = { { id = "nine", title = "Mint", day = 9 } }
	world.run(function() return heard[3] end)
	eq(state, "started again")
	running.stop()
	if own.says_all then assert(own.site.same > 0, "it never said that it knows it already") end
end

function CHECKS.what_is_not_a_feed(world, own)
	own.site.is_busy = true
	eq(world.ask(own.feed.list_entries).is, "not now")
	own.site.is_busy = false
	own.site.serving.close()
	eq(world.ask(own.feed.list_entries).is, "not now")
end

function CHECKS.finding_in_it(world, own)
	local findable = require("feeds.feed").findable(own.feed)
	local found = world.value(function(told) return findable.find({ words = "black", conditions = {} }, told) end)
	eq(#found.items, 1)
	eq(found.items[1].title, "Black")
end

neighbors.add_watched(IMPLS, "as_atom", require("feeds.feed_watched").Feed, "feed")
return neighbors.each(support, IMPLS, CHECKS)
