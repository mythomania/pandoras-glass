-- What somebody publishes one after the other: news, a blog, a podcast, the videos of a channel.
--
--   Feed:
--     read_about(told)
--     list_entries(told): the newest first, as far back as the source has them
--     find_one(key, told): the Entry with this key, or nil if the source doesn't have it any more. No source can be asked for one alone, so it takes as long as list_entries
--     follow_new_entries(follower): each that is published from then on, the oldest first. can_have_missed_events: more came in between than the source still has
--   Entry: key: which one of its feed it is, also after a new start and once its text was changed. text: what it says itself, which is often only the beginning; page_address: where all of it is, or ""
--     list_media(told): what there is to hear or see with it, such as the sound of a podcast; the same thing several times if there's a choice, the best first
--   Medium.save(place, told): into a new file there. size_bytes, seconds, height_pixels: nil: it isn't said
--
--   feed.source(tools, feed) -> a search.index_source Source of the same, for search.indexed_source
--   feed.properties_of(entry), feed.findable(tools, feed) -> for finding (docs/finding.md)
local finding = require("search.searchable")
local folders = require("folders.folder")
local property = require("search.property")
local results = require("results")
local sources = require("search.index_source")

local M = {}

--: local Running = results.Operation
--: About = { title = String, text = results.Content(String), page_address = String }
--: MediumType = OneOf("sound", "film", "other")
local Medium = {} --: is_interface(Medium)
Medium.discriminator = {} --: is_interface_field(Medium.discriminator, MediumType)
Medium.label = {} --: is_interface_field(Medium.label, String)
Medium.content_type = {} --: is_interface_field(Medium.content_type, String)
Medium.size_bytes = {} --: is_interface_field(Medium.size_bytes, Optional(Number))
Medium.seconds = {} --: is_interface_field(Medium.seconds, Optional(Number))
Medium.height_pixels = {} --: is_interface_field(Medium.height_pixels, Optional(Number))
function Medium.save(medium_destination, on_medium_save_result)
	--: is(medium_destination, folders.EntryDestination)
	--: is(on_medium_save_result, results.ResultCallback(folders.FileEntry))
	--: returns(Running)
end
local Entry = {} --: is_interface(Entry)
Entry.key = {} --: is_interface_field(Entry.key, results.Key(String))
Entry.title = {} --: is_interface_field(Entry.title, String)
Entry.text = {} --: is_interface_field(Entry.text, results.Content(String))
Entry.page_address = {} --: is_interface_field(Entry.page_address, String)
Entry.authors = {} --: is_interface_field(Entry.authors, List(String))
Entry.tags = {} --: is_interface_field(Entry.tags, List(String))
Entry.published_at_unix_seconds = {} --: is_interface_field(Entry.published_at_unix_seconds, Optional(Number))
function Entry.list_media(on_entry_list_media_result)
	--: is(on_entry_list_media_result, results.ResultCallback(List(Medium)))
	--: returns(Running)
end
local Feed = {} --: is_interface(Feed)
function Feed.read_about(on_feed_read_about_result)
	--: is(on_feed_read_about_result, results.ResultCallback(About))
	--: returns(Running)
end
function Feed.list_entries(on_feed_list_entries_result)
	--: is(on_feed_list_entries_result, results.ResultCallback(results.ListPage(Entry)))
	--: returns(Running)
end
function Feed.find_one(feed_entry_key, on_feed_find_one_result)
	--: is(feed_entry_key, results.Key(String))
	--: is(on_feed_find_one_result, results.ResultCallback(Optional(Entry)))
	--: returns(Running)
end
function Feed.follow_new_entries(feed_follow_new_entries_event_listener)
	--: is(feed_follow_new_entries_event_listener, results.EventListener(Entry))
	--: returns(Running)
end

function M.properties_of(entry)
	--: is(entry, Entry)
	--: returns(List(property.Property))
	local all = { property.create_title_property(entry.title), { discriminator = "text", name = "text", text = entry.text } }
	--: is(all, List(property.Property))
	for _, one in ipairs(entry.tags) do all[#all + 1] = property.create_tag_property(one) end
	for _, one in ipairs(entry.authors) do all[#all + 1] = property.create_person_property(one) end
	local at = entry.published_at_unix_seconds
	if at then all[#all + 1] = { discriminator = "time", name = "published", unix_seconds = at } end
	return all
end

function M.findable(feed)
	--: is(feed, Feed)
	--: returns(finding.SearchableSource(Entry))
	return finding.create_searchable_from_list(feed.list_entries, M.properties_of)
end

-- What is new is heard, what is gone isn't.
function M.source(tools, feed)
	--: is(tools, results.EventLoop); is(feed, Feed)
	--: returns(sources.IndexSource(Entry))
	return sources.create_index_source_from_list({ event_loop = tools, list_all_items = feed.list_entries, get_key = function(entry) return entry.key end, find_item_by_key = nil, properties_from_item = M.properties_of, subscribe_to_item_changes = nil, check_interval_ms = sources.DEFAULT_CHECK_INTERVAL_MS })
end

-- For impls whose source can only be asked for all.
function M.find_one(list, key, told)
	--: is(list, Function({ results.ResultCallback(List(Entry)) }, { Running }))
	--: is(key, String)
	--: is(told, results.ResultCallback(Optional(Entry)))
	--: returns(Running)
	return list(function(listed)
		if listed.discriminator ~= "done" then return told(listed) end
		for _, one in ipairs(listed.value) do if one.key == key then return told(results.success(one)) end end
		told(results.success(nil))
	end)
end

-- The same: follows by asking every_ms.
function M.following(tools, list, every_ms, follower)
	--: is(tools, results.EventLoop)
	--: is(list, Function({ results.ResultCallback(List(Entry)) }, { Running }))
	--: is(every_ms, Number)
	--: is(follower, results.EventListener(Entry))
	--: returns(Running)
	local steps, own, known = results.create_operation_sequence(), results.create_order_enforcing_listener(follower), nil
	--: is(known, Optional(Set(String)))
	local function look()
		--: returns()
		if steps.is_canceled() then return end
		steps.set_current_operation(list(function(result)
			if steps.is_canceled() then return end
			local again_ms = every_ms
			if result.discriminator == "done" then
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
				if is_gap then own.on_interrupted("more came than the source still has") end
				own.on_started({ can_have_missed_events = is_gap })
				for i = #fresh, 1, -1 do
					local one = fresh[i]
					if one then own.on_event(one) end
				end
			elseif result.discriminator == "not now" then
				own.on_interrupted(result.error_message)
				again_ms = math.max(result.retry_after_ms or 0, every_ms)
			else own.on_interrupted(results.error_message_from_result(result)) end
			tools.schedule(look, tools.now_ms() + again_ms)
		end))
	end
	tools.schedule(look, tools.now_ms())
	return steps.operation
end

M.Medium, M.Entry, M.Feed = Medium, Entry, Feed
M.feed_interface_function_effects = {
	[Entry.list_media] = { changes_nothing_observable = true },
	[Feed.read_about] = { changes_nothing_observable = true },
	[Feed.list_entries] = { changes_nothing_observable = true },
	[Feed.find_one] = { changes_nothing_observable = true },
	[Feed.follow_new_entries] = { changes_nothing_observable = true },
}
--: is(M.feed_interface_function_effects, Map(InterfaceMember, results.InterfaceFunctionEffects))

return M
