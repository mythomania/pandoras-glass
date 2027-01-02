-- Other views of a file that the computer makes from it (pdog.rendered_texts), such as a character card in an image: actions of the file's window, as pdog.viewers.alternative_views has them.
--
--   derived_views.new({ documents, file_of, after }) -> a DerivedViews. documents: as in browser_client.javascript_modules' DocumentOptions. after(ms, run): a timer
--     views.other({ format, as, action, endings, cant, open, first }) -> an Other. format: one of pdog.formatted_document_types.PACKED. endings: of the names of files that can hold one. The computer is asked whether one does
--     views.ahead(way, endings) -> the same Way, but for files with these endings the computer is asked as soon as a file opens, not only when the file is there
local also = require("pdog.viewers.alternative_views")
local files = require("files.file")
local rendered_texts = require("pdog.rendered_texts")
local results = require("results")
local texts = require("unicode.text_operations")
local thing = require("pdog.resource")
local way = require("pdog.viewer")

local M = {}

--: Options = { documents = Function({ Function({ rendered_texts.RenderedTexts }, {}) }, {}), file_of = Function({ thing.Resource }, { files.File }), after = Function({ Number, Function({}, {}) }, {}) }
--: is_data_type(Options)
--: Derived = { format = String, as = String, action = String, endings = Set(String), cant = String, open = Function({ way.ViewerContext, Function({ Optional(way.View) }, {}) }, {}), first = Function({}, { Boolean }) }
--: is_data_type(Derived)
--: Asked = { answer = Optional(Boolean), hear = Optional(Function({ Boolean }, {})) }
--: DerivedViews = { other = Function({ Derived }, { also.AlternativeView }), ahead = Function({ way.Viewer, Set(String) }, { way.Viewer }) }

-- The file isn't held back longer than this if the computer is slow. Then it has no such action.
local MOST_MS = 2000

function M.new(o)
	--: is(o, Options)
	--: returns(DerivedViews)
	local known = {} --: is(known, List(Derived))
	-- By the format and the address.
	local waiting = {} --: is(waiting, Map(String, Asked))
	local function key_of(format, around)
		--: is(format, String); is(around, way.ViewerContext)
		--: returns(String)
		return format .. " " .. around.get_address()
	end
	local function ask(one, around)
		--: is(one, Derived); is(around, way.ViewerContext)
		--: returns()
		local key = key_of(one.format, around)
		if waiting[key] then return end
		local asked = { answer = nil, hear = nil } --: is(asked, Asked)
		waiting[key] = asked
		local function answer(is)
			--: is(is, Boolean)
			--: returns()
			if asked.answer ~= nil then return end
			asked.answer = is
			-- Nobody wanted to know: the file can be another one the next time.
			o.after(MOST_MS, function() if waiting[key] == asked then waiting[key] = nil end end)
			local hear = asked.hear
			if hear then hear(is) end
		end
		o.after(MOST_MS, function() answer(false) end)
		o.documents(function(there) there.read_beginning({ format = one.format, file = o.file_of(around.viewed_part) }, function(result) answer(result.discriminator == "done") end) end)
	end
	local own = { other = function(one)
		known[#known + 1] = one
		local other = { view_id = one.as, action = one.action, open = one.open, offers = function(around, _, hear)
			local key = key_of(one.format, around)
			local asked = waiting[key]
			waiting[key] = nil
			if not asked then return hear(false) end
			local answer = asked.answer
			if answer ~= nil then hear(answer) else asked.hear = hear end
		end, shares = false, blocked = "", cant = one.cant, is_initial_view = one.first } --: is(other, also.AlternativeView)
		return other
	end, ahead = function(inner, endings)
		local own = { id = inner.id, supported_type_name = inner.supported_type_name, open = function(around, told)
			local ending = texts.lowercase_ascii(around.resource.name:match("%.([^.]+)$") or "")
			if endings[ending] then for _, one in ipairs(known) do if one.endings[ending] then ask(one, around) end end end
			inner.open(around, told)
		end, create_thumbnail = inner.create_thumbnail, on_demand_options = inner.on_demand_options } --: is(own, way.Viewer)
		return own
	end } --: is(own, DerivedViews)
	return own
end

return M
