-- Models behind the kind of service that OpenAI began and that most programs with models on one's own computer have, too, such as llama.cpp, Ollama and vLLM:
-- https://platform.openai.com/docs/api-reference/chat and https://github.com/ggml-org/llama.cpp/tree/master/tools/server.
--
--   openai({ tools, reach, headers, silent_ms, base }) -> model.Models. base: what its paths begin with, "/v1". headers: with { "Authorization", "Bearer ..." } if it wants a key
--     silent_ms: how long it may think before the first word; on a slow computer that is minutes
local events = require("language_models.events")
local hash = require("web.hash")
local http = require("net.http")
local json = require("web.json")
local model = require("language_models.model")
local results = require("results")
local schema = require("net.json_schema")
local streams = require("net.streams")

--: local Json = json.Json
--: Options = { tools = http.HttpClientDependencies, reach = streams.Connector, headers = List(http.HeaderField), silent_ms = Number, base = String }

local ENDS = { stop = "finished", length = "too long", content_filter = "refused" }
--: is(ENDS, Map(String, OneOf("finished", "too long", "refused")))

local function object(fields)
	--: is(fields, schema.Fields)
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end

return function(options)
	--: is(options, Options)
	local how = { tools = options.tools, reach = options.reach, path = options.base .. "/chat/completions", headers = options.headers, silent_ms = options.silent_ms } --: is(how, events.Options)
	local function model_of(name)
		--: is(name, String)
		--: returns(model.Model)
		return { name = name, ask = function(question, told)
			local messages = {}
			--: is(messages, List(Json))
			if question.instructions ~= "" then messages[1] = object({ role = "system", content = question.instructions }) end
			for _, one in ipairs(question.messages) do
				local parts, texts = {}, {}
				--: is(parts, List(Json)); is(texts, List(String))
				for i, part in ipairs(one.parts) do
					if part.discriminator == "text" then
						parts[i] = object({ type = "text", text = part.text })
						texts[#texts + 1] = part.text
					else parts[i] = object({ type = "image_url", image_url = object({ url = ("data:%s;base64,%s"):format(part.content_type, hash.base64_from_bytes(part.content)) }) }) end
				end
				-- Not all of them know parts, so these are only for what needs them.
				messages[#messages + 1] = object({ role = one.by == "person" and "user" or "assistant", content = #texts == #parts and table.concat(texts, "\n") or { discriminator = "list", items = parts } })
			end
			return events.ask(how, { model = name, messages = { discriminator = "list", items = messages }, stream = true, max_tokens = question.most_tokens }, function(fields)
				if fields.error ~= nil then return { trouble = events.error_result_from_response(500, fields, {}) } end
				local choice = schema.fields_from_json((schema.items_from_json(fields.choices) or {})[1])
				local delta = choice and schema.fields_from_json(choice.delta)
				local reason = choice and schema.text_from_json(choice.finish_reason)
				return { text = delta and schema.text_from_json(delta.content), ending = reason and (ENDS[reason] or "finished") or nil }
			end, told)
		end }
	end
	return { list_models = function(told)
		return events.get_json(how, options.base .. "/models", function(result)
			if result.discriminator ~= "done" then return told(result) end
			local all = {}
			--: is(all, List(model.Model))
			for _, one in ipairs(schema.items_from_json(result.value.data) or {}) do
				local own = schema.fields_from_json(one)
				local name = own and schema.text_from_json(own.id)
				if name then all[#all + 1] = model_of(name) end
			end
			told(results.success(all))
		end)
	end }
end
