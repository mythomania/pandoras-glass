-- Why one declared type or function isn't another, for errors.
--
-- reasons(types, show) -> reason(lhs, rhs) -> nil if there is nothing to tell besides their names, or one of
--   { missing = the keys of the fields that only rhs has }
--   { key, difference }: the first field that is something else
--   { difference }: of two functions
--   { is_parent }: rhs extends lhs
--   { fits }: only the declaration is missing. true, or nil if parts of lhs aren't known
-- difference: { part, position?, got, wanted }. part: "is", "fixed" if it can't be assigned, or of a function "takes" or
--   "returns", with the types as text, or "takes count" or "returns count", with numbers, or "other". position: of the
--   parameter, if there are several. is_any: a function without a name for its type can arrive there, whatever `wanted` is
return function(types, show)
	-- What a declared type or the instances of a class have under a key.
	local function entry_of(type, key)
		return type.fields[key] or type.class and type.class.fields[key]
	end

	-- skipped: 1 for methods, whose first parameter is what they are called on
	local function difference_of(lhs, rhs, skipped)
		local takes, gets = #lhs.params, #rhs.params
		if takes > gets and not rhs.params.rest then
			return { part = "takes count", got = takes - skipped, wanted = gets - skipped }
		end
		for index = skipped + 1, lhs.params.rest and math.max(takes, gets) + 1 or takes do
			local given, wanted = lhs.params[index] or lhs.params.rest, rhs.params[index] or rhs.params.rest
			if wanted and types.would_fit(wanted, given) == false then
				return { part = "takes", position = takes - skipped > 1 and index - skipped or nil, got = show(given), wanted = show(wanted),
					is_any = given.declared and wanted.kind == "function" and not wanted.declared }
			end
		end
		local given = lhs.results.rest
		if not rhs.results.rest and (not given or given == types.UNKNOWN) and #rhs.results > 0 and #lhs.results ~= #rhs.results then
			return { part = "returns count", got = #lhs.results, wanted = #rhs.results }
		end
		for index = 1, math.min(#lhs.results, #rhs.results) do
			if types.would_fit(lhs.results[index], rhs.results[index]) == false then
				return { part = "returns", got = show(lhs.results[index]), wanted = show(rhs.results[index]) }
			end
		end
		return nil
	end

	local function function_reason(lhs, rhs)
		local fits = types.would_fit(types.unnamed(lhs), types.unnamed(rhs))
		return { difference = fits ~= true and (difference_of(lhs, rhs, 0) or fits == false and { part = "other" }) or nil,
			fits = fits or nil }
	end

	-- Of two fields that aren't of the same type.
	local function field_difference(has, wanted)
		local got, needed = has.get, wanted.get
		if has.tag or wanted.tag then
			return { part = "is", got = has.tag and ("%q"):format(has.tag) or show(got),
				wanted = wanted.tag and ("%q"):format(wanted.tag) or show(needed) }
		elseif wanted.set and not has.set and types.would_fit(got, needed) then
			return { part = "fixed" }
		elseif got.kind ~= "function" or needed.kind ~= "function" or needed.declared then
			return { part = "is", got = show(got), wanted = show(needed) }
		elseif not has.is_method ~= not wanted.is_method then
			return { part = "is", got = has.is_method and "method" or "function", wanted = wanted.is_method and "method" or "function" }
		end
		local skipped = wanted.is_method and 1 or 0
		local difference = difference_of(got, needed, skipped)
		if not difference and got.declared then
			return { part = "is", got = show(got), is_any = true }
		elseif not difference then
			-- It would do, but what is put into the field might not.
			difference = difference_of(needed, got, skipped) or { part = "other" }
			difference.got, difference.wanted, difference.is_any = difference.wanted, difference.got, nil
		end
		return difference
	end

	return function(lhs, rhs)
		if lhs.kind ~= rhs.kind or not rhs.declared or lhs.args and lhs.constructor == rhs.constructor then
			return nil
		elseif types.as_parent(rhs, lhs) then
			return { is_parent = true }
		elseif lhs.kind == "prim" then
			return nil
		elseif lhs.kind == "function" then
			return function_reason(lhs, rhs)
		elseif not (lhs.declared or lhs.class) then
			return nil
		end
		local missing, different, fits = {}, nil, true
		for _, key in ipairs(rhs.order) do
			local wanted, has = rhs.fields[key], entry_of(lhs, key)
			if not has then
				missing[#missing + 1] = key
			elseif has.get then
				local does_fit = types.would_fit(has.get, wanted.get)
				if does_fit and wanted.set then
					-- What can't be assigned there never fits.
					does_fit = has.set ~= nil and types.would_fit(wanted.set, has.set)
				end
				fits = fits and does_fit or nil
				if not different and does_fit == false then
					different = { key = key, difference = field_difference(has, wanted) }
				end
			else
				fits = nil
			end
		end
		return #missing > 0 and { missing = missing } or different or { fits = fits }
	end
end
