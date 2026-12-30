-- What `ssh` asks the person through SSH_ASKPASS, as a question for a window. The texts that are recognized are OpenSSH's own (sshconnect.c, sshconnect2.c, readpass.c); what isn't
-- recognized is shown as it is, as the machine itself can ask anything (keyboard-interactive, RFC 4256).
--
--   ssh_questions.read(kind, text, host, times) -> a Question. kind: "text": something is typed; "confirm": yes or no; "none": only to be read (SSH_ASKPASS_PROMPT)
--     host: what the person called the machine. times: how often the same text was asked for this login before
--   Question: title, about, yes: what the button says that goes on. field: the label of what is typed, or nil. is_hidden: what is typed isn't shown
--     answer(typed) -> what `ssh` is told
local M = {}

--: Question = { title = String, description = String, yes = String, field = Optional(String), is_hidden = Boolean, response_from_input = Function({ String }, { String }) }

local function typed(text)
	--: is(text, String)
	--: returns(String)
	return text
end
local function yes()
	--: returns(String)
	return "yes"
end
local function nothing()
	--: returns(String)
	return ""
end

function M.read(kind, text, host, times)
	--: is(kind, String); is(text, String); is(host, String); is(times, Number)
	--: returns(Question)
	local shown = text:match("^%s*(.-)%s*$") or ""
	if kind == "confirm" then
		local own = { title = "“" .. host .. "” needs your confirmation", description = shown, yes = "Continue", field = nil, is_hidden = false, response_from_input = nothing } --: is(own, Question)
		return own
	end
	if kind == "none" then
		local own = { title = "Connecting to “" .. host .. "”", description = shown, yes = "OK", field = nil, is_hidden = false, response_from_input = nothing } --: is(own, Question)
		return own
	end
	if text:find("^The authenticity of host ") then
		local type_, fingerprint = text:match("\n(%S+) key fingerprint is:? (%S+)\n")
		if fingerprint then fingerprint = fingerprint:gsub("%.$", "") end
		local other = text:match("\n(This host key is known by the following other names/addresses:\n.-)\nAre you sure") or text:find("Matching host key fingerprint found in DNS", 1, true) and "The same fingerprint is published in DNS." or ""
		local own = { title = "Connect to “" .. host .. "” for the first time?", description = "Its identity isn't known yet. Key fingerprint:\n\n" .. (type_ and fingerprint and type_ .. " " .. fingerprint or shown) .. (other ~= "" and "\n\n" .. other or ""), yes = "Connect", field = nil, is_hidden = false, response_from_input = yes } --: is(own, Question)
		return own
	end
	local again = times > 0
	local who = text:match("^(.-)'s password: $")
	if who then
		local own = { title = "Enter the password for “" .. who .. "”", description = again and "That password was incorrect." or "", yes = "Connect", field = "Password", is_hidden = true, response_from_input = typed } --: is(own, Question)
		return own
	end
	local key = text:match("^Enter passphrase for key '(.*)': $") or text:match("^Bad passphrase, try again for (.*): $")
	if key then
		local own = { title = "Enter the passphrase for the key “" .. (key:match("[^/]+$") or key) .. "”", description = ((again or text:find("^Bad")) and "That passphrase was incorrect.\n" or "") .. key, yes = "Unlock", field = "Passphrase", is_hidden = true, response_from_input = typed } --: is(own, Question)
		return own
	end
	-- Whether what is typed may be seen isn't said to an askpass program, so it's hidden.
	local own = { title = "“" .. host .. "” asks", description = shown, yes = "Continue", field = "Answer", is_hidden = true, response_from_input = typed } --: is(own, Question)
	return own
end

return M
