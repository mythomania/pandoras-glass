-- What somebody says about things that can't hold it themselves: bookmarks, tags, notes. docs/finding.md has why.
--
--   Shelf(T): the things and what is said about them. It can be used as a finding.Findable
--     put_on(thing, properties, told): fails if the thing is there already
--     list_marks_of(thing, told): of exactly this thing: none, one, or several if others wrote them
--     find(wanted, told): as in finding.finding
--   Mark(T): as it was when it was told
--     open(told): the thing itself, as it is now. Fails if it's gone; the mark stays
--     change(properties, told): all that is said then. take_out(told): the thing isn't on this shelf any more, and is wherever else it was
--       Both fail if somebody else has changed the mark since
--   Properties that a shelf can't keep make it fail, and nothing is written.
--
--   Kind(T): how one comes back to a thing, by who knows such things. name: which kind, for the shelf. note(thing): what to keep, or nil if it isn't such a
--     thing. The same thing always gives the same. find(note, told): the thing
--   mark.one_of(kinds) -> a Kind for things of all these; the first that takes one keeps it
local finding = require("finding.finding")
local property = require("finding.property")
local results = require("results")

local M = {}

--: local Running = results.Running
--: function Mark(T) return { properties = List(property.Property), open = Function({ results.Told(T) }, { Running }), change = Function({ List(property.Property), results.Told(Mark(T)) }, { Running }), take_out = Function({ results.Told(results.Nothing) }, { Running }) } end
--: function Shelf(T) return { name = String, put_on = Function({ T, List(property.Property), results.Told(Mark(T)) }, { Running }), list_marks_of = Function({ T, results.Told(List(Mark(T))) }, { Running }), find = Function({ property.Wanted, results.Told(results.Part(Mark(T))) }, { Running }) } end
--: extends(Shelf(T), finding.Findable(Mark(T)))
--: function Kind(T) return { name = String, note = Function({ T }, { Optional(String) }), find = Function({ String, results.Told(T) }, { Running }) } end

function M.one_of(tools, kinds)
	--: is(tools, results.Tools)
	--: is(kinds, List(Kind(T)))
	return { name = "", note = function(thing)
		for _, one in ipairs(kinds) do
			local note = one.note(thing)
			if note then return one.name .. " " .. note end
		end
		return nil
	end, find = function(note, told)
		for _, one in ipairs(kinds) do if note:sub(1, #one.name + 1) == one.name .. " " then return one.find(note:sub(#one.name + 2), told) end end
		return results.later(tools, told, results.failed("nobody here knows such things"))
	end }
end
--: is_function(M.one_of, { results.Tools, List(Kind(T)) }, { Kind(T) })

return M
