-- SchemaStore's catalog as data.schema_names reads it: what it says for people is left out, and so are schemas without patterns.
--
--   bin/luajit tools/schemas.lua CATALOG.json DATE > LIST        see schemas.sh
local root = arg[0]:match("^(.*)tools/[^/]*$")
local json = dofile(root .. "lua/sandbox.lua").modules(root .. "lua/").require("web.json")
local file = assert(io.open(arg[1], "rb"))
local catalog = assert(json.read(file:read("*a")))
file:close()

local lines = {}
for _, one in ipairs(catalog.fields.schemas.items) do
	local patterns = one.fields.fileMatch
	if patterns and #patterns.items > 0 then
		local line = one.fields.url .. "\t" .. table.concat(patterns.items, "\t")
		assert(not line:find("\n") and one.fields.url:find("^https://"), "an unexpected address or pattern: " .. line)
		lines[#lines + 1] = line
	end
end
-- By address, as it's smaller then once it's compressed.
table.sort(lines)
io.write("# https://www.schemastore.org/api/json/catalog.json, ", arg[2], ". Address, then patterns, with tabs between. See licenses/SchemaStore.txt\n", table.concat(lines, "\n"), "\n")
