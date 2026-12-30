-- The properties of a thing that a person can set, change and remove (search.property): any name with any value. What kind of thing it is, and where the properties are kept, is
-- the implementation's: with the thing itself, as the extended attributes of a file on a disk are, or beside it, as search.stored_editable_properties keeps them.
--
--   Settable:
--     list(told): those that are set now
--     set(property, told): replaces all of that name. add_another(property, told): keeps them; done if it's there already, and fails where a name can only be there once
--     remove(property, told): exactly this one; done if it isn't there
--     All three fail for a property that can't be kept there, and then nothing is written.
--   settable.either(own, kept) -> a Settable of a thing whose own storage can't keep everything: what `own` refuses, or can't be asked for, `kept` has. Listed are those of both
local property = require("search.property")
local results = require("results")

local M = {}

--: local Running = results.Operation
--: local Nothing = results.NoValue
--: local List_ = results.ReadOnly(Function({ results.ResultCallback(List(property.Property)) }, { Running }))
--: Change = Function({ property.Property, results.ResultCallback(Nothing) }, { Running })
--: EditableProperties = {
--:   list = List_,
--:   set = Change,
--:   add_another = Change,
--:   remove = Change,
--: }

local function is_same(one, other)
	--: is(one, property.Property); is(other, property.Property)
	--: returns(Boolean)
	if one.name ~= other.name then return false end
	if one.discriminator == "text" then return other.discriminator == "text" and one.text == other.text
	elseif one.discriminator == "number" then return other.discriminator == "number" and one.number == other.number
	elseif one.discriminator == "time" then return other.discriminator == "time" and one.unix_seconds == other.unix_seconds
	else return other.discriminator == "yes or no" and one.is_true == other.is_true end
end
M.is_same = is_same

function M.either(own, kept)
	--: is(own, EditableProperties); is(kept, EditableProperties)
	--: returns(EditableProperties)
	local function list(told)
		--: is(told, results.ResultCallback(List(property.Property)))
		local running = { cancel = function() end } --: is(running, Running)
		running = own.list(function(first)
			running = kept.list(function(second)
				if second.discriminator ~= "done" then return told(second) end
				local all = {} --: is(all, List(property.Property))
				for _, one in ipairs(first.discriminator == "done" and first.value or {}) do all[#all + 1] = one end
				for _, one in ipairs(second.value) do
					local is_there = false
					for _, other in ipairs(all) do is_there = is_there or is_same(one, other) end
					if not is_there then all[#all + 1] = one end
				end
				told(results.success(all))
			end)
		end)
		return { cancel = function() running.cancel() end }
	end
	--: is(list, List_)
	-- What `kept` has under the name goes when the thing itself takes a new value for it, so that the name has the one value that was set.
	local function set(this_property, told)
		--: is(this_property, property.Property); is(told, results.ResultCallback(Nothing))
		local running = { cancel = function() end } --: is(running, Running)
		running = own.set(this_property, function(done)
			if done.discriminator == "stopped" then return told(done) end
			if done.discriminator ~= "done" then
				running = kept.set(this_property, told)
				return
			end
			running = kept.list(function(listed)
				local left = {} --: is(left, List(property.Property))
				for _, one in ipairs(listed.discriminator == "done" and listed.value or {}) do if one.name == this_property.name then left[#left + 1] = one end end
				local function go_on(i)
					--: is(i, Number)
					--: returns()
					local one = left[i]
					if not one then return told(results.success_without_value) end
					running = kept.remove(one, function() go_on(i + 1) end)
				end
				go_on(1)
			end)
		end)
		return { cancel = function() running.cancel() end }
	end
	--: is(set, Change)
	local function add_another(this_property, told)
		--: is(this_property, property.Property); is(told, results.ResultCallback(Nothing))
		local running = { cancel = function() end } --: is(running, Running)
		running = own.add_another(this_property, function(done)
			if done.discriminator == "done" or done.discriminator == "stopped" then return told(done) end
			running = kept.add_another(this_property, told)
		end)
		return { cancel = function() running.cancel() end }
	end
	--: is(add_another, Change)
	local function remove(this_property, told)
		--: is(this_property, property.Property); is(told, results.ResultCallback(Nothing))
		local running = { cancel = function() end } --: is(running, Running)
		running = kept.remove(this_property, function(done)
			if done.discriminator ~= "done" then return told(done) end
			-- Only what the thing has itself is removed from it: one that can't be written to would fail for a property that it never had.
			running = own.list(function(listed)
				local has = false
				for _, one in ipairs(listed.discriminator == "done" and listed.value or {}) do has = has or is_same(one, this_property) end
				if not has then return told(results.success_without_value) end
				running = own.remove(this_property, told)
			end)
		end)
		return { cancel = function() running.cancel() end }
	end
	--: is(remove, Change)
	local both = { list = list, set = set, add_another = add_another, remove = remove } --: is(both, EditableProperties)
	return both
end

return M
