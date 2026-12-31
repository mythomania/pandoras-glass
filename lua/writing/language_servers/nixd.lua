-- nixd (github.com/nix-community/nixd), for Nix.
--
-- It gets its information about packages and options by evaluating the user's nixpkgs, which the sandbox doesn't let it read. So it only
-- helps with what is in the file itself.
local server_entry = require("writing.language_servers.server_entry")

local entry = { setting_name = "nixd", display_name = "nixd", language_names = { "nix" }, language_id_by_extension = { nix = "nix" }, root_marker_paths = { "flake.nix" }, requires_root_marker = false, find_start = server_entry.find_installed_server("nixd", {}) }
--: is(entry, server_entry.ServerEntry)
return entry
