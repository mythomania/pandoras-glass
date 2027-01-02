-- Earlier versions of files to compare with, such as the one in the last commit of a repository.
local M = {}

-- The callback of PreviousVersionSource.subscribe. Takes the content, or nil if the file has no earlier version or it isn't known any more.
--: PreviousContentCallback = Function({ Optional(String) }, {})
-- label: Names the version, such as "last commit".
-- subscribe(path, callback): Calls back once the content is known and whenever it changes. Returns a function that unsubscribes, or nil if
--   it's clear at once that the file has no earlier version.
local PreviousVersionSource = {} --: is_interface(PreviousVersionSource)
PreviousVersionSource.label = {} --: is_interface_field(PreviousVersionSource.label, String)
function PreviousVersionSource.subscribe(file_path, on_content)
	--: is(file_path, String); is(on_content, PreviousContentCallback)
	--: returns(Optional(Function({}, {})))
end

-- Returns a source that uses the first of the sources that doesn't return nil for a path. Its label is the label of the first source.
function M.create_first_available_source(sources)
	--: is(sources, List(PreviousVersionSource))
	--: returns(PreviousVersionSource)
	local first_source = sources[1]
	local combined_source = { label = first_source and first_source.label or "", subscribe = function(path, callback)
		for _, source in ipairs(sources) do
			local unsubscribe = source.subscribe(path, callback)
			if unsubscribe then return unsubscribe end
		end
		return nil
	end } --: is(combined_source, PreviousVersionSource)
	return combined_source
end

M.PreviousVersionSource = PreviousVersionSource
return M
