-- How a program that speaks the Agent Client Protocol, version 1 (https://agentclientprotocol.com/protocol/v1/initialization), and this one tell each other what they can.
--
--   acp_abilities.introduction(client_version) -> the params of "initialize". It says only what is there: no files, terminals or sign-ins through this program
--   acp_abilities.of_answer(value) -> AcpAbilities, or nil, and why not
--     has_load: it goes on with a saved session, and says all of it once more. has_resume: it goes on without that. has_listing: it tells which there are
--   acp_abilities.why_failed(failure, abilities) -> for people
local json = require("web.json")
local rpc = require("net.json_rpc_peer")
local schema = require("net.json_schema")

local M = {}

--: local Fields = schema.Fields
--: AcpAbilities = { has_load = Boolean, has_resume = Boolean, has_listing = Boolean, sign_ins = List(String) }

local fields_of, items_of, text_of = schema.fields_from_json, schema.items_from_json, schema.text_from_json
local VERSION, NEEDS_SIGN_IN = 1, -32000
local NONE = {} --: is(NONE, Fields)

local function object(fields)
	--: is(fields, Fields)
	--: returns(json.Json)
	return { discriminator = "object", fields = fields }
end

function M.introduction(client_version)
	--: is(client_version, String)
	--: returns(Fields)
	return { protocolVersion = VERSION, clientInfo = object({ name = "pdog", version = client_version }), clientCapabilities = object({
		fs = object({ readTextFile = false, writeTextFile = false }), terminal = false,
		session = object({ notices = object({}), compaction = object({}) }), elicitation = object({ form = object({}) }),
	}) }
end

function M.of_answer(value)
	--: is(value, Optional(json.Json))
	--: returns(Optional(AcpAbilities), Optional(String))
	local given = fields_of(value) or NONE
	if given.protocolVersion ~= VERSION then return nil, "it speaks version " .. json.serialize(given.protocolVersion or "unknown") .. " of the Agent Client Protocol, and only version 1 is known here" end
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

function M.why_failed(failure, abilities)
	--: is(failure, rpc.ErrorObject); is(abilities, Optional(AcpAbilities))
	--: returns(String)
	if failure.code ~= NEEDS_SIGN_IN then return failure.message end
	local ways = abilities and table.concat(abilities.sign_ins, ", ") or ""
	return "somebody has to sign in with the agent's own program first" .. (ways ~= "" and ": " .. ways or "") .. ". It says: " .. failure.message
end

return M
