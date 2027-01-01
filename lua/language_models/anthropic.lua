-- Anthropic's models, by its own interface (https://platform.claude.com/docs/en/api/messages). Anthropic hears each question, and it costs what
-- https://platform.claude.com/docs/en/about-claude/pricing says.
--
--   anthropic({ tools, reach, key, silent_ms, effort }) -> model.Models. reach: to api.anthropic.com. effort: how long it thinks before it answers, which costs, too: nil: as
--     each model does by itself; models before Claude Opus 4.5 know none
local events = require("language_models.events")
local hash = require("web.hash")
local http = require("net.http")
local json = require("web.json")
local model = require("language_models.model")
local results = require("results")
local schema = require("net.json_schema")
local streams = require("net.streams")

--: local Json = json.Json
--: Options = { tools = http.HttpClientDependencies, reach = streams.Connector, key = results.Confidential(String), silent_ms = Number, effort = Optional(OneOf("low", "medium", "high")) }

local VERSION = "2026-10-21"
-- One has to be said. More than an answer usually needs, as what it thinks counts, too.
local MOST_TOKENS = 64000
local ENDS = { end_turn = "finished", stop_sequence = "finished", max_tokens = "too long", model_context_window_exceeded = "too long", refusal = "refused" }
--: is(ENDS, Map(String, OneOf("finished", "too long", "refused")))
-- What is said of it in the middle of an answer has no status.
local STATUS = { rate_limit_error = 429, api_error = 500, timeout_error = 504, overloaded_error = 529 }
--: is(STATUS, Map(String, Number))

local function object(fields)
	--: is(fields, schema.Fields)
	--: returns(Json)
	return { discriminator = "object", fields = fields }
end

return function(options)
	--: is(options, Options)
	local how = { tools = options.tools, reach = options.reach, path = "/v1/messages", headers = { { "x-api-key", options.key }, { "anthropic-version", VERSION } }, silent_ms = options.silent_ms } --: is(how, events.Options)
	local function model_of(id, name, most)
		--: is(id, String)
		--: is(name, String)
		--: is(most, Number)
		--: returns(model.Model)
		return { name = name, ask = function(question, told)
			local messages = {}
			--: is(messages, List(Json))
			for i, one in ipairs(question.messages) do
				local parts = {}
				--: is(parts, List(Json))
				for k, part in ipairs(one.parts) do
					if part.discriminator == "text" then parts[k] = object({ type = "text", text = part.text })
					else parts[k] = object({ type = "image", source = object({ type = "base64", media_type = part.content_type, data = hash.base64_from_bytes(part.content) }) }) end
				end
				messages[i] = object({ role = one.by == "person" and "user" or "assistant", content = { discriminator = "list", items = parts } })
			end
			return events.ask(how, { model = id, max_tokens = question.most_tokens or math.min(most, MOST_TOKENS), stream = true, system = question.instructions ~= "" and question.instructions or nil, messages = { discriminator = "list", items = messages },
				output_config = options.effort and object({ effort = options.effort }) or nil }, function(fields)
				if fields.type == "error" then
					local problem = schema.fields_from_json(fields.error)
					return { trouble = events.error_result_from_response(STATUS[problem and schema.text_from_json(problem.type) or ""] or 400, fields, {}) }
				end
				local delta = schema.fields_from_json(fields.delta)
				if fields.type == "content_block_delta" then return { text = delta and delta.type == "text_delta" and schema.text_from_json(delta.text) or nil } end
				local reason = fields.type == "message_delta" and delta and schema.text_from_json(delta.stop_reason)
				return { ending = reason and (ENDS[reason] or "finished") or nil }
			end, told)
		end }
	end
	return { list_models = function(told)
		local steps, all = results.create_operation_sequence(), {}
		--: is(all, List(model.Model))
		local function go(after)
			--: is(after, String)
			--: returns()
			steps.set_current_operation(events.get_json(how, "/v1/models?limit=100" .. after, function(result)
				if result.discriminator ~= "done" then return told(result) end
				for _, one in ipairs(schema.items_from_json(result.value.data) or {}) do
					local own = schema.fields_from_json(one)
					local id = own and schema.text_from_json(own.id)
					if own and id then all[#all + 1] = model_of(id, schema.text_from_json(own.display_name) or id, schema.number_from_json(own.max_tokens) or 4096) end
				end
				local last = schema.text_from_json(result.value.last_id)
				if result.value.has_more == true and last then go("&after_id=" .. http.percent_encode(last)) else told(results.success(all)) end
			end))
		end
		go("")
		return steps.operation
	end }
end
