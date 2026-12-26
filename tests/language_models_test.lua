-- Asking language models. llama.cpp's server really runs, with a tiny model. OpenAI's and Anthropic's services are stand-ins on this machine, made from what their
-- documentation says, and weren't tried for real.
local json = require("web.json")
local language_models = require("language_models.model")
local made_up_site = require("made_up_site")
local neighbors = require("neighbors")
local support = ...
local eq = support.eq

local STREAM = { ["Content-Type"] = "text/event-stream" }
local function said(by, text) return { by = by, parts = { { is = "text", text = text } } } end
local function question(text) return { instructions = "Be brief.", messages = { said("person", text) } } end
local function fields(value) return value.fields end
local function answer_json(status, text) return status, { ["Content-Type"] = "application/json" }, text end

-- Both stand-ins do the same by what they are asked: "hello": they say "Hello, you."; "long": too long; "bad": refused; "busy": not now; "breaks off": in the middle; "slow": never done
local IMPLS, CHECKS, STANDS_IN = {}, {}, {}
function IMPLS.openai(world)
	local site
	site = made_up_site(world, function(request)
		if request.headers.authorization ~= "Bearer key" then return answer_json(401, '{"error":{"message":"Incorrect API key","type":"invalid_request_error"}}') end
		if request.target == "/v1/models" then return answer_json(200, '{"object":"list","data":[{"id":"small","object":"model"},{"id":"big","object":"model"}]}') end
		local asked = fields(json.read(request.body))
		eq(asked.model, "small")
		local messages = asked.messages.items
		local last = fields(messages[#messages]).content
		if type(last) == "table" then last = fields(last.items[1]).text end
		if last == "busy" then return answer_json(429, '{"error":{"message":"Rate limit reached"}}') end
		local function part(text) return 'data: {"choices":[{"index":0,"delta":{"content":"' .. text .. '"},"finish_reason":null}]}\n\n' end
		local start, whole = 'data: {"choices":[{"index":0,"delta":{"role":"assistant","content":null},"finish_reason":null}]}\n\n', part("Hello, ") .. part("you.")
		if last == "breaks off" then return 200, STREAM, start .. part("Hello, ") .. ("x"):rep(500), { cut_after = #start + #part("Hello, ") } end
		if last == "slow" then return 200, STREAM, start .. part("Hello, ") .. (": wait\n"):rep(1e5), { per_ms = 0.5 } end
		return 200, STREAM, start .. whole .. ('data: {"choices":[{"index":0,"delta":{},"finish_reason":"%s"}]}\n\ndata: [DONE]\n\n'):format(last == "long" and "length" or last == "bad" and "content_filter" or "stop")
	end)
	STANDS_IN[world] = site
	return { models = require("language_models.openai")({ tools = world.tools, reach = world.to(site.port), headers = { { "Authorization", "Bearer key" } }, silent_ms = 5000, base = "/v1" }), name = "small" }
end
function IMPLS.anthropic(world)
	local site
	site = made_up_site(world, function(request)
		eq(request.headers["anthropic-version"], "2026-10-21")
		if request.headers["x-api-key"] ~= "key" then return answer_json(401, '{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}') end
		if request.target:find("^/v1/models") then
			if request.target:find("after_id=claude-small", 1, true) then return answer_json(200, '{"data":[{"type":"model","id":"claude-big","display_name":"Claude Big","max_tokens":128000}],"has_more":false,"last_id":"claude-big"}') end
			return answer_json(200, '{"data":[{"type":"model","id":"claude-small","display_name":"Claude Small","max_tokens":8000}],"has_more":true,"last_id":"claude-small"}')
		end
		local asked = fields(json.read(request.body))
		eq(asked.model, "claude-small")
		assert(asked.max_tokens <= 8000 and asked.stream == true)
		local messages = asked.messages.items
		local last = fields(fields(messages[#messages]).content.items[1]).text
		if last == "busy" then return answer_json(529, '{"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}') end
		local function event(name, more) return ('event: %s\ndata: {"type":"%s"%s}\n\n'):format(name, name, more) end
		local function part(text) return event("content_block_delta", ',"index":1,"delta":{"type":"text_delta","text":"' .. text .. '"}') end
		local start = event("message_start", ',"message":{"id":"msg_1","type":"message","role":"assistant","content":[],"stop_reason":null}') .. event("content_block_start", ',"index":0,"content_block":{"type":"thinking","thinking":""}')
			.. event("content_block_delta", ',"index":0,"delta":{"type":"signature_delta","signature":"abc"}') .. event("content_block_stop", ',"index":0') .. event("ping", "") .. event("content_block_start", ',"index":1,"content_block":{"type":"text","text":""}')
		if last == "breaks off" then return 200, STREAM, start .. part("Hello, ") .. event("error", ',"error":{"type":"overloaded_error","message":"Overloaded"}') end
		if last == "slow" then return 200, STREAM, start .. part("Hello, ") .. event("ping", ""):rep(1e4), { per_ms = 0.5 } end
		return 200, STREAM, start .. part("Hello, ") .. part("you.") .. event("content_block_stop", ',"index":1') .. event("message_delta", (',"delta":{"stop_reason":"%s"},"usage":{"output_tokens":12}'):format(last == "long" and "max_tokens" or last == "bad" and "refusal" or "end_turn")) .. event("message_stop", "")
	end)
	STANDS_IN[world] = site
	return { models = require("language_models.anthropic")({ tools = world.tools, reach = world.to(site.port), key = "key", silent_ms = 5000 }), name = "Claude Small" }
end

local function the_model(world, models, name)
	for _, one in ipairs(world.value(models.list_models)) do if one.name == name then return one end end
	error("there is no " .. name)
end
local function whole(world, model, asked) return world.ask(function(told) return language_models.whole(function(own) return model.ask(asked, own) end, told) end) end

function CHECKS.what_can_be_asked(world, own)
	eq(#world.value(own.models.list_models), 2)
	eq(the_model(world, own.models, own.name).name, own.name)
end
function CHECKS.an_answer(world, own)
	local model = the_model(world, own.models, own.name)
	local answer = whole(world, model, question("hello"))
	eq(answer.is, "done")
	eq(answer.value.text, "Hello, you.")
	eq(answer.value.why, "finished")
	eq(whole(world, model, question("long")).value.why, "too long")
	eq(whole(world, model, question("bad")).value.why, "refused")
end
function CHECKS.what_was_said_before_and_a_picture(world, own)
	local model = the_model(world, own.models, own.name)
	local asked = { instructions = "", most_tokens = 50, messages = { said("person", "What's this?"), said("model", "A cat."), { by = "person", parts = { { is = "text", text = "hello" }, { is = "picture", content_type = "image/png", content = "\137PNG" } } } } }
	eq(whole(world, model, asked).value.text, "Hello, you.")
	local all = STANDS_IN[world].asked
	local body = all[#all].body
	assert(body:find("iVBORw==", 1, true), body)
	assert(body:find('"assistant"', 1, true) and body:find('"max_tokens":50', 1, true), body)
	assert(not body:find('"system"', 1, true), body)
end
function CHECKS.troubles_of_the_service(world, own)
	local model = the_model(world, own.models, own.name)
	eq(whole(world, model, question("busy")).is, "not now")
	-- What came before it broke off was told, and the end isn't pretended.
	local first = world.ask(function(told) return model.ask(question("breaks off"), told) end)
	eq(first.is, "done")
	eq(first.value.items[1].text, "Hello, ")
	eq(world.ask(assert(first.value.list_more)).is, "not now")
end
function CHECKS.stopping_an_answer(world, own)
	local model = the_model(world, own.models, own.name)
	local first = world.value(function(told) return model.ask(question("slow"), told) end)
	eq(first.items[1].text, "Hello, ")
	local result
	first.list_more(function(own) result = own end).stop()
	eq(result, nil)
	world.run(function() return result end, "stopping")
	eq(result.is, "stopped")
end

local REAL, STORY = {}, {}
function REAL.llama_cpp(world)
	local server, port = world.need("llama-server", "LLAMA_SERVER"), world.port()
	local file = support.program("LLAMA_MODEL", "stories260K.gguf") or support.skip("there is no stories260K.gguf (LLAMA_MODEL)")
	world.serve(server, { "--model", file, "--alias", "stories", "--host", "127.0.0.1", "--port", tostring(port), "--threads", "2", "--ctx-size", "512", "--gpu-layers", "0", "--offline" }, {}, port)
	local models = require("language_models.openai")({ tools = world.tools, reach = world.to(port), headers = {}, silent_ms = 30000, base = "/v1" })
	-- It answers "not now" while it reads the model.
	local result
	repeat result = world.ask(models.list_models) until result.is ~= "not now"
	eq(result.is, "done")
	eq(#result.value, 1)
	eq(result.value[1].name, "stories")
	return result.value[1]
end
function STORY.a_story(world, model)
	local asked = { instructions = "", most_tokens = 30, messages = { said("person", "Once upon a time") } }
	local answer = whole(world, model, asked)
	eq(answer.is, "done")
	assert(#answer.value.text > 20, answer.value.text)
	eq(answer.value.why, "too long")
	-- As it comes, in parts, and stopped in the middle.
	asked.most_tokens = 400
	local first = world.value(function(told) return model.ask(asked, told) end)
	eq(first.items[1].is, "text")
	-- This model sees nothing. The server says 500 to that, as if it were its own trouble, so it's "not now" here.
	asked.messages[1].parts[2] = { is = "picture", content_type = "image/png", content = "\137PNG" }
	assert(whole(world, model, asked).is ~= "done")
end

neighbors.add_watched(IMPLS, "anthropic", require("language_models.model_watched").Models, "models")
local tests = neighbors.each(support, IMPLS, CHECKS)
for name, test in pairs(neighbors.each(support, REAL, STORY)) do tests[name] = test end
return tests
