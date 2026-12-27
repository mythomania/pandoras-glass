-- Shows a folder as its items with previews, not as a table of names. The view is everything.list_view's; this lists the folder for it, again whenever it changes.
--
--   folder({ blank, draw_table, search }) -> a Way: as everything.list_view has them
local arranging = require("everything.arranging")
local list_view = require("everything.list_view")
local listed = require("everything.listed")
local paced = require("everything.paced")
local thing = require("everything.thing")
local way = require("everything.way")

return function(o)
	--: is(o, list_view.Options)
	local function open(around, told)
		--: is(around, way.Around)
		--: is(told, Function({ Optional(way.View) }, {}))
		local reach, types, folder_at = around.reach, around.types, around.part.at
		local all_now, token, is_told = listed.of({}), 0, false --: is(all_now, listed.Listed); is(token, Number)
		local look_again, ask_again = nil, nil
		--: is(ask_again, Optional(Function({}, {})))
		--: is(look_again, Optional(Function({ Optional(Function({}, {})) }, {})))
		local list_folder = around.list or function(at, _, done) listed.list(reach, types, at, done) end
		--: is_function(list_folder, { String, Optional(listed.Listed), Function({ Optional(listed.Listed), String }, {}) }, {})
		local hearers = {} --: is(hearers, List(Function({ Optional(String) }, {})))
		local sample = around.sample
		local shown = list_view.new(o, around, { kind = arranging.FOLDER, at_of = function(key) return thing.in_folder(reach, folder_at, key) end,
			sample = sample and function(names) return sample(names, all_now, folder_at) end or nil, reload = function(done)
				hearers[#hearers + 1] = done
				if look_again then look_again() end
			end, ask = function() if ask_again then ask_again() end end })

		look_again = function(done)
			token = token + 1
			local mine = token
			list_folder(folder_at, all_now, function(all, why)
				if shown.is_closed() or mine ~= token then
					if done then done() end
					return
				end
				local trouble = not all and why or nil
				local now = all or listed.of({})
				all_now = now
				shown.came({ supply = arranging.supply(now), thing = now.thing }, trouble)
				if done then done() end
				local heard = hearers
				hearers = {}
				for _, hear in ipairs(heard) do hear(trouble) end
				if is_told then return end
				is_told = true
				told(shown.view)
			end)
		end
		local pace = paced.new({ now_ms = around.now_ms, after = function(ms, run) around.timers:after(ms, run) end }, function(done) if look_again then look_again(done) end end)
		ask_again = pace.ask
		pace.ask()
		around.follow(folder_at, nil, pace.ask)
	end
	local own = { id = "folder", shows = "folders.folder.Folder", open = open } --: is(own, way.Way)
	return own
end
