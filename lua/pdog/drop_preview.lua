-- Reads what is held over a window before it's dropped, for a preview of it there. Nothing is written, and nothing is fetched from the network.
--
--   held.new({ small, small_at, most_bytes, now_ms, wake }) -> Held
--     small(name, begins, bytes, told): its preview: told(small), or told(nil). small_at(path, told) -> stop: that of a file on this computer; told each time that it changes, and not at all if it has none. most_bytes(): larger ones aren't previewed; 0: none are
--   Held: over(given, told): it's held over a place that would take it; the same `given` again changes nothing. told(name, small): when it's read, and again when the preview changes. leave(): it's gone, or was dropped
--     of(given) -> the same Given, which gives at once what was already read
-- Nobody says how large it is, so it's read up to the limit. Firefox encodes a picture only when it's asked for, which takes a while and can't be canceled, so it isn't asked before the pointer has rested in the window.
local handed = require("pdog.item_transfer")
local naming = require("data_transfer.suggested_file_names")
local selections = require("window.data_exchange")
local taking = require("data_transfer.received_data")
local way = require("pdog.viewer")

local M = {}

--: Told = Function({ String, way.Thumbnail }, {})
--: Options = { small_at = Function({ String, Function({ way.Thumbnail }, {}) }, { Function({}, {}) }), small = Function({ String, String, String, Function({ Optional(way.Thumbnail) }, {}) }, {}), most_bytes = Function({}, { Number }), now_ms = Function({}, { Number }), wake = Function({ Function({}, {}), Optional(Number) }, {}) }
--: is_data_type(Options)
--: Held = { over = Function({ selections.DataOffer, Told }, {}), leave = Function({}, {}), of = Function({ selections.DataOffer }, { selections.DataOffer }) }
-- read: what has come completely, by type.
--: Now = { given = selections.DataOffer, read = Map(String, String), stop = Optional(Function({}, {})), is_gone = Boolean }

local REST_MS, KEPT_MS = 200, 2000

function M.new(o)
	--: is(o, Options)
	--: returns(Held)
	local now = nil --: is(now, Optional(Now))

	local function begin(own, told)
		--: is(own, Now); is(told, Told)
		--: returns()
		local part, most = own.given.read_with_limit, o.most_bytes()
		local kinds = own.given.media_types[handed.OWN] and {} or taking.picture_types(own.given.media_types) --: is(kinds, List(String))
		if not part or most <= 0 then return end
		local function pictured()
			if #kinds == 0 then return end
			local function read(mime, limit, done)
				--: is(mime, String); is(limit, Number); is(done, Function({ Optional(String) }, {}))
				--: returns()
				own.stop = part(mime, limit, function(bytes)
					own.stop = nil
					if own.is_gone then return end
					if bytes then own.read[mime] = bytes end
					done(bytes)
				end)
			end
			local name_type = taking.name_type(own.given.media_types)
			local function go_on(name)
				--: is(name, Optional(String))
				--: returns()
				-- Firefox makes both types anew. The JPEG is there sooner and much smaller, but has no transparency, so it's only for a picture that never had any.
				local is_photo = name ~= nil and name:lower():find("%.jpe?g$") ~= nil and own.given.media_types["image/jpeg"] == true
				if is_photo then table.insert(kinds, 1, "image/jpeg") end
				local last = 0
				local function ask()
					--: returns()
					last = last + 1
					local mime = kinds[last]
					if not mime then return end
					read(mime, most, function(bytes)
						if not bytes then return end
						if bytes == "" then return ask() end
						-- As it will be called, and what is taken on the drop is the PNG.
						local as = is_photo and own.given.media_types["image/png"] and "image/png" or mime
						local shown = naming.of_bytes(name or mime:match(';name="([^"]+)"'), nil, as:find("^image/") and as or nil) or "Image" .. naming.file_extension_from_media_type(as)
						o.small(shown, bytes:sub(1, way.BEGINS), bytes, function(small) if small and not own.is_gone then told(shown, small) end end)
					end)
				end
				ask()
			end
			if name_type then read(name_type, 65536, function(text) go_on(text and taking.plain(text)) end) else go_on(nil) end
		end
		if own.given.media_types["text/uri-list"] and not own.given.media_types[handed.OWN] then
			own.stop = part("text/uri-list", 65536, function(list)
				own.stop = nil
				local path = list and taking.addresses(list)[1]
				if own.is_gone then return end
				if not path then return pictured() end
				local name = path:match("([^/]+)/*$") or path
				told(name, { picture = nil, text = nil })
				own.stop = o.small_at(path, function(small) told(name, small) end)
			end)
			return
		end
		pictured()
	end

	local function leave()
		local own = now
		if not own or own.is_gone then return end
		own.is_gone = true
		if own.stop then own.stop() end
		own.stop = nil
		-- A drop comes after it has left.
		o.wake(function() if now == own then now = nil end end, o.now_ms() + KEPT_MS)
	end
	return { over = function(given, told)
		if now and now.given == given and not now.is_gone then return end
		leave()
		local own = { given = given, read = {}, stop = nil, is_gone = false } --: is(own, Now)
		now = own
		o.wake(function() if not own.is_gone then begin(own, told) end end, o.now_ms() + REST_MS)
	end, leave = leave, of = function(given)
		local own = now
		if not own or own.given ~= given or next(own.read) == nil then return given end
		local there = own.read
		return { get_pressed_modifiers = given.get_pressed_modifiers, is_move_allowed = given.is_move_allowed, set_drop_effect = given.set_drop_effect, media_types = given.media_types, set_accepted_type = given.set_accepted_type, finish_reading = given.finish_reading, read_with_limit = nil, read = function(mime, fn)
			local bytes = there[mime]
			if bytes then return o.wake(function() fn(bytes) end, o.now_ms()) end
			given.read(mime, fn)
		end }
	end }
end

return M
