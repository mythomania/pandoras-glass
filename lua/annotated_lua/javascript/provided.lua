-- The files that only have the types of what JavaScript itself provides, under its names (lua/web/browser.lua says how they are used), and the module that has these things. "": none, as they
-- are there for every module: globalThis.
return {
	["lua/web/browser.lua"] = "",
	["lua/in_vscode/node.lua"] = "",
	["lua/in_vscode/child_process.lua"] = "node:child_process",
	["lua/in_vscode/vscode.lua"] = "vscode",
}
