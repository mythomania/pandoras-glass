-- The page's side of web.resource_server: what a function of a thing far away does is a request, and the browser keeps what may be kept.
--
--   asking.new(browser, told, bytes, is_old_wanted) -> an Asking. told: of browser_client.event_stream_client. is_old_wanted(): whether what is asked for right now is only wanted from the browser's cache
--     bytes: texts as pages have them (page/web/bytes.js), from bytes and back
--     asking.side: a Side of web.codec, for the addresses beside the page. ask with the name "": the thing itself, with its type
--     asking.buffers(): for contents that are large and no texts, such as geometry: a Side whose answers of bytes stay as they came. Where the interface says that a function gives a results.Content, a name comes instead, and
--       take(name) gives its bytes, only while it's being told. What is JSON comes as always
local browsers = require("web.browser")
local carried = require("web.codec")
local json = require("web.json")
local results = require("results")
local texts = require("unicode.text_operations")
local tolds = require("browser_client.event_stream_client")

local M = {}

--: local Heard = carried.DecodedResult
--: local Hear = Function({ Heard }, {})
--: local Follow = Function({ results.Progress }, {})
--: Bytes = { text_of = Function({ browsers.TypedArray }, { String }), bytes_of = Function({ String }, { browsers.TypedArray }) }
-- What becomes of an answer that is bytes, and no JSON.
--: Content = Function({ browsers.ArrayBuffer }, { String })
--: Buffers = { side = carried.Endpoint, take = Function({ String }, { Optional(browsers.ArrayBuffer) }) }
--: Asking = { side = carried.Endpoint, buffers = Function({}, { Buffers }) }

local NO_CONNECTION, NOT_CONNECTED, AGAIN_MS = "The computer can't be reached.", "This device is no longer connected. Open a new link from the computer.", 1000
local UNKNOWN = "Unexpected response from the computer."
-- What a server takes at most is 16 KB, with the headers.
local MOST = 8000
-- What it takes at once with a change (bytes).
local MOST_SENT = 32 * 1024 * 1024
-- This computer, or a tunnel to another: reached without any network, too.
local HERE = { localhost = true, ["127.0.0.1"] = true } --: is(HERE, Set(String))
-- For so long it's asked how a change ended, when nobody answers, and by so much both clocks can differ.
local LONGEST_MS, CLOCKS_MS = 60000, 5000

local function not_now(why)
	--: is(why, String)
	--: returns(results.Unavailable)
	return { discriminator = "not now", error_message = why, retry_after_ms = nil }
end

