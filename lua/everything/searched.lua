-- A Search (everything.search) by everything.looking and by sources of the search window.
--
--   searched(tools, look, others) -> a Search. look: everything.looking's, for the folders that may be searched. others: the other sources, limited to what may be searched as well
local looking = require("everything.looking")
local results = require("results")
local searches = require("everything.search")
local sources = require("everything.sources")

-- Nobody says that they don't want more. When nobody has asked for it for so long (ms), the search ends.
local UNUSED_MS = 10000

-- Gives what a search adds to whoever asks for one part after the other. start(add, ended) starts the search. ended(why, losses): why: it failed, which is told after what was found
local function in_parts(tools, told, start)
	--: is(tools, results.Tools); is(told, results.Told(results.Part(T))); is(start, Function({ Function({ List(T) }, {}), Function({ Optional(String), List(results.Loss) }, {}) }, { Optional(results.Running) }))
	local losses, failed = {}, nil --: is(losses, List(results.Loss)); is(failed, Optional(String))
	local found, is_over, is_given_up, waiting, running = {}, false, false, nil, nil
	--: is(found, List(T)); is(waiting, Optional(results.Told(results.Part(T)))); is(running, Optional(results.Running))
	local function give_up()
		is_given_up = true
		if running then running.stop() end
	end
	local more = nil --: is(more, Optional(Function({}, { Function({ results.Told(results.Part(T)) }, { results.Running }) })))
	local function answer()
		local next_told = waiting
		if not next_told or not is_over and #found == 0 then return end
		waiting = nil
		if failed and #found == 0 then return next_told(results.failed(failed)) end
		local items = found
		found = {}
		if not is_over then tools.wake(give_up, tools.now_ms() + UNUSED_MS) end
		next_told(results.part(items, (not is_over or failed) and more and more() or nil, is_over and losses or nil))
	end
	local function ask(new)
		--: is(new, results.Told(results.Part(T)))
		tools.wake(give_up, nil)
		if is_given_up then return results.later(tools, new, results.failed("This search has ended. Search again.")) end
		waiting = new
		answer()
		return { stop = function() if waiting == new then waiting = nil give_up() end end }
	end
	--: is_function(ask, { results.Told(results.Part(T)) }, { results.Running })
	-- Whoever asks twice for the same part, as after a lost connection, gets the same one.
	function more()
		local known = nil --: is(known, Optional(results.Result(results.Part(T))))
		return function(new)
			if known then return results.later(tools, new, known) end
			return ask(function(result)
				known = result
				new(result)
			end)
		end
	end
	running = start(function(all)
		for _, one in ipairs(all) do found[#found + 1] = one end
		answer()
	end, function(why, lost)
		failed, losses, is_over = why, lost, true
		answer()
	end)
	return ask(told)
end
--: is_function(in_parts, { results.Tools, results.Told(results.Part(T)), Function({ Function({ List(T) }, {}), Function({ Optional(String), List(results.Loss) }, {}) }, { Optional(results.Running) }) }, { results.Running })

local function searched(tools, look, others)
	--: is(tools, results.Tools); is(look, looking.Look); is(others, List(sources.Source))
	local ids, by_id, opened = {}, {}, {} --: is(ids, List(String)); is(by_id, Map(String, sources.Source)); is(opened, Map(String, sources.Asked))
	for i, one in ipairs(others) do ids[i], by_id[one.id] = one.id, one end
	return { sources = ids, ask = function(asked, told)
		--: is(asked, searches.Asked)
		local source, own = by_id[asked.source], opened[asked.source]
		if source and not own then
			-- Nothing is copied here: whoever asked does what `copies` says.
			local new, why = source.open({ copy = function(_) end })
			if not new then return results.later(tools, told, results.failed(why or "It isn't available.")) end
			own, opened[asked.source] = new, new
		end
		if not own then return results.later(tools, told, results.failed("There is no such source.")) end
		local ask = own.ask
		return in_parts(tools, told, function(add, ended)
			return ask(asked.words, function(entries)
				local rows = {} --: is(rows, List(searches.Row))
				for _, one in ipairs(entries) do
					local item = one.item
					if one.opens or one.copies then rows[#rows + 1] = { key = item.key, label = item.label, note = item.note or "", is_first = item.is_first == true, fit = one.fit, opens = one.opens, copies = one.copies } end
				end
				if #rows > 0 then add(rows) end
			end, function(why) ended(why, {}) end, function() end)
		end)
	end, find = function(wanted, told)
		--: is(wanted, searches.Wanted)
		return in_parts(tools, told, function(add, ended)
			return look(wanted.words, function(all)
				local out = {} --: is(out, List(searches.Match))
				for i, one in ipairs(all) do
					out[i] = { at = one.thing.at, name = one.thing.name, is_folder = one.thing.type == "folders.folder.Subfolder", places = one.places, line = one.line, rank = one.rank }
				end
				add(out)
			end, function(is_left_out)
				local losses = {} --: is(losses, List(results.Loss))
				if is_left_out then losses[1] = { what = "contents", content = nil, why = "Folders without an index are only searched by name.", since_unix_seconds = nil } end
				ended(nil, losses)
			end, wanted.reads)
		end)
	end }
end
--: is_function(searched, { results.Tools, looking.Look, List(sources.Source) }, { searches.Search })

return searched
