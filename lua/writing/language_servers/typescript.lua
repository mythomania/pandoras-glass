-- The language server of TypeScript 7 and later, for TypeScript and JavaScript: `tsc --lsp --stdio`. Earlier versions of tsc don't have one
-- and exit immediately.
local server_entry = require("writing.language_servers.server_entry")

local entry = { setting_name = "typescript", display_name = "TypeScript 7", language_names = { "typescript", "tsx", "javascript" }, requires_root_marker = false,
	language_id_by_extension = { ts = "typescript", mts = "typescript", cts = "typescript", tsx = "typescriptreact", js = "javascript", mjs = "javascript", cjs = "javascript", jsx = "javascriptreact" },
	root_marker_paths = { "tsconfig.json", "jsconfig.json", "package.json" }, find_start = server_entry.find_installed_server("tsc", { "--lsp", "--stdio" }) }
--: is(entry, server_entry.ServerEntry)
return entry
