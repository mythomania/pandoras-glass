-- Where sound comes out and goes in, and how loud.
--
--   SoundDevices:
--     list_outputs(told), list_inputs(told): loudspeakers, headphones; microphones
--     list_playing(told): what programs play now, each on its own
--     list_recording(told): what records now, our own lines too. What can't be seen there is among the losses, so nobody records only if both are empty
--     follow(follower): something about any of these changed. What, the lists say. nil if they can only be looked at again
--   SoundDevice:
--     name: for people. is_usual: whether programs that don't choose get this one, when it was told
--     levels: nil if nothing here can make it louder or quieter, as with JACK and with cards that only have a knob
--     make_usual(told): for all programs that don't choose, also for those that play already. nil if every program chooses for itself
--     plugs: empty if there is nothing to choose, such as one for headphones and for loudspeakers of the same device
--   Playing: program_name, nil if nobody knows. about: what it plays, nil if nobody says so. move_to(device, told): it goes on there; fails for a device that isn't an output of the same SoundDevices
--   Recording: program_name, about: as for Playing. from_name: the device, nil if nobody knows. is_of_output: whether it is only what the computer plays, and no microphone; nil if nobody knows
--     stop(told): ends it, but its program can begin again. nil if nobody here can
--   Levels: find_level(told), change_volume(volume, told); change_is_muted(whether, told): nil if it can only be made quiet by its volume
--   Level: volume: 0 is silent, and 1 as loud as it gets without being made louder than it is; more than that can sound distorted. It is as people hear it: 0.5 is half as loud, not
--     half the samples' values. is_muted: silent without forgetting the volume
--   Plug: is_plugged_in: nil if nobody knows. is_used: whether it's the chosen one
local results = require("results")

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: Level = { volume = Number, is_muted = Boolean }
--: Plug = { name = String, is_plugged_in = Optional(Boolean), is_used = Boolean, choose = results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running })) }
--: Levels = { find_level = results.ReadOnly(Function({ results.ResultCallback(Level) }, { Running })), change_volume = results.Idempotent(Function({ Number, results.ResultCallback(Nothing) }, { Running })), change_is_muted = Optional(results.Idempotent(Function({ Boolean, results.ResultCallback(Nothing) }, { Running }))) }
--: SoundDevice = { name = String, is_usual = Boolean, plugs = List(Plug), levels = Optional(Levels), make_usual = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))) }
--: Playing = { program_name = Optional(String), about = Optional(String), levels = Optional(Levels), move_to = Optional(results.Idempotent(Function({ SoundDevice, results.ResultCallback(Nothing) }, { Running }))) }
--: Recording = { program_name = Optional(String), about = Optional(String), from_name = Optional(String), is_of_output = Optional(Boolean), stop = Optional(results.Idempotent(Function({ results.ResultCallback(Nothing) }, { Running }))) }
--: SomethingChanged = {}
--: SoundDevices = { list_outputs = results.ReadOnly(Function({ results.ResultCallback(List(SoundDevice)) }, { Running })), list_inputs = results.ReadOnly(Function({ results.ResultCallback(List(SoundDevice)) }, { Running })), list_playing = results.ReadOnly(Function({ results.ResultCallback(List(Playing)) }, { Running })), list_recording = results.ReadOnly(Function({ results.ResultCallback(results.WithDataLosses(List(Recording))) }, { Running })), follow = Optional(results.ReadOnly(Function({ results.EventListener(SomethingChanged) }, { Running }))) }

local M = {}

-- A loss in the lists of sound servers.
M.PAST_THE_SERVER = { lost_item_description = "programs that record from a sound card without the sound server", reason = "the server isn't told of them" } --: is(M.PAST_THE_SERVER, results.DataLoss)

return M
