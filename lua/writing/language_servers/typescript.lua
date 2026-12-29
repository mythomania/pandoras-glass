-- The language server in TypeScript 7 and later, for TypeScript and JavaScript: `tsc --lsp --stdio`. Earlier versions of tsc have none, and end at once.
local server_entry = require("writing.language_servers.server_entry")

local entry = { setting_name = "typescript", people_name = "TypeScript 7", of_languages = { "typescript", "tsx", "javascript" }, needs_root = false,
	language_ids = { ts = "typescript", mts = "typescript", cts = "typescript", tsx = "typescriptreact", js = "javascript", mjs = "javascript", cjs = "javascript", jsx = "javascriptreact" },
	root_names = { "tsconfig.json", "jsconfig.json", "package.json" }, find_start = server_entry.installed("tsc", { "--lsp", "--stdio" }) }
--: is(entry, server_entry.ServerEntry)
return entry
