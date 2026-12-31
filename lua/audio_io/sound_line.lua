-- One stream of samples to a device or from it, with a rate that doesn't change while it is open.
--
--   SoundLines: what a program may play on, or record from. Handing out a line for recording lets its owner listen
--     open(wanted, told): "not now" if another program has the device for itself
--   Wanted: channels: 1, 2, 6 or 8, as in audio_io.pulse_sound_output. delay_ms: how much is to be on its way at most; find_delay_samples says what it became
--   Line:
--     samples_per_second, channels; is_alone: no other program can use the device while this is open. That depends on the device, too: some cards play several streams by themselves
--     A sample is one number for each channel here, wherever samples are counted
--     follow(follower): a line for recording records only while somebody follows. "room": so many samples can be written now, told again only after something was written. "missed": a deadline was missed, and lost_samples weren't heard, nil if nobody knows. "samples": what was recorded, only valid
--       during the call. interrupted: the line is over, as the server or the device went away; open another one
--     write(samples, count) -> how many it took. nil for a line that records. Never waits
--     rest(): what was written is all for now, so when it has all been heard no deadline is missed, until something is written again. That is then heard at once, and not after silence. nil for a line
--       that records
--     find_delay_samples() -> how many of those written aren't heard yet; and for recording, how many were recorded since the last one that was told
--     knows_delay(): whether that is all of it. False if the server or the device adds something and nobody says how much, and until the line has told of room or samples
--     choose_delay(ms, told): fails if the device has no room for so much. nil where the delay isn't this program's to choose
--     close(): nothing is told after it, and what wasn't heard yet isn't played
--   Who watches is told that a line is opened and closed and what it missed, but neither what is played or recorded nor each time that some of it is.
local memories = require("bind.memory")
local results = require("results")

--: local Floats = memories.Floats
--: local Running = results.Operation
--: SoundLineOptions = { channels = Number, delay_ms = Number }
--: Room = { discriminator = "room", samples = Number }
--: Missed = { discriminator = "missed", lost_samples = Optional(Number) }
--: Recorded = { discriminator = "samples", samples = results.Unobserved(Floats), count = Number }
--: SoundLineEvent = OneOf(results.Unobserved(Room), Missed, results.Unobserved(Recorded))
--: Line = { samples_per_second = Number, channels = Number, has_exclusive_access = Boolean, follow = Function({ results.EventListener(SoundLineEvent) }, { Running }), write = Optional(results.Unobserved(Function({ Floats, Number }, { Number }))), mark_samples_complete = Optional(results.Unobserved(Function({}, {}))), find_delay_samples = results.Unobserved(Function({}, { Number })), knows_delay = results.Unobserved(Function({}, { Boolean })), choose_delay = Optional(results.Idempotent(Function({ Number, results.ResultCallback(results.NoValue) }, { Running }))), close = Function({}, {}) }
--: SoundLines = { name = String, open = Function({ SoundLineOptions, results.ResultCallback(Line) }, { Running }) }

return {}
