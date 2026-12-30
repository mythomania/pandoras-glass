-- What somebody says about things that can't hold it themselves: bookmarks, tags, notes. docs/finding.md has why.
--
--   Shelf(T): the things and what is said about them. It can be used as a finding.Findable
--     put_on(new, told): new: the thing, and what is said about it. Fails if the thing is there already
--     list_marks_of(thing, told): of exactly this thing: none, one, or several if others wrote them. Lost: as with find
--     find(conditions, told): as in search.searchable. Lost is what is on the shelf, but can't be understood
--   Mark(T): as it was when it was told
--     open(told): the thing itself, as it is now. Fails if it's gone; the mark stays
--     change(properties, told): all that is said then. take_out(told): the thing isn't on this shelf any more, and is wherever else it was
--       Both fail if somebody else has changed the mark since
--   Properties that a shelf can't keep make it fail, and nothing is written.
--
--   Kind(T): how one comes back to a thing, by who knows such things. name: which kind, for the shelf. note(thing) -> what to keep, or nil and why not: it
--     isn't such a thing, or can't be found again. The same thing always gives the same. find(note, told): the thing. It fails if that is gone
--   For the things that resource_annotations.item_types has there is one shelf for all, resource_annotations.combined_shelf, whose calls can be watched (resource_annotations.combined_shelf_observer)
--   mark.one_of(tools, kinds) -> a Kind for things of all these; the first that takes one keeps it
--   mark.part_of(kind, take, give) -> a Kind for things of a wider type: take(thing) -> the one that the kind knows, or nil. give(own) -> the thing
local finding = require("search.searchable")
local property = require("search.property")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: function Mark(T) return { properties = List(property.Property), open = results.ReadOnly(Function({ results.ResultCallback(T) }, { Running })), change = results.Idempotent(Function({ List(property.Property), results.ResultCallback(Mark(T)) }, { Running })), take_out = results.Idempotent(results.Destructive(Function({ results.ResultCallback(results.NoValue) }, { Running }))) } end
--: function NewMark(T) return { thing = T, properties = List(property.Property) } end
--: function Shelf(T) return { name = String, put_on = Function({ NewMark(T), results.ResultCallback(Mark(T)) }, { Running }), list_marks_of = results.ReadOnly(Function({ T, results.ResultCallback(results.WithDataLosses(List(Mark(T)))) }, { Running })), find_items = results.ReadOnly(Function({ List(property.Condition), results.ResultCallback(results.ListPage(Mark(T))) }, { Running })) } end
--: extends(Shelf(T), finding.SearchableSource(Mark(T)))
--: function Kind(T) return { name = String, note = Function({ T }, { Optional(String), Optional(String) }), find = Function({ String, results.ResultCallback(T) }, { Running }) } end

local UNKNOWN = "this kind of thing isn't supported here"

function M.one_of(tools, kinds)
	--: is(tools, results.EventLoop)
	--: is(kinds, List(Kind(T)))
	--: returns(Kind(T))
	return { name = "", note = function(thing)
		--: is(thing, T)
		local why = UNKNOWN
		for _, one in ipairs(kinds) do
			local note, no = one.note(thing)
			if note then return one.name .. " " .. note, nil end
			if no and no ~= UNKNOWN then why = no end
		end
		return nil, why
	end, find = function(note, told)
		for _, one in ipairs(kinds) do if note:sub(1, #one.name + 1) == one.name .. " " then return one.find(note:sub(#one.name + 2), told) end end
		return results.deliver_later(tools, told, results.failed(UNKNOWN))
	end }
end

function M.part_of(kind, take, give)
	--: is(kind, Kind(U))
	--: is(take, Function({ T }, { Optional(U) }))
	--: is(give, Function({ U }, { T }))
	--: returns(Kind(T))
	return { name = kind.name, note = function(thing)
		local own = take(thing)
		if own == nil then return nil, UNKNOWN end
		return kind.note(own)
	end, find = function(note, told)
		--: is(told, results.ResultCallback(T))
		return kind.find(note, function(result) if result.discriminator == "done" then told(results.success(give(result.value))) else told(result) end end)
	end }
end

return M
