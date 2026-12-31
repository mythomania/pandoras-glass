-- ids(random) -> an id that nobody else has, also not another person who changes the same board at the same time. random(count) -> bytes. page/boards/random_ids.js is the one for pages, which has its own.
local hash = require("web.hash")

return function(random)
	--: is(random, Function({ Number }, { String }))
	return hash.hex_from_bytes(random(10))
end
