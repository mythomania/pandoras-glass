-- The applications of the desktop's menu as a source of the search window (pdog.palette_sources). They come after everything else, and only for a typed text (docs/launcher.md: an escape hatch).
--
--   application_source({ id, label, scope, tools, load, say }) -> a sources.Source
--     load() -> an application.Applications, when it's first asked. say(text): tells the person, such as that one couldn't be started
--   The list is read once and kept, with an index of its names (search.trigram_index), so that a typed letter costs by what fits, not by how many there are. After FRESH_MS a search still gets the
--   kept list at once, and the list is read again for the next one.
local applications = require("applications.application")
local by_pieces = require("search.trigram_index")
local palettes = require("ui.palette")
local results = require("results")
local sources = require("pdog.palette_sources")

--: Options = { id = String, label = String, scope = List(String), tools = results.EventLoop, load = Function({}, { applications.Applications }), say = Function({ String }, {}) }
--: is_data_type(Options)

local FRESH_MS = 5 * 60 * 1000

return function(o)
	--: is(o, Options)
	local all, index, read_at, reading, waiting, trouble = nil, nil, 0, false, {}, nil --: is(trouble, Optional(String))
	--: is(all, Optional(applications.Applications)); is(index, Optional(by_pieces.TrigramIndex(applications.Application))); is(waiting, List(Function({}, {})))
	local function read_again()
		--: returns()
		local own = all
		if reading or not own then return end
		reading = true
		own.list(function(listed)
			reading = false
			-- If the list can't be read, the one from before stays.
			local found = nil --: is(found, Optional(List(applications.Application)))
			if listed.discriminator == "done" then found, trouble = listed.value.value, nil else trouble = "the desktop's menu can't be read: " .. results.error_message_from_result(listed) end
			if found then
				local new = by_pieces.create_trigram_index() --: is(new, by_pieces.TrigramIndex(applications.Application))
				for _, one in ipairs(found) do
					local texts = { one.name, one.description } --: is(texts, List(String))
					for _, word in ipairs(one.keywords) do texts[#texts + 1] = word end
					new.index_item(one, texts)
				end
				index, read_at = new, o.tools.now_ms()
			end
			local some = waiting
			waiting = {}
			for _, go_on in ipairs(some) do go_on() end
		end)
	end
	local made = { id = o.id, label = o.label, scope = o.scope, activation_condition = "always", open = function(_)
		all = all or o.load()
		return { ask = function(words, add, ended)
			--: is(words, String); is(add, Function({ List(sources.Entry) }, {})); is(ended, Function({ Optional(String) }, {}))
			local parts = {} --: is(parts, List(String))
			for word in words:gmatch("%S+") do parts[#parts + 1] = word end
			if #parts == 0 then
				ended()
				return nil
			end
			local is_stopped = false
			local function answer()
				local own, out = index, {} --: is(out, List(sources.Entry))
				if is_stopped then return end
				for i, one in ipairs(own and own.find_items_containing_all(parts) or {}) do
					local item = { key = one.key, label = one.name, secondary_text = (one.description ~= "" and one.description .. " · " or "") .. "App", run = function()
						one.start(function(started)
							local why = started.discriminator ~= "done" and results.error_message_from_result(started) or nil
							if why then o.say("Can't start “" .. one.name .. "”: " .. why) end
						end)
					end } --: is(item, palettes.PaletteItem)
					out[i] = { item = item, fit = nil }
				end
				add(out)
				ended(not own and trouble or nil)
			end
			if index then
				if o.tools.now_ms() - read_at > FRESH_MS then read_again() end
				answer()
				return nil
			end
			waiting[#waiting + 1] = answer
			read_again()
			return { cancel = function() is_stopped = true end }
		end }, nil
	end } --: is(made, sources.Source)
	return made
end
