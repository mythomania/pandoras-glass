-- What is said between a process that keeps programs (persistent_processes.server) and those that use them (persistent_processes.client).
--
-- Both sides can be of different versions of the app: a process that keeps programs stays for as long as one of them runs, through any number of updates. So this is a protocol, and what
-- is in it stays:
--   - Only fields, kinds of answers and requests are added. A field that isn't known is ignored, one that is missing means what it did before there was one, and a request that isn't known
--     fails, by itself.
--   - What can't be done that way gets another number in FOLDER. The older process then stays beside the newer one until its programs have ended, and whoever wants to see both goes to both.
--
-- Each message is a line of JSON, an object, and after it a body of any bytes, all of it framed (object_store.length_prefixed_messages). The body is a message to or from the program, as it is, so it is neither
-- read nor written anew here.
--   Requests: id: a number that the asker hasn't used before. does:
--     "follow list", "stop": of: the id of what is followed
--     "start": program: an object with program_id, kind, note, path, words, directory, variables, framing, is_kept
--     "follow": program_id, after. "write": program_id, after, tag; the body. "shorten": program_id, numbers, is_loss, has_text; the body if has_text
--     "end": program_id, patience_ms. "remove": program_id
--   Answers: id: that of the request. is:
--     "failed", "not now": why. "done": number: of what was written, program: what was started, or is_full, last: after "shorten". "others wrote"
--     to "follow list": "list": programs: a list of objects with program_id, kind, note, directory, most_kept_bytes
--     to "follow": "message": number, from, by, at; the body. "up to now": last_by_us, lost, has_ended. "full": is_full, last: the number of the last message by then. "ended": exit_code, signal, why, said, was_asked. "lost track"
--   First, before any request, there is one answer without an id: { is = "hello" }
local json = require("web.json")
local messages = require("object_store.length_prefixed_messages")
local schema = require("net.json_schema")

local M = {}

--: local Fields = schema.Fields

M.FOLDER = "programs-1"

function M.framed(fields, body)
	--: is(fields, Fields)
	--: is(body, String)
	--: returns(String)
	-- Names and paths can have any bytes in them.
	return messages.encode_message(json.serialize_surrogateescape({ discriminator = "object", fields = fields }) .. "\n" .. body)
end

-- nil for what isn't one.
function M.read(message)
	--: is(message, String)
	--: returns(Optional(Fields), String)
	local stop = message:find("\n", 1, true)
	if not stop then return nil, "" end
	return schema.fields_from_json((json.parse_surrogateescape(message:sub(1, stop - 1)))), message:sub(stop + 1)
end

function M.texts(value)
	--: is(value, Optional(json.Json))
	--: returns(List(String))
	local all = {}
	--: is(all, List(String))
	for _, one in ipairs(schema.items_from_json(value) or {}) do all[#all + 1] = schema.text_from_json(one) end
	return all
end

return M
