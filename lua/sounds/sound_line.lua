-- One stream of samples to a device or from it, with a rate that doesn't change while it is open.
--
--   SoundLines: what a program may play on, or record from. Handing out a line for recording lets its owner listen
--     open(wanted, told): "not now" if another program has the device for itself
--   Wanted: channels: 1, 2, 6 or 8, as in sound.output. delay_ms: how much is to be on its way at most; the line says what it became
--   Line:
--     samples_per_second, channels; is_alone: no other program can use the device while this is open
--     follow(follower): "room": so many samples can be written now. "missed": a deadline was missed, and lost_samples weren't heard, nil if nobody knows. "samples": what was recorded, only valid
--       during the call. interrupted: the line is over, as the server or the device went away; open another one
--     write(samples, count) -> how many it took. nil for a line that records. Never waits
--     find_delay_samples() -> how many of those written aren't heard yet
--     choose_delay(ms, told): nil where the delay isn't this program's to choose
--     close()
local memories = require("bind.memory")
local results = require("results")

--: local Floats = memories.Floats
--: local Running = results.Running
--: Wanted = { channels = Number, delay_ms = Number }
--: Room = { is = "room", samples = Number }
--: Missed = { is = "missed", lost_samples = Optional(Number) }
--: Recorded = { is = "samples", samples = Floats, count = Number }
--: Happening = OneOf(Room, Missed, Recorded)
--: Line = { samples_per_second = Number, channels = Number, is_alone = Boolean, follow = Function({ results.Follower(Happening) }, { Running }), write = Optional(Function({ Floats, Number }, { Number })), find_delay_samples = Function({}, { Number }), choose_delay = Optional(Function({ Number, results.Told(results.Nothing) }, { Running })), close = Function({}, {}) }
--: SoundLines = { name = String, open = Function({ Wanted, results.Told(Line) }, { Running }) }

return {}
