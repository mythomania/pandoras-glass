-- Only passes on to lua/annotated_lua/serving_editor.lua: the extension for VS Code looked for the language server here until December 2026. It goes once nobody has that extension any more
-- (docs/backlog.md).
local root = arg[0]:match("^(.*)/lua/writing/[^/]*$") or "."
arg = { [-1] = arg[-1], [0] = root .. "/lua/everything/start.lua", "start=annotated_lua.serving_editor" }
dofile(arg[0])
