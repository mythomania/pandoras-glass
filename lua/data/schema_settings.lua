-- What the person wants of the schemas of data files (data.schemas).
--
--   none(): as if nothing were set
local M = {}

-- off: formats (data.languages) without schemas. files: which schema files with names of that pattern have, "none": none.
--: Association = { pattern = String, address = String }
--: Settings = { disabled_formats = Set(String), files = List(Association) }

function M.none()
	--: returns(Settings)
	return { disabled_formats = {}, files = {} }
end

return M
