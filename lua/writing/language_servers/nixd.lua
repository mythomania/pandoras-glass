-- nixd (github.com/nix-community/nixd), for Nix.
--
-- What it knows of packages and options it evaluates from the person's nixpkgs, which it isn't given: so it helps with what is in the file itself.
local server_entry = require("writing.language_servers.server_entry")

local entry = { setting_name = "nixd", people_name = "nixd", of_languages = { "nix" }, language_ids = { nix = "nix" }, root_names = { "flake.nix" }, needs_root = false, find_start = server_entry.installed("nixd", {}) }
--: is(entry, server_entry.ServerEntry)
return entry
