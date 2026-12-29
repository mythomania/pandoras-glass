-- JSON-RPC 2.0 with a kept program (kept_programs.talking), as one of perhaps several clients: what the others ask and answer is heard, too.
--
--   rpc_talking.new(tools, random, program, uses) -> an RpcTalk
--   RpcUses, all by the order of the messages, those from before first:
--     said_request(request), said_note(name, params, message): by a client, whichever
--     heard_answer(request, value, failure, message): value: nil if it failed
--     heard_note(name, params, message). heard_question(question): asked by the program. question_answered(key, message): by a client
--     heard_broken(message): it isn't JSON-RPC
--     next_due, heard_those_before, waits_in_vain, has_ended: as talking's TalkUses have them. next_due gives a message made by one of these:
--   rpc_talking.request(number, name, params), note(name, params), reply(key, result), refusal(key, code, why)
--   RpcTalk: ask_program(make, told, answered): make(): the name and the params, or nil, and why not. told: it was written. answered(value, failure): not called if the program ends before
--     answer_question(key, make, told): make(): the result, or nil and why not. Fails if the question isn't open any more
--     is_question_open(key). program_talk: the ProgramTalk below it
local json = require("web.json")
local kept_programs = require("kept_programs.kept_program")
local results = require("results")
local rpc = require("net.rpc")
local schema = require("net.schema")
local talking = require("kept_programs.talking")

local M = {}

--: local Json = json.Json
--: local Fields = schema.Fields
--: local KeptMessage = kept_programs.KeptMessage
--: SaidRequest = { request_id = Number, request_name = String, request_params = Fields, request_message = KeptMessage }
-- question_key: its id as JSON, as it can be a text or a number.
--: HeardQuestion = { question_key = String, question_name = String, question_params = Fields, question_message = KeptMessage }
--: RpcUses = { said_request = Function({ SaidRequest }, {}), said_note = Function({ String, Fields, KeptMessage }, {}), heard_answer = Function({ SaidRequest, Optional(Json), Optional(rpc.Failure), KeptMessage }, {}), heard_note = Function({ String, Fields, KeptMessage }, {}), heard_question = Function({ HeardQuestion }, {}), question_answered = Function({ String, KeptMessage }, {}), heard_broken = Function({ KeptMessage }, {}), next_due = Function({ Number }, { Optional(String) }), heard_those_before = Function({ Number, Boolean }, {}), waits_in_vain = Function({}, {}), has_ended = Function({ Optional(kept_programs.ProgramEnded) }, {}) }
--: extends(RpcUses, talking.TalkBasics)
--: HeardAnswer = Function({ Optional(Json), Optional(rpc.Failure) }, {})
--: RpcTalk = { ask_program = Function({ Function({}, { Optional(String), Fields, String }), results.Told(results.Nothing), HeardAnswer }, {}), answer_question = Function({ String, Function({}, { Optional(Json), String }), results.Told(results.Nothing) }, {}), is_question_open = Function({ String }, { Boolean }), program_talk = talking.ProgramTalk }
--: AskedHere = { asked_text = String, answer_to = HeardAnswer }

local DEEPEST = 256
local NULL = { is = "null" } --: is(NULL, Json)
local fields_of, text_of, number_of = schema.fields, schema.text, schema.number

local function written(fields)
	--: is(fields, Fields)
	fields.jsonrpc = "2.0"
	return json.write({ is = "object", fields = fields })
end
--: is_function(written, { Fields }, { String })

function M.request(number, name, params)
	--: is(params, Fields)
	return written({ id = number, method = name, params = { is = "object", fields = params } })
end
--: is_function(M.request, { Number, String, Fields }, { String })
function M.note(name, params)
	--: is(params, Fields)
	return written({ method = name, params = { is = "object", fields = params } })
end
--: is_function(M.note, { String, Fields }, { String })
function M.reply(key, result) return written({ id = json.read(key) or NULL, result = result }) end
--: is_function(M.reply, { String, Json }, { String })
function M.refusal(key, code, why)
	--: is(code, Number); is(why, String)
	local failure = { is = "object", fields = { code = code, message = why } } --: is(failure, Json)
	return written({ id = json.read(key) or NULL, error = failure })
end
--: is_function(M.refusal, { String, Number, String }, { String })

function M.new(tools, random, program, uses)
	--: is(tools, results.Tools); is(random, Function({ Number }, { String })); is(program, kept_programs.KeptProgram); is(uses, RpcUses)
	local said, questions, here = {}, {}, {}
	--: is(said, Map(Number, SaidRequest)); is(questions, Set(String)); is(here, Map(Number, AskedHere))

	local function heard_message(message)
		--: is(message, KeptMessage)
		local fields = fields_of((json.read(message.message_text, DEEPEST)))
		if not fields then return uses.heard_broken(message) end
		local name, id, params = text_of(fields.method), fields.id, fields_of(fields.params) or {}
		local is_ours = message.written_by == "us"
		if name and id == nil then return (is_ours and uses.said_note or uses.heard_note)(name, params, message) end
		if name and is_ours then
			local number = number_of(id) or 0
			local request = { request_id = number, request_name = name, request_params = params, request_message = message } --: is(request, SaidRequest)
			said[number] = request
			-- Another client got the number that this one had made its request for.
			local own = here[number]
			if own and own.asked_text ~= message.message_text then here[number] = nil end
			return uses.said_request(request)
		end
		if id == nil then return uses.heard_broken(message) end
		local key = json.write(id)
		if name then
			questions[key] = true
			return uses.heard_question({ question_key = key, question_name = name, question_params = params, question_message = message })
		end
		if is_ours then
			questions[key] = nil
			return uses.question_answered(key, message)
		end
		local number = number_of(id) or 0
		local request, own = said[number], here[number]
		said[number], here[number] = nil, nil
		if not request then return end
		local value, trouble, failure = fields.result, fields_of(fields.error), nil --: is(failure, Optional(rpc.Failure))
		if trouble then failure = { code = number_of(trouble.code) or 0, message = text_of(trouble.message) or "", data = trouble.data or NULL } end
		if value == nil and not trouble then value = NULL end
		uses.heard_answer(request, value, failure, message)
		if own then own.answer_to(value, failure) end
	end
	--: is_function(heard_message, { KeptMessage }, {})

	local talk = talking.new(tools, random, program, { heard_message = heard_message, next_due = uses.next_due, heard_those_before = uses.heard_those_before, waits_in_vain = uses.waits_in_vain, has_ended = uses.has_ended })
	local own = { program_talk = talk, is_question_open = function(key) return questions[key] == true end, ask_program = function(make, told, answered)
		talk.say_message(function(number)
			local name, params, why = make()
			if not name then return nil, why end
			local text = M.request(number, name, params)
			here[number] = { asked_text = text, answer_to = answered }
			return text, nil
		end, told)
	end, answer_question = function(key, make, told)
		talk.say_message(function()
			if not questions[key] then return nil, "it isn't open any more" end
			local result, why = make()
			if result == nil then return nil, why end
			return M.reply(key, result), nil
		end, told)
	end } --: is(own, RpcTalk)
	return own
end
--: is_function(M.new, { results.Tools, Function({ Number }, { String }), kept_programs.KeptProgram, RpcUses }, { RpcTalk })

return M
