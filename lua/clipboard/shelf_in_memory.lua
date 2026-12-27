-- Copies that are only remembered until the program ends. Nothing is written to the disk by the program; the system can still move memory to its swap space.
local property = require("finding.property")
local shelves = require("clipboard.shelf")

--: local Copy = shelves.Copy
--: One = { copy = Copy, key = String, expires = Optional(Number), is_hidden = Boolean }

local function new()
	-- Newest first.
	local all, notes, count = {}, {}, 0
	--: is(all, List(One)); is(notes, Map(String, Number)); is(count, Number)
	local function format_of(given)
		--: is(given, shelves.NewFormat)
		local bytes = given.bytes
		return { type = given.type, size = #bytes, read = function(at, length) return bytes:sub(at + 1, at + length), nil end }
	end
	--: is_function(format_of, { shelves.NewFormat }, { shelves.Format })
	local function free_name(name)
		--: is(name, String)
		local number, is_taken = 0, true
		while is_taken do
			number, is_taken = number + 1, false
			for _, one in ipairs(all) do is_taken = is_taken or one.copy.name == shelves.numbered(name, number) end
		end
		return shelves.numbered(name, number)
	end
	--: is_function(free_name, { String }, { String })
	local function without(is_out)
		--: is(is_out, Function({ One }, { Boolean }))
		local left = {} --: is(left, List(One))
		for _, one in ipairs(all) do if not is_out(one) then left[#left + 1] = one end end
		all = left
	end
	--: is_function(without, { Function({ One }, { Boolean }) }, {})
	local function ids(copies)
		--: is(copies, List(Copy))
		local out = {} --: is(out, Set(String))
		for _, one in ipairs(copies) do out[one.id] = true end
		return out
	end
	--: is_function(ids, { List(Copy) }, { Set(String) })
	local function bytes()
		local sum = 0
		for _, one in ipairs(all) do sum = sum + one.copy.bytes end
		return sum
	end
	--: is_function(bytes, {}, { Number })
	local shelf = { bytes = bytes, keep = function(given, told)
		local before = nil --: is(before, Optional(One))
		for _, one in ipairs(all) do if one.key == given.key then before = one end end
		without(function(one) return one == before end)
		count = count + 1
		local formats, is_new = {}, {} --: is(formats, List(shelves.Format)); is(is_new, Set(String))
		for i, one in ipairs(given.formats) do formats[i], is_new[one.type] = format_of(one), true end
		for _, one in ipairs(before and before.copy.formats or {}) do if not is_new[one.type] then formats[#formats + 1] = one end end
		local size = #(given.text or "")
		for _, one in ipairs(formats) do size = size + one.size end
		local copy = { id = before and before.copy.id or "memory " .. count, name = before and before.copy.name or free_name(given.name), title = given.title, text = given.text, formats = formats, copied = given.copied, program = given.program,
			is_guess = given.is_guess, origin = given.origin, left_out = given.left_out, bytes = size, is_on_shelf = given.is_on_shelf or before ~= nil and before.copy.is_on_shelf, is_dropped = given.is_on_shelf and (not before or before.is_hidden or before.copy.is_dropped), only_copies = given.only_copies } --: is(copy, Copy)
		table.insert(all, 1, { copy = copy, key = given.key, expires = before and given.is_on_shelf and not copy.is_dropped and before.expires or given.expires, is_hidden = false })
		told(copy, nil)
	end, find = function(words, told)
		local conditions, out = property.typed(words), {}
		--: is(out, List(Copy))
		for _, one in ipairs(all) do
			local copy = one.copy
			if #out < shelves.MOST and not one.is_hidden and property.fits({ property.title(copy.title), { is = "text", name = "text", text = copy.text or "" }, { is = "text", name = "program", text = copy.program or "" } }, conditions, nil) then out[#out + 1] = copy end
		end
		told(out)
	end, one = function(name, told)
		for _, one in ipairs(all) do if one.copy.name == name and not one.is_hidden then return told(one.copy) end end
		told(nil)
	end, hide = function(copies, is_hidden, told)
		local which = ids(copies)
		for _, one in ipairs(all) do if which[one.copy.id] then one.is_hidden = is_hidden end end
		told(nil)
	end, on_shelf = function(told)
		local out = {} --: is(out, List(Copy))
		for _, one in ipairs(all) do if one.copy.is_on_shelf and not one.is_hidden then out[#out + 1] = one.copy end end
		told(out)
	end, put_on_shelf = function(copies, is_on, until_, told)
		local which = ids(copies)
		for _, one in ipairs(all) do
			if not which[one.copy.id] then continue end
			one.copy.is_on_shelf = is_on
			if one.copy.is_dropped then one.is_hidden, one.expires = not is_on, not is_on and until_ or nil end
		end
		told(nil)
	end, erase = function(copies, told)
		local which = ids(copies)
		without(function(one) return which[one.copy.id] == true end)
		told(nil)
	end, erase_all = function(told)
		without(function(one) return not one.copy.is_on_shelf end)
		told(nil)
	end, tidy = function(now, most_bytes, told)
		without(function(one)
			local expires = one.expires
			return expires ~= nil and expires <= now and not one.copy.is_on_shelf
		end)
		local size, left = bytes(), {} --: is(left, List(One))
		for i = #all, 1, -1 do
			local one = all[i]
			if not one then continue end
			if size > most_bytes and not one.copy.is_on_shelf then size = size - one.copy.bytes else table.insert(left, 1, one) end
		end
		all = left
		told(nil)
	end, note = function(name, value) notes[name] = value end, noted = function(name) return notes[name] end } --: is(shelf, shelves.Shelf)
	return shelf
end
--: is_function(new, {}, { shelves.Shelf })

return new
