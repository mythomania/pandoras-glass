-- Other views of a file that the computer makes from it (everything.rendered_texts), such as a character card in an image: actions of the file's window, as everything.ways.also has them.
--
--   derived_views.new({ documents, file_of, after }) -> a DerivedViews. documents: as in in_page.parts' DocumentOptions. after(ms, run): a timer
--     views.other({ format, as, action, endings, cant, open, first }) -> an Other. format: one of everything.formatted.PACKED. endings: of the names of files that can hold one. The computer is asked whether one does
--     views.ahead(way, endings) -> the same Way, but for files with these endings the computer is asked as soon as a file opens, not only when the file is there
local also = require("everything.ways.also")
local files = require("files.file")
local rendered_texts = require("everything.rendered_texts")
local results = require("results")
local texts = require("unicode.texts")
local thing = require("everything.thing")
local way = require("everything.way")

local M = {}

--: Options = { documents = Function({ Function({ rendered_texts.RenderedTexts }, {}) }, {}), file_of = Function({ thing.Thing }, { files.File }), after = Function({ Number, Function({}, {}) }, {}) }
--: Derived = { format = String, as = String, action = String, endings = Set(String), cant = String, open = Function({ way.Around, Function({ Optional(way.View) }, {}) }, {}), first = Function({}, { Boolean }) }
--: Asked = { answer = Optional(Boolean), hear = Optional(Function({ Boolean }, {})) }
--: DerivedViews = { other = Function({ Derived }, { also.Other }), ahead = Function({ way.Way, Set(String) }, { way.Way }) }

-- The file isn't held back longer than this if the computer is slow. Then it has no such action.
local MOST_MS = 2000

function M.new(o)
	--: is(o, Options)
	local known = {} --: is(known, List(Derived))
	-- By the format and the address.
	local waiting = {} --: is(waiting, Map(String, Asked))
	local function key_of(format, around)
		--: is(format, String); is(around, way.Around)
		return format .. " " .. around.at()
	end
	--: is_function(key_of, { String, way.Around }, { String })
	local function ask(one, around)
		--: is(one, Derived); is(around, way.Around)
		local key = key_of(one.format, around)
		if waiting[key] then return end
		local asked = { answer = nil, hear = nil } --: is(asked, Asked)
		waiting[key] = asked
		local function answer(is)
			--: is(is, Boolean)
			if asked.answer ~= nil then return end
			asked.answer = is
			-- Nobody wanted to know: the file can be another one the next time.
			o.after(MOST_MS, function() if waiting[key] == asked then waiting[key] = nil end end)
			local hear = asked.hear
			if hear then hear(is) end
		end
		--: is_function(answer, { Boolean }, {})
		o.after(MOST_MS, function() answer(false) end)
		o.documents(function(there) there.read_beginning({ format = one.format, file = o.file_of(around.part) }, function(result) answer(result.is == "done") end) end)
	end
	--: is_function(ask, { Derived, way.Around }, {})
	local own = { other = function(one)
		known[#known + 1] = one
		local other = { as = one.as, action = one.action, open = one.open, offers = function(around, _, hear)
			local key = key_of(one.format, around)
			local asked = waiting[key]
			waiting[key] = nil
			if not asked then return hear(false) end
			local answer = asked.answer
			if answer ~= nil then hear(answer) else asked.hear = hear end
		end, shares = false, blocked = "", cant = one.cant, first = one.first } --: is(other, also.Other)
		return other
	end, ahead = function(inner, endings)
		local own = { id = inner.id, shows = inner.shows, open = function(around, told)
			local ending = texts.fold(around.thing.name:match("%.([^.]+)$") or "")
			if endings[ending] then for _, one in ipairs(known) do if one.endings[ending] then ask(one, around) end end end
			inner.open(around, told)
		end, small = inner.small, asked = inner.asked } --: is(own, way.Way)
		return own
	end } --: is(own, DerivedViews)
	return own
end
--: is_function(M.new, { Options }, { DerivedViews })

return M
