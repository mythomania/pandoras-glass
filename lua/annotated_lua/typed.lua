-- typed(repository, path) -> whether the types of that file are to be checked, as `typed_places`, `not_yet_typed` and `untyped` of repository.lua say: the longest folder that it is
-- in decides. If not, why, unless none of them has it; and then, for one of `not_yet_typed`, that folder.
--: TypedPlaces = { typed_places = List(String), not_yet_typed = List(String), untyped = Map(String, String) }
local function is_checked(repository, path)
	--: is(repository, TypedPlaces); is(path, String)
	--: returns(Boolean, Optional(String), Optional(String))
	local longest, is_typed = "", false
	for _, folder in ipairs(repository.typed_places) do
		if #folder > #longest and path:sub(1, #folder) == folder then longest, is_typed = folder, true end
	end
	for _, folder in ipairs(repository.not_yet_typed) do
		if #folder > #longest and path:sub(1, #folder) == folder then longest, is_typed = folder, false end
	end
	if is_typed and repository.untyped[path] then return false, repository.untyped[path] end
	if is_typed or longest == "" then return is_typed end
	return false, "has no types yet", longest
end
return is_checked
