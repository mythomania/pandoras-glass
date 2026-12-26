-- A Search (everything.search) by everything.looking.
--
--   searched(tools, look) -> a Search. look: everything.looking's, for the folders that may be searched
local looking = require("everything.looking")
local results = require("results")
local searches = require("everything.search")

--: local Told = results.Told(results.Part(searches.Match))

-- Nobody says that they don't want more. When nobody has asked for it for so long (ms), the search ends.
local UNUSED_MS = 10000

local function searched(tools, look)
	--: is(tools, results.Tools); is(look, looking.Look)
	return { find = function(wanted, told)
		--: is(wanted, searches.Wanted)
		local losses = {} --: is(losses, List(results.Loss))
		local found, is_over, is_given_up, waiting, running = {}, false, false, nil, nil
		--: is(found, List(searches.Match)); is(waiting, Optional(Told)); is(running, Optional(results.Running))
		local function give_up()
			is_given_up = true
			if running then running.stop() end
		end
		local more = nil --: is(more, Optional(Function({}, { Function({ Told }, { results.Running }) })))
		local function answer()
			local next_told = waiting
			if not next_told or not is_over and #found == 0 then return end
			waiting = nil
			local items = found
			found = {}
			if not is_over then tools.wake(give_up, tools.now_ms() + UNUSED_MS) end
			next_told(results.part(items, not is_over and more and more() or nil, is_over and losses or nil))
		end
		local function ask(new)
			--: is(new, Told)
			tools.wake(give_up, nil)
			if is_given_up then return results.later(tools, new, results.failed("This search has ended. Search again.")) end
			waiting = new
			answer()
			return { stop = function() if waiting == new then waiting = nil give_up() end end }
		end
		--: is_function(ask, { Told }, { results.Running })
		-- Whoever asks twice for the same part, as after a lost connection, gets the same one.
		function more()
			local known = nil --: is(known, Optional(results.Result(results.Part(searches.Match))))
			return function(new)
				if known then return results.later(tools, new, known) end
				return ask(function(result)
					known = result
					new(result)
				end)
			end
		end
		running = look(wanted.words, function(all)
			for _, one in ipairs(all) do
				found[#found + 1] = { at = one.thing.at, name = one.thing.name, is_folder = one.thing.type == "folders.folder.Subfolder", places = one.places, line = one.line, rank = one.rank }
			end
			answer()
		end, function(is_left_out)
			if is_left_out then losses[1] = { what = "contents", content = nil, why = "Folders without an index are only searched by name.", since_unix_seconds = nil } end
			is_over = true
			answer()
		end, wanted.reads)
		return ask(told)
	end }
end
--: is_function(searched, { results.Tools, looking.Look }, { searches.Search })

return searched
