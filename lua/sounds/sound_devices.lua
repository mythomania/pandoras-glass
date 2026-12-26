-- Where sound comes out and goes in, and how loud.
--
--   SoundDevices:
--     list_outputs(told), list_inputs(told): loudspeakers, headphones; microphones
--     list_playing(told): what programs play now, each on its own
--     follow(follower): something about any of these changed. What, the lists say. nil if they can only be looked at again
--   SoundDevice:
--     name: for people. is_usual: whether programs that don't choose get this one, when it was told
--     levels: nil if nothing here can make it louder or quieter, as with JACK and with cards that only have a knob
--     make_usual(told): for all programs that don't choose, also for those that play already. nil if every program chooses for itself
--     plugs: empty if there is nothing to choose, such as one for headphones and for loudspeakers of the same device
--   Playing: program_name, nil if nobody knows. about: what it plays, nil if nobody says so. move_to(device, told): it goes on there; fails for a device that isn't an output of the same SoundDevices
--   Levels: find_level(told), change_volume(volume, told); change_is_muted(whether, told): nil if it can only be made quiet by its volume
--   Level: volume: 0 is silent, and 1 as loud as it gets without being made louder than it is; more than that can sound distorted. It is as people hear it: 0.5 is half as loud, not
--     half the samples' values. is_muted: silent without forgetting the volume
--   Plug: is_plugged_in: nil if nobody knows. is_used: whether it's the chosen one
local results = require("results")

--: local Running = results.Running
--: local Nothing = results.Nothing
--: Level = { volume = Number, is_muted = Boolean }
--: Plug = { name = String, is_plugged_in = Optional(Boolean), is_used = Boolean, choose = Function({ results.Told(Nothing) }, { Running }) }
--: Levels = { find_level = Function({ results.Told(Level) }, { Running }), change_volume = Function({ Number, results.Told(Nothing) }, { Running }), change_is_muted = Optional(Function({ Boolean, results.Told(Nothing) }, { Running })) }
--: SoundDevice = { name = String, is_usual = Boolean, plugs = List(Plug), levels = Optional(Levels), make_usual = Optional(Function({ results.Told(Nothing) }, { Running })) }
--: Playing = { program_name = Optional(String), about = Optional(String), levels = Optional(Levels), move_to = Optional(Function({ SoundDevice, results.Told(Nothing) }, { Running })) }
--: SomethingChanged = {}
--: SoundDevices = { list_outputs = Function({ results.Told(List(SoundDevice)) }, { Running }), list_inputs = Function({ results.Told(List(SoundDevice)) }, { Running }), list_playing = Function({ results.Told(List(Playing)) }, { Running }), follow = Optional(Function({ results.Follower(SomethingChanged) }, { Running })) }

return {}
