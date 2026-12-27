-- One thing plays in the whole app at a time among those that say so here: the audio files that folders play (everything.playing_here), and
-- those in windows of their own (everything.ways.film), but no videos. Whatever begins stops the one before: a folder's ends, a window's is paused,
-- and a window that opens the file that plays takes it over where it is (everything.ways.film).
--
--   one_playing.new() -> Stage
--     begin(holder): the holder before is told to stop, and this one is the holder
--     leave(holder): it stopped by itself
--     hand(at) -> where the thing at that address is, if the holder plays it, which is stopped then; or nil
--   Holder: at: the address of what it plays. state(): where it is. stop(): also called when it's paused or over, and does nothing then
local M = {}

-- position: seconds. volume: from 0 to 1, as it is when not muted.
--: Handed = {
--:   position = Number,
--:   volume = Number,
--:   is_muted = Boolean,
--:   speed = Number,
--:   is_playing = Boolean,
--: }
--: Holder = {
--:   at = String,
--:   state = Function({}, { Handed }),
--:   stop = Function({}, {}),
--: }
--: Stage = {
--:   begin = Function({ Holder }, {}),
--:   leave = Function({ Holder }, {}),
--:   hand = Function({ String }, { Optional(Handed) }),
--: }

function M.new()
	local holder = nil --: is(holder, Optional(Holder))
	local own = { begin = function(new)
		local before = holder
		holder = new
		if before and before ~= new then before.stop() end
	end, leave = function(one)
		if holder == one then holder = nil end
	end, hand = function(at)
		local now = holder
		if not now or now.at ~= at then return nil end
		local state = now.state()
		holder = nil
		now.stop()
		return state
	end } --: is(own, Stage)
	return own
end
--: is_function(M.new, {}, { Stage })

return M
