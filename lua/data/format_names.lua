-- The formats of data files that everything can read (data.languages), by the names that the settings have for them. Apart from that, so that the settings can be read where the languages can't be, as in a page.
local M = {}

--: Name = { id = String, label = String }
M.formats = {
	{ id = "json", label = "JSON" },
	{ id = "jsonl", label = "JSON Lines" },
	{ id = "jsonc", label = "JSON with comments" },
	{ id = "yaml", label = "YAML" },
	{ id = "toml", label = "TOML" },
	{ id = "ini", label = "INI" },
	{ id = "desktop", label = "Desktop entry" },
	{ id = "unit", label = "systemd unit" },
	{ id = "properties", label = "Properties" },
	{ id = "env", label = ".env" },
} --: is(M.formats, List(Name))

return M
