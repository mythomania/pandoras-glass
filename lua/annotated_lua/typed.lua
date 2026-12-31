-- typed(repository, path) -> whether the types of that file are to be checked, as `typed_places`, `not_yet_typed` and `untyped` of repository.lua say: the longest folder that it is
-- in decides. If not, why, unless none of them has it; and then, for one of `not_yet_typed`, that folder, or nil. Last, for one that isn't: why the names that it uses of declared types
-- aren't checked either, as `unchecked_names` says, or nil if they are (docs/types.md, "Files without types").
--: TypedPlaces = { typed_places = List(String), not_yet_typed = List(String), untyped = Map(String, String), unchecked_names = Map(String, String) }
local function is_checked(repository, path)
	--: is(repository, TypedPlaces); is(path, String)
	--: returns(Boolean, Optional(String), Optional(String), Optional(String))
	local longest, is_typed = "", false
	for _, folder in ipairs(repository.typed_places) do
		if #folder > #longest and path:sub(1, #folder) == folder then longest, is_typed = folder, true end
	end
	for _, folder in ipairs(repository.not_yet_typed) do
		if #folder > #longest and path:sub(1, #folder) == folder then longest, is_typed = folder, false end
	end
	local reason = is_typed and repository.untyped[path] or nil
	if not reason and (is_typed or longest == "") then return is_typed, nil, nil, nil end
	local unchecked_because = nil
	for folder, because in pairs(repository.unchecked_names) do
		if path:sub(1, #folder) == folder then unchecked_because = because end
	end
	if reason then return false, reason, nil, unchecked_because end
	return false, "has no types yet", longest, unchecked_because
end
return is_checked
