-- An extension for VS Code as the file that `code --install-extension` takes. Microsoft's marketplace wants more in it (extension.vsixmanifest), which isn't made here.
--
--   vsix(crc32, manifest, files) -> its bytes. crc32: inflate's. manifest: the text of package.json. files: the content of the others by their paths in the extension
local zip = require("packages.zip")

local function vsix(crc32, manifest, files)
	--: is(crc32, Function({ Number, String }, { Number })); is(manifest, String); is(files, Map(String, String))
	local all = {} --: is(all, Map(String, String))
	for path, content in pairs(files) do all["extension/" .. path] = content end
	all["extension/package.json"] = manifest
	return zip(crc32, all)
end
--: is_function(vsix, { Function({ Number, String }, { Number }), String, Map(String, String) }, { String })

return vsix
