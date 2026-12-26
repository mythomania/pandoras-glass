-- What somebody publishes one after the other: news, a blog, a podcast, the videos of a channel.
--
--   Feed:
--     read_about(told)
--     list_entries(told): the newest first, as far back as the source has them
--     find_one(key, told): the Entry with this key, or nil if the source doesn't have it any more. No source can be asked for one alone, so it takes as long as list_entries
--     follow_new_entries(follower): each that is published from then on, the oldest first. can_have_missed_some: more came in between than the source still has
--   Entry: key: which one of its feed it is, also after a new start and once its text was changed. text: what it says itself, which is often only the beginning; page_address: where all of it is, or ""
--     list_media(told): what there is to hear or see with it, such as the sound of a podcast; the same thing several times if there's a choice, the best first
--   Medium.save(place, told): into a new file there. size_bytes, seconds, height_pixels: nil: it isn't said
--
--   feed.source(tools, feed) -> a finding.sources Source of the same, for finding.indexed
--   feed.properties_of(entry), feed.findable(tools, feed) -> for finding (docs/finding.md)
local finding = require("finding.finding")
local folders = require("folders.folder")
local property = require("finding.property")
local results = require("results")
local sources = require("finding.sources")

local M = {}

--: local Running = results.Running
--: About = { title = String, text = results.Content(String), page_address = String }
--: MediumType = OneOf("sound", "film", "other")
--: Medium = { is = MediumType, label = String, content_type = String, size_bytes = Optional(Number), seconds = Optional(Number), height_pixels = Optional(Number), save = Function({ folders.NewPlace, results.Told(folders.PlacedFile) }, { Running }) }
--: Entry = { key = results.Key(String), title = String, text = results.Content(String), page_address = String, authors = List(String), tags = List(String), published_at_unix_seconds = Optional(Number), list_media = results.ReadOnly(Function({ results.Told(List(Medium)) }, { Running })) }
--: Feed = { read_about = results.ReadOnly(Function({ results.Told(About) }, { Running })), list_entries = results.ReadOnly(Function({ results.Told(results.Part(Entry)) }, { Running })), find_one = results.ReadOnly(Function({ String, results.Told(Optional(Entry)) }, { Running })), follow_new_entries = results.ReadOnly(Function({ results.Follower(Entry) }, { Running })) }

function M.properties_of(entry)
	--: is(entry, Entry)
	local all = { property.title(entry.title), { is = "text", name = "text", text = entry.text } }
	--: is(all, List(property.Property))
	for _, one in ipairs(entry.tags) do all[#all + 1] = property.tag(one) end
	for _, one in ipairs(entry.authors) do all[#all + 1] = property.person(one) end
	local at = entry.published_at_unix_seconds
	if at then all[#all + 1] = { is = "time", name = "published", unix_seconds = at } end
	return all
end
--: is_function(M.properties_of, { Entry }, { List(property.Property) })

function M.findable(feed)
	--: is(feed, Feed)
	return finding.by_looking(feed.list_entries, M.properties_of)
end
--: is_function(M.findable, { Feed }, { finding.Findable(Entry) })

-- What is new is heard, what is gone isn't.
function M.source(tools, feed)
	--: is(tools, results.Tools); is(feed, Feed)
	return sources.listed({ tools = tools, list = feed.list_entries, key_of = function(entry) return entry.key end, find_one = nil, properties_of = M.properties_of, follow = nil, again_ms = sources.AGAIN_MS })
end
--: is_function(M.source, { results.Tools, Feed }, { sources.Source(Entry) })

-- For impls whose source can only be asked for all.
function M.find_one(list, key, told)
	--: is(list, Function({ results.Told(List(Entry)) }, { Running }))
	--: is(key, String)
	--: is(told, results.Told(Optional(Entry)))
	return list(function(listed)
		if listed.is ~= "done" then return told(listed) end
		for _, one in ipairs(listed.value) do if one.key == key then return told(results.done(one)) end end
		told(results.done(nil))
	end)
end
--: is_function(M.find_one, { Function({ results.Told(List(Entry)) }, { Running }), String, results.Told(Optional(Entry)) }, { Running })

-- The same: follows by asking every_ms.
function M.following(tools, list, every_ms, follower)
	--: is(tools, results.Tools)
	--: is(list, Function({ results.Told(List(Entry)) }, { Running }))
	--: is(every_ms, Number)
	--: is(follower, results.Follower(Entry))
	local steps, own, known = results.steps(), results.steady(follower), nil
	--: is(known, Optional(Set(String)))
	local function look()
		if steps.is_stopped() then return end
		steps.now(list(function(result)
			if steps.is_stopped() then return end
			local again_ms = every_ms
			if result.is == "done" then
				local before, now, fresh = known, {}, {}
				--: is(now, Set(String)); is(fresh, List(Entry))
				for _, one in ipairs(result.value) do
					local id = one.key
					if before and not before[id] then fresh[#fresh + 1] = one end
					now[id] = true
				end
				for id in pairs(before or {}) do now[id] = true end
				known = now
				-- If none is known, there were more in between than it has.
				local is_gap = before ~= nil and #fresh > 0 and #fresh == #result.value
				if is_gap then own.interrupted("more came than the source still has") end
				own.started({ can_have_missed_some = is_gap })
				for i = #fresh, 1, -1 do
					local one = fresh[i]
					if one then own.heard(one) end
				end
			elseif result.is == "not now" then
				own.interrupted(result.why)
				again_ms = math.max(result.again_in_ms or 0, every_ms)
			else own.interrupted(results.why(result)) end
			tools.wake(look, tools.now_ms() + again_ms)
		end))
	end
	--: is_function(look, {}, {})
	tools.wake(look, tools.now_ms())
	return steps.running
end
--: is_function(M.following, { results.Tools, Function({ results.Told(List(Entry)) }, { Running }), Number, results.Follower(Entry) }, { Running })

return M
