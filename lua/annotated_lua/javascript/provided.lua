-- The files that only have the types of what JavaScript itself provides, under its names (lua/web/browser.lua says how they are used), and the module that has these things. "": none, as they
-- are there for every module: globalThis.
return {
	["lua/web/browser.lua"] = "",
	["lua/vscode_extension/node.lua"] = "",
	["lua/vscode_extension/child_process.lua"] = "node:child_process",
	["lua/vscode_extension/vscode.lua"] = "vscode",
}
