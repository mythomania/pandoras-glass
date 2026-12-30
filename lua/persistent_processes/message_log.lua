-- The messages that are kept of one program, in the order of their numbers. Each step costs as much as the messages that it is about, however many there are.
--
--   log.new() -> a MessageLog
--     add_message(written_by, text, at) -> its number. drop_messages(shortening, is_urgent) -> why they weren't, or nil. is_urgent: who hasn't heard them all yet doesn't prevent it, but
--       has lost track then
--     kept_bytes(): how much memory they take, about. last_written(): the number of the last one by "us", 0 for none. lost_count(): how many were dropped as a loss
--     read_after(number) -> a LogReader, or nil if one of those after that was dropped, or stands for this one, too: it can have said what nothing else says to who knows the ones before. next_message(): the next one, or nil for now. heard_until(): the number of the last one
--       that it gave. has_lost_track(): there is nothing for it any more. stop_reading(): it holds up no shortening after that
local kept_programs = require("persistent_processes.persistent_process")

local M = {}

--: local KeptMessage = kept_programs.KeptMessage
-- Of one that is gone, earlier still leads to one that isn't.
--: KeptLink = { kept_message = KeptMessage, link_before = Optional(KeptLink), link_after = Optional(KeptLink), was_dropped = Boolean }
--: LogReader = { next_message = Function({}, { Optional(KeptMessage) }), stop_reading = Function({}, {}), heard_until = Function({}, { Number }), has_lost_track = Function({}, { Boolean }), lose_track = Function({}, {}) }
--: MessageLog = { add_message = Function({ kept_programs.WrittenBy, String, Number }, { Number }), drop_messages = Function({ kept_programs.Shortening, Boolean }, { Optional(String) }), kept_bytes = Function({}, { Number }), last_written = Function({}, { Number }), lost_count = Function({}, { Number }), read_after = Function({ Number }, { Optional(LogReader) }) }

-- What each message takes besides its text (bytes), about, so that very many small ones count, too.
local EACH = 200

function M.new()
	--: returns(MessageLog)
	-- Before the first: never gone.
	local nothing = { discriminator = "message", message_number = 0, stands_from = 0, written_by = "us", message_text = "", told_at_unix_seconds = 0 } --: is(nothing, KeptMessage)
	local head = { kept_message = nothing, was_dropped = false } --: is(head, KeptLink)
	local tail, by_number, readers = head, {}, {}
	--: is(by_number, Map(Number, KeptLink)); is(readers, Set(LogReader))
	local bytes, last, last_written, lost, last_dropped = 0, 0, 0, 0, 0

	local function drop(link)
		--: is(link, KeptLink)
		--: returns()
		local earlier, later = link.link_before or head, link.link_after
		earlier.link_after = later
		if later then later.link_before = earlier else tail = earlier end
		link.was_dropped, last_dropped = true, math.max(last_dropped, link.kept_message.message_number)
		by_number[link.kept_message.message_number] = nil
		bytes = bytes - #link.kept_message.message_text - EACH
	end

	return { add_message = function(written_by, text, at)
		last = last + 1
		if written_by == "us" then last_written = last end
		local message = { discriminator = "message", message_number = last, stands_from = last, written_by = written_by, message_text = text, told_at_unix_seconds = at } --: is(message, KeptMessage)
		local link = { kept_message = message, link_before = tail, was_dropped = false } --: is(link, KeptLink)
		tail.link_after = link
		tail, by_number[last] = link, link
		bytes = bytes + #text + EACH
		return last
	end, drop_messages = function(shortening, is_urgent)
		local text, links = shortening.stand_in_text, {}
		local first, final, before = nil, nil, 0
		--: is(first, Optional(KeptLink)); is(final, Optional(KeptLink)); is(links, List(KeptLink))
		for _, number in ipairs(shortening.shortened_numbers) do
			local link = by_number[number]
			if number <= before then return "the numbers aren't in order" end
			before = number
			if link then
				first, final = first or link, link
				links[#links + 1] = link
			elseif text then return "one of the messages isn't there any more" end
		end
		if not first or not final then return nil end
		for reader in pairs(readers) do
			if reader.heard_until() < final.kept_message.message_number then
				if not is_urgent then return "somebody hasn't heard all of them yet" end
				reader.lose_track()
			end
		end
		for _, link in ipairs(links) do if link ~= final or not text then drop(link) end end
		if shortening.is_loss then lost = lost + #links end
		if text then
			local old = final.kept_message
			bytes = bytes + #text - #old.message_text
			final.kept_message = { discriminator = "message", message_number = old.message_number, stands_from = first.kept_message.stands_from, written_by = old.written_by, message_text = text, told_at_unix_seconds = old.told_at_unix_seconds }
		end
		return nil
	end, kept_bytes = function() return bytes end, last_written = function() return last_written end, lost_count = function() return lost end, read_after = function(after)
		if after > 0 and last_dropped > after then return nil end
		-- From the end, as whoever comes back has missed only the last ones.
		local at = after <= 0 and head or tail
		while at ~= head and at.kept_message.message_number > after do
			if at.kept_message.stands_from <= after then return nil end
			at = at.link_before or head
		end
		local heard, is_lost = after, false
		local reader = { next_message = function()
			if is_lost then return nil end
			while at.was_dropped do at = at.link_before or head end
			local later = at.link_after
			if not later then return nil end
			at, heard = later, later.kept_message.message_number
			return later.kept_message
		end, stop_reading = function() end, heard_until = function() return is_lost and math.huge or heard end, has_lost_track = function() return is_lost end, lose_track = function() is_lost = true end } --: is(reader, LogReader)
		reader.stop_reading = function() readers[reader] = nil end
		readers[reader] = true
		return reader
	end }
end

return M