local DIGITS = { "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "a", "b", "c", "d", "e", "f" }

local function nothing() end

local function heard_of(answer)
	--: is(answer, Optional(json.Json))
	--: returns(Heard)
	if type(answer) == "table" and answer.discriminator == "object" then
		local f = answer.fields
		local is, said, kind, again = f.discriminator, f.why, f.type, f.again_in_ms
		local why = type(said) == "string" and said or ""
		if is == "done" then return { discriminator = "done", value = f.value, type_name = type(kind) == "string" and kind or nil } end
		if is == "failed" then return { discriminator = "failed", error_message = why } end
		if is == "unclear" then return { discriminator = "unclear", error_message = why } end
		if is == "stopped" then return { discriminator = "stopped" } end
		if is == "not now" then return { discriminator = "not now", error_message = why, retry_after_ms = type(again) == "number" and again or nil } end
	else end
	return { discriminator = "failed", error_message = UNKNOWN }
end

function M.new(browser, told, bytes, is_old_wanted)
	--: is(browser, browsers.Window); is(told, tolds.Told); is(bytes, Bytes); is(is_old_wanted, Function({}, { Boolean }))
	--: returns(Asking)
	-- What says that an answer comes later doesn't keep its connection (RFC 7240).
	local function headers()
		--: returns(browsers.Headers)
		local all = browser.Headers.new()
		all.set("Prefer", "respond-async")
		return all
	end
	local function now_ms() return browser.Date.new().getTime() end

	-- hear(heard), or hear(nil, call) if something is under way, by this key. failed(): the connection broke.
	local function heard_in(answer, content, hear, failed)
		--: is(answer, browsers.Response); is(content, Content); is(hear, Function({ Optional(Heard), Optional(String) }, {})); is(failed, Function({}, {}))
		--: returns()
		local kind = answer.headers.get("Content-Type")
		if answer.status == 202 or kind == "application/json" then
			answer.text()["then"](function(text)
				local said = json.parse(text)
				local call = answer.status == 202 and type(said) == "table" and said.discriminator == "object" and said.fields.call or nil
				if type(call) == "string" then hear(nil, call) else hear(heard_of(said), nil) end
			end, failed)
		elseif kind == "application/octet-stream" then
			answer.arrayBuffer()["then"](function(buffer) hear({ discriminator = "done", value = content(buffer), type_name = nil }, nil) end, failed)
		elseif answer.status == 403 then hear({ discriminator = "failed", error_message = NOT_CONNECTED }, nil)
		else hear(not_now(NO_CONNECTION), nil) end
	end

	-- Names one change, for the computer to know it by when it comes again: 32 hexadecimal digits.
	local function new_key()
		--: returns(String)
		local all, out = browser.Uint8Array.new(browser.ArrayBuffer.new(16)), {} --: is(out, List(String))
		browser.crypto.getRandomValues(all)
		for i = 0, all.length - 1 do
			local byte = all.at(i) or 0
			out[#out + 1] = (DIGITS[math.floor(byte / 16) + 1] or "") .. (DIGITS[byte % 16 + 1] or "")
		end
		return table.concat(out)
	end

	-- What became of a change whose answer didn't come, or comes later. sent: when (now_ms).
	local function ending_of(key, progress, sent, content, hear)
		--: is(key, String); is(progress, Follow); is(sent, Number); is(content, Content); is(hear, Hear)
		--: returns()
		local clock, wait = browser.performance, AGAIN_MS
		local ends = clock.now() + LONGEST_MS
		local go = function() end --: is(go, Function({}, {}))
		local function unknown() hear({ discriminator = "unclear", error_message = "Connection lost. This may not have been done." }) end
		local function failed()
			browser.setTimeout(function() go() end, wait)
			wait = math.min(2 * wait, 10 * AGAIN_MS)
		end
		go = function()
			if clock.now() >= ends then return unknown() end
			browser.fetch("calls/" .. key, { headers = headers() })["then"](function(answer)
				if answer.status ~= 404 then
					return heard_in(answer, content, function(heard, call)
						if heard then return hear(heard) end
						told.wait_for(call or key, progress, nil, function()
							ends = clock.now() + LONGEST_MS
							go()
						end)
					end, failed)
				end
				answer.text()["then"](function(text)
					local said = json.parse(text)
					local knows = type(said) == "table" and said.discriminator == "object" and said.fields.knows_ms or 0
					if type(knows) == "number" and now_ms() - sent + CLOCKS_MS < knows then hear(not_now("The request didn't reach the computer.")) else unknown() end
				end, failed)
			end, failed)
		end
		go()
	end

	local function change(address, given, key, progress, content, hear)
		--: is(address, String); is(given, Optional(String)); is(key, String); is(progress, Follow); is(content, Content); is(hear, Hear)
		--: returns()
		local value = given and json.parse(given)
		-- A text that is all of it goes as its bytes, like one that comes.
		local is_text = type(value) == "string"
		local body = bytes.bytes_of(type(value) == "string" and value or given or "")
		if body.length > MOST_SENT then return hear({ discriminator = "failed", error_message = "Too large to send at once." }) end
		if not browser.navigator.onLine and not HERE[browser.location.hostname] then return hear(not_now(NO_CONNECTION)) end
		local sent, all = now_ms(), headers()
		all.set("Idempotency-Key", key)
		all.set("Content-Type", is_text and "application/octet-stream" or "application/json")
		local function failed() ending_of(key, progress, sent, content, hear) end
		browser.fetch(address, { method = "POST", body = body, headers = all })["then"](function(answer)
			heard_in(answer, content, function(heard, _)
				if heard then return hear(heard) end
				told.wait_for(key, progress, nil, failed)
			end, failed)
		end, failed)
	end

	local function ask(asked, hear, content)
		--: is(asked, carried.CallRequest); is(hear, Hear); is(content, Content)
		--: returns(results.Operation)
		local at, name, given, version = asked.address, asked.method_name, asked.argument_json, asked.types_hash
		local thing = "to/" .. browser.encodeURIComponent(at) .. (name ~= "" and "/" .. name or "")
		local hearing = {} --: is(hearing, List(Follow))
		local function tell_progress(progress)
			--: is(progress, results.Progress)
			--: returns()
			for _, one in ipairs(hearing) do one(progress) end
		end
		local function follow_progress(one)
			--: is(one, Follow)
			--: returns()
			hearing[#hearing + 1] = one
		end
		local function stop(key)
			--: is(key, String)
			--: returns()
			browser.fetch("calls/" .. key .. "/stop", { method = "POST" })["then"](nothing, nothing)
		end
		if asked.side_effects ~= "reads" then
			local key = new_key()
			change(thing, given, key, tell_progress, content, hear)
			-- Hanging up doesn't mean it, as a phone does that when it loses its network.
			return { cancel = function() stop(key) end, subscribe_to_progress = follow_progress }
		end
		local aborting, address = browser.AbortController.new(), thing
		local signal = aborting.signal
		if version ~= "" then address = address .. "?as=" .. version end
		if given then address = address .. (version ~= "" and "&" or "?") .. "with=" .. browser.encodeURIComponent(given) end
		local running = { cancel = function() aborting.abort() end, subscribe_to_progress = follow_progress } --: is(running, results.Operation)
		local none = not_now(NO_CONNECTION)
		if texts.utf8_byte_count(address) > MOST then
			change(thing, given, new_key(), tell_progress, content, hear)
			return running
		end
		if is_old_wanted() then
			local function not_there() hear(none) end
			browser.fetch(address, { cache = "only-if-cached", mode = "same-origin", signal = signal })["then"](function(answer)
				heard_in(answer, content, function(heard, _) hear(heard or none) end, not_there)
			end, not_there)
			return running
		end
		local has_failed, go = false, function() end --: is(go, Function({}, {}))
		-- Reading can be asked for again. Whether the browser has to ask at all if it has it is in the answer's Cache-Control.
		local function failed()
			if signal.aborted then return hear({ discriminator = "stopped" }) end
			if has_failed then return hear(none) end
			has_failed = true
			browser.setTimeout(function() go() end, AGAIN_MS)
		end
		go = function()
			browser.fetch(address, { signal = signal, headers = headers() })["then"](function(answer)
				heard_in(answer, content, function(heard, call)
					if signal.aborted then return hear({ discriminator = "stopped" }) end
					if heard then return hear(heard) end
					if not call then return end
					local function leave() stop(call) end
					signal.listen.abort(leave, { once = true })
					told.wait_for(call, tell_progress, signal, function()
						signal.unlisten.abort(leave)
						-- The same question has its answer now.
						go()
					end)
				end, failed)
			end, failed)
		end
		go()
		return running
	end

	local function side_with(own_ask)
		--: is(own_ask, Function({ carried.CallRequest, Hear }, { results.Operation }))
		--: returns(carried.Endpoint)
		return { register_object = function() error("only the computer gives things out", 0) end, find_object = function() return nil end, create_item_path = function() return "" end, send_request = own_ask, subscribe_to_events = told.follow }
	end
	return { side = side_with(function(asked, hear) return ask(asked, hear, function(buffer) return bytes.text_of(browser.Uint8Array.new(buffer)) end) end), buffers = function()
		local all, count = {}, 0 --: is(all, Map(String, browsers.ArrayBuffer))
		return { side = side_with(function(asked, hear)
			return ask(asked, function(heard)
				hear(heard)
				if heard.discriminator == "done" then
					local name = heard.value
					if type(name) == "string" then all[name] = nil end
				else end
			end, function(buffer)
				count = count + 1
				local name = "content " .. count
				all[name] = buffer
				return name
			end)
		end), take = function(name) return all[name] end }
	end }
end

return M
