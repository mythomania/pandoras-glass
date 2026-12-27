-- What the person wants of the schemas of data files (data.schemas).
--
--   none(): as if nothing were set
local M = {}

-- off: formats (data.languages) without schemas. files: which schema files with names of that pattern have, "none": none.
--: Association = { pattern = String, address = String }
--: Settings = { is_on = Boolean, off = Set(String), files = List(Association) }

function M.none() return { is_on = true, off = {}, files = {} } end
--: is_function(M.none, {}, { Settings })

return M
