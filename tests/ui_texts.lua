-- What example.own needs to write what ui.kept gives, for tests/stored.lua. Its plain data can be anything, so it's handed over.
local plain = require("things.plain")

return { write = function(saved, part) return plain.write(saved[part] or {}) end, read = function(parts)
	local saved = {}
	for _, part in ipairs({ "choices", "places", "fields", "focus", "planes" }) do saved[part] = assert(plain.read(parts[part] or "{}")) end
	return saved
end }
