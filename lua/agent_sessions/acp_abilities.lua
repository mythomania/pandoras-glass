-- How a program that speaks the Agent Client Protocol, version 1 (https://agentclientprotocol.com/protocol/v1/initialization), and this one tell each other what they can.
--
--   acp_abilities.introduction(client_version) -> the params of "initialize". It says only what is there: no files, terminals or sign-ins through this program
--   acp_abilities.of_answer(value) -> AcpAbilities, or nil, and why not
--     has_load: it goes on with a saved session, and says all of it once more. has_resume: it goes on without that. has_listing: it tells which there are
--   acp_abilities.why_failed(failure, abilities) -> for people
local json = require("web.json")
local rpc = require("net.rpc")
local schema = require("net.schema")

local M = {}

--: local Fields = schema.Fields
--: AcpAbilities = { has_load = Boolean, has_resume = Boolean, has_listing = Boolean, sign_ins = List(String) }

local fields_of, items_of, text_of = schema.fields, schema.items, schema.text
local VERSION, NEEDS_SIGN_IN = 1, -32000
local NONE = {} --: is(NONE, Fields)

local function object(fields)
	--: is(fields, Fields)
	return { is = "object", fields = fields }
end
--: is_function(object, { Fields }, { json.Json })

function M.introduction(client_version)
	--: is(client_version, String)
	return { protocolVersion = VERSION, clientInfo = object({ name = "everything", version = client_version }), clientCapabilities = object({
		fs = object({ readTextFile = false, writeTextFile = false }), terminal = false,
		session = object({ notices = object({}), compaction = object({}) }), elicitation = object({ form = object({}) }),
	}) }
end
--: is_function(M.introduction, { String }, { Fields })

function M.of_answer(value)
	--: is(value, Optional(json.Json))
	local given = fields_of(value) or NONE
	if given.protocolVersion ~= VERSION then return nil, "it speaks version " .. json.write(given.protocolVersion or "unknown") .. " of the Agent Client Protocol, and only version 1 is known here" end
	local can, sign_ins = fields_of(given.agentCapabilities) or NONE, {}
	--: is(sign_ins, List(String))
	local of_sessions = fields_of(can.sessionCapabilities) or NONE
	for _, one in ipairs(items_of(given.authMethods) or {}) do
		local own = fields_of(one) or NONE
		local about = text_of(own.description)
		sign_ins[#sign_ins + 1] = (text_of(own.name) or text_of(own.id) or "?") .. (about and " (" .. about .. ")" or "")
	end
	return { has_load = can.loadSession == true, has_resume = fields_of(of_sessions.resume) ~= nil, has_listing = fields_of(of_sessions.list) ~= nil, sign_ins = sign_ins }, nil
end
--: is_function(M.of_answer, { Optional(json.Json) }, { Optional(AcpAbilities), Optional(String) })

function M.why_failed(failure, abilities)
	--: is(failure, rpc.Failure); is(abilities, Optional(AcpAbilities))
	if failure.code ~= NEEDS_SIGN_IN then return failure.message end
	local ways = abilities and table.concat(abilities.sign_ins, ", ") or ""
	return "somebody has to sign in with the agent's own program first" .. (ways ~= "" and ": " .. ways or "") .. ". It says: " .. failure.message
end
--: is_function(M.why_failed, { rpc.Failure, Optional(AcpAbilities) }, { String })

return M
