-- Writes data/schemas/schemastore.txt.gz from SchemaStore's catalog as it is today, as data.schema_names reads it: only patterns and addresses. What it says for
-- people is left out, and so are schemas without patterns.
--
--   bin/luajit lua/data/from_schemastore.lua
--
-- Each update adds about 32 KB to the history of the repository. Needs: curl, gzip.
local ROOT = arg[0]:match("^(.*)/lua/data/[^/]*$") or "."
local modules = dofile(ROOT .. "/lua/sandbox.lua").modules(ROOT .. "/lua/")
local programs = dofile(ROOT .. "/lua/script_host.lua")(ROOT, modules)
local json = modules.require("web.json")

programs.run_main_and_exit("from_schemastore.lua", function()
	local text = programs.run_or_fail({ "curl", "-sSf", "--max-time", "120", "https://www.schemastore.org/api/json/catalog.json" }, { output = "text" })
	local catalog = assert(json.parse(text))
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
	local list = "# https://www.schemastore.org/api/json/catalog.json, " .. os.date("!%Y-%m-%d") .. ". Address, then patterns, with tabs between. See licenses/SchemaStore.txt\n" .. table.concat(lines, "\n") .. "\n"
	-- -n: the same list always gives the same bytes.
	programs.replace_file(programs.root .. "/data/schemas/schemastore.txt.gz", programs.run_or_fail({ "gzip", "-9nc" }, { input = list, output = "text" }))
end)
