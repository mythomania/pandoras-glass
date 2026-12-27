-- A SillyTavern chat (chat_logs.sillytavern) as Markdown, a piece after the other, for who can't read it itself. A chat can have hundreds of megabytes, so only what a piece needs is read.
--
--   chat_pieces.read(file, from, told): from: where the piece begins, as `next` of the piece before said it; nil: the first messages
--     Piece: markdown: as documents.chat_markdown reads it. next: where the following one begins; nil: it was the last
local chats = require("chat_logs.sillytavern")
local files = require("files.file")
local results = require("results")

local M = {}

--: Piece = { markdown = String, next = Optional(String) }

-- Bytes. A piece ends with the line that fills it to BYTES or MESSAGES. LONGEST: a line with more, which is a single message, isn't shown.
local BYTES, MESSAGES, LONGEST = 256 * 1024, 100, 4 * 2 ^ 20

function M.read(file, from, told)
	--: is(file, files.File); is(from, Optional(String)); is(told, results.Told(Piece))
	local steps = results.steps()
	local start = from and tonumber(from) or nil
	if from and not start then
		told(results.failed("Unknown position in the chat."))
		return steps.running
	end
	-- hear(line, the byte after it), with the line without its end.
	local function first_line(count, hear)
		--: is(count, Number); is(hear, Function({ String, Number }, {}))
		steps.now(file.read_part({ from_byte = 0, count_bytes = count }, function(got)
			if got.is ~= "done" then return told(got) end
			local stop = got.value:find("\n", 1, true)
			if stop then return hear(got.value:sub(1, stop - 1), stop) end
			if #got.value < count then return hear(got.value, #got.value) end
			if count >= LONGEST then return told(results.failed("The first line of the chat is too long.")) end
			first_line(count * 4, hear)
		end))
	end
	--: is_function(first_line, { Number, Function({ String, Number }, {}) }, {})
	-- Goes on after a message that is too long to be shown.
	local function skip(front, at)
		--: is(front, String); is(at, Number)
		steps.now(file.read_part({ from_byte = at, count_bytes = LONGEST }, function(got)
			if got.is ~= "done" then return told(got) end
			local stop = got.value:find("\n", 1, true)
			if not stop and #got.value == LONGEST then return skip(front, at + LONGEST) end
			local markdown = front .. ("*A message larger than %d MiB isn't shown.*\n"):format(LONGEST / 2 ^ 20)
			local piece = { markdown = markdown, next = stop and ("%d"):format(at + stop) or nil } --: is(piece, Piece)
			told(results.done(piece))
		end))
	end
	--: is_function(skip, { String, Number }, {})
	local function piece(front, at, count)
		--: is(front, String); is(at, Number); is(count, Number)
		steps.now(file.read_part({ from_byte = at, count_bytes = count }, function(got)
			if got.is ~= "done" then return told(got) end
			local part, all, done, is_end = got.value, {}, 0, #got.value < count --: is(all, List(chats.Message))
			while done < #part and #all < MESSAGES do
				local stop = part:find("\n", done + 1, true)
				if not stop and not is_end then break end
				local line = part:sub(done + 1, (stop or #part + 1) - 1)
				done = stop or #part
				if line:find("%S") then
					all[#all + 1] = chats.message(line) or { name = "Unreadable line", is_user = false, is_system = true, sent = nil, text = "", swipes = {}, chosen = nil }
				end
			end
			if done == 0 and #part > 0 then
				if count >= LONGEST then return skip(front, at) end
				return piece(front, at, count * 4)
			end
			local is_last = is_end and done >= #part
			local said = #all > 0 and chats.markdown(all) or is_last and not from and "*No messages.*" or ""
			local made = { markdown = front .. said .. "\n", next = not is_last and ("%d"):format(at + done) or nil } --: is(made, Piece)
			told(results.done(made))
		end))
	end
	--: is_function(piece, { String, Number, Number }, {})
	first_line(64 * 1024, function(line, after)
		local unknown = { user = "You", character = "", created = nil } --: is(unknown, chats.Header)
		local header = chats.header(line) or unknown
		piece(chats.front(header) .. "\n\n", start or after, BYTES)
	end)
	return steps.running
end
--: is_function(M.read, { files.File, Optional(String), results.Told(Piece) }, { results.Running })

return M
