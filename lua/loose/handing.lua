-- Something as other programs take it, from the clipboard or by dragging: each picks the type that it knows best. Nothing is made before
-- one of them asks for it.
--
--   handing.text(text) -> offered (window.selections)
--   handing.file({ name, type, path, more }) -> offered: as a file, and as its bytes. path(done): gives a path that other programs may have, or nil and why;
--     it's asked once. more: what else it can be, by type: { type, bytes(done) }
-- Taken for granted: that whoever is handed a path only reads it, and soon.
local selections = require("window.selections")

local M = {}

M.text = selections.text

--: Other = { type = String, bytes = Function({ Function({ Optional(String), Optional(String) }, {}) }, {}) }
-- type: of the file. read: the bytes of a file. log: told why something can't be handed out.
--: File = { type = Optional(String), path = Function({ Function({ Optional(String), Optional(String) }, {}) }, {}), read = Function({ String }, { Optional(String), Optional(String) }), more = List(Other), log = Function({ String }, {}) }

-- RFC 3986: what isn't unreserved or a separator is escaped.
local function address_of(path)
	--: is(path, String)
	return "file://" .. path:gsub("[^%w%-%._~/]", function(c)
		--: is(c, String)
		return ("%%%02X"):format(c:byte() or 0)
	end)
end
--: is_function(address_of, { String }, { String })
M.address_of = address_of

function M.file(o)
	--: is(o, File)
	local types, by_type, known, waiting = { "text/uri-list", "x-special/gnome-copied-files" }, {}, nil, nil
	--: is(types, List(String))
	--: is(by_type, Map(String, Function({ Function({ Optional(String), Optional(String) }, {}) }, {})))
	--: is(known, Optional(String))
	--: is(waiting, Optional(List(Function({ Optional(String) }, {}))))
	-- What asks while it's being made waits for the same.
	local function path(done)
		--: is(done, Function({ Optional(String) }, {}))
		if known then return done(known) end
		if waiting then
			waiting[#waiting + 1] = done
			return
		end
		local all = { done }
		--: is(all, List(Function({ Optional(String) }, {})))
		waiting = all
		o.path(function(one, why)
			known, waiting = one, nil
			if not one then o.log(why or "it can't be handed to other programs") end
			for _, each in ipairs(all) do each(one) end
		end)
	end
	local own = o.type
	if own then
		by_type[own], types[#types + 1] = function(done)
			path(function(one)
				if one then done(o.read(one)) else done(nil, nil) end
			end)
		end, own
	end
	for _, one in ipairs(o.more) do
		if not by_type[one.type] then by_type[one.type], types[#types + 1] = one.bytes, one.type end
	end
	return { types = types, write = function(mime, give)
		if mime == "text/uri-list" then
			return path(function(one) give(one and address_of(one) .. "\r\n") end)
		elseif mime == "x-special/gnome-copied-files" then
			return path(function(one) give(one and "copy\n" .. address_of(one)) end)
		end
		local bytes = by_type[mime]
		if not bytes then return give(nil) end
		bytes(function(data, why)
			if why then o.log(why) end
			give(data)
		end)
	end }
end
--: is_function(M.file, { File }, { selections.Offered })

return M
