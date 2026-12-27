-- The settable properties (finding.settable) of a thing whose own storage keeps only one text for each name, as the extended attributes of a file do, with the kinds that
-- are declared for the names (finding.property_kind): a number, a date and a yes or no are written as the text that the kind reads back, and the values of a list as one text
-- with commas between them. What is read is of the kind that is declared now; a text that isn't stays the text.
--
--   settable_as_text(own, kind_of) -> the Settable. own: the one that keeps texts. kind_of(name) -> the Kind declared for it, or nil
local property = require("finding.property")
local property_kind = require("finding.property_kind")
local results = require("results")
local settable = require("finding.settable")

--: local Running = results.Running
--: local Nothing = results.Nothing
--: local Property = property.Property

local TAG = property.names.tag

return function(own, kind_of)
	--: is(own, settable.Settable); is(kind_of, Function({ String }, { Optional(property_kind.Kind) }))
	local function read(one)
		--: is(one, Property)
		local kind = one.name ~= TAG and kind_of(one.name) or nil
		if not kind or one.is ~= "text" then return { one } end
		return property_kind.from_text(kind, one.name, one.text)
	end
	--: is_function(read, { Property }, { List(Property) })
	local function has(all, this_property)
		--: is(all, List(Property)); is(this_property, Property)
		for _, one in ipairs(all) do if settable.is_same(one, this_property) then return true end end
		return false
	end
	--: is_function(has, { List(Property), Property }, { Boolean })
	local function changing(how)
		--: is(how, String)
		local function change(this_property, told)
			--: is(this_property, Property); is(told, results.Told(Nothing))
			local name = this_property.name
			local kind = name ~= TAG and kind_of(name) or nil
			local is_list = kind ~= nil and kind.is_list
			if this_property.is == "text" and not is_list then
				if how == "set" then return own.set(this_property, told) elseif how == "remove" then return own.remove(this_property, told) else return own.add_another(this_property, told) end
			end
			local text = property_kind.to_text(this_property)
			if how == "set" then return own.set({ is = "text", name = name, text = text }, told) end
			local running = { stop = function() end } --: is(running, Running)
			running = own.list(function(listed)
				if listed.is ~= "done" then return told(listed) end
				-- The one text that the name has there.
				local there = nil --: is(there, Optional(property.Text))
				for _, one in ipairs(listed.value) do if one.is == "text" then if one.name == name and one.text ~= "" then there = one end else continue end end
				local now = there and read(there) or {}
				if how == "add another" then
					if has(now, this_property) then return told(results.nothing) end
					local before = there and is_list and there.text .. ", " or ""
					running = (before ~= "" and own.set or own.add_another)({ is = "text", name = name, text = before .. text }, told)
					return
				end
				if not there or not has(now, this_property) then return told(results.nothing) end
				local left = {} --: is(left, List(String))
				for _, one in ipairs(now) do if not settable.is_same(one, this_property) then left[#left + 1] = property_kind.to_text(one) end end
				if #left == 0 then running = own.remove(there, told) else running = own.set({ is = "text", name = name, text = table.concat(left, ", ") }, told) end
			end)
			return { stop = function() running.stop() end }
		end
		--: is(change, settable.Change)
		return change
	end
	--: is_function(changing, { String }, { settable.Change })
	local as_text = { list = function(told)
		return own.list(function(listed)
			if listed.is ~= "done" then return told(listed) end
			local out = {} --: is(out, List(Property))
			for _, one in ipairs(listed.value) do for _, each in ipairs(read(one)) do out[#out + 1] = each end end
			told(results.done(out))
		end)
	end, set = changing("set"), add_another = changing("add another"), remove = changing("remove") } --: is(as_text, settable.Settable)
	return as_text
end
