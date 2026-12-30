-- What `ssh` asks the person through SSH_ASKPASS, as a question for a window. The texts that are recognized are OpenSSH's own (sshconnect.c, sshconnect2.c, readpass.c); what isn't
-- recognized is shown as it is, as the machine itself can ask anything (keyboard-interactive, RFC 4256).
--
--   ssh_questions.read(kind, text, host, times) -> a Question. kind: "text": something is typed; "confirm": yes or no; "none": only to be read (SSH_ASKPASS_PROMPT)
--     host: what the person called the machine. times: how often the same text was asked for this login before
--   Question: title, about, yes: what the button says that goes on. field: the label of what is typed, or nil. is_hidden: what is typed isn't shown
--     answer(typed) -> what `ssh` is told
local M = {}

--: SshPrompt = { title = String, description = String, confirm_button_label = String, input_label = Optional(String), is_hidden = Boolean, response_from_input = Function({ String }, { String }) }

local function keep_input(input)
	--: is(input, String)
	--: returns(String)
	return input
end
local function answer_yes()
	--: returns(String)
	return "yes"
end
local function answer_nothing()
	--: returns(String)
	return ""
end

function M.prompt_from_ssh(prompt_type, prompt_text, host, previous_prompt_count)
	--: is(prompt_type, String); is(prompt_text, String); is(host, String); is(previous_prompt_count, Number)
	--: returns(SshPrompt)
	local trimmed_text = prompt_text:match("^%s*(.-)%s*$") or ""
	if prompt_type == "confirm" then
		local prompt = { title = "“" .. host .. "” needs your confirmation", description = trimmed_text, confirm_button_label = "Continue", input_label = nil, is_hidden = false, response_from_input = answer_nothing } --: is(prompt, SshPrompt)
		return prompt
	end
	if prompt_type == "none" then
		local prompt = { title = "Connecting to “" .. host .. "”", description = trimmed_text, confirm_button_label = "OK", input_label = nil, is_hidden = false, response_from_input = answer_nothing } --: is(prompt, SshPrompt)
		return prompt
	end
	if prompt_text:find("^The authenticity of host ") then
		local key_type, fingerprint = prompt_text:match("\n(%S+) key fingerprint is:? (%S+)\n")
		if fingerprint then fingerprint = fingerprint:gsub("%.$", "") end
		local additional_information = prompt_text:match("\n(This host key is known by the following other names/addresses:\n.-)\nAre you sure") or prompt_text:find("Matching host key fingerprint found in DNS", 1, true) and "The same fingerprint is published in DNS." or ""
		local prompt = { title = "Connect to “" .. host .. "” for the first time?", description = "Its identity isn't known yet. Key fingerprint:\n\n" .. (key_type and fingerprint and key_type .. " " .. fingerprint or trimmed_text) .. (additional_information ~= "" and "\n\n" .. additional_information or ""), confirm_button_label = "Connect", input_label = nil, is_hidden = false, response_from_input = answer_yes } --: is(prompt, SshPrompt)
		return prompt
	end
	local is_retry = previous_prompt_count > 0
	local login = prompt_text:match("^(.-)'s password: $")
	if login then
		local prompt = { title = "Enter the password for “" .. login .. "”", description = is_retry and "That password was incorrect." or "", confirm_button_label = "Connect", input_label = "Password", is_hidden = true, response_from_input = keep_input } --: is(prompt, SshPrompt)
		return prompt
	end
	local key_path = prompt_text:match("^Enter passphrase for key '(.*)': $") or prompt_text:match("^Bad passphrase, try again for (.*): $")
	if key_path then
		local prompt = { title = "Enter the passphrase for the key “" .. (key_path:match("[^/]+$") or key_path) .. "”", description = ((is_retry or prompt_text:find("^Bad")) and "That passphrase was incorrect.\n" or "") .. key_path, confirm_button_label = "Unlock", input_label = "Passphrase", is_hidden = true, response_from_input = keep_input } --: is(prompt, SshPrompt)
		return prompt
	end
	-- Whether what is typed may be seen isn't said to an askpass program, so it's hidden.
	local prompt = { title = "“" .. host .. "” asks", description = trimmed_text, confirm_button_label = "Continue", input_label = "Answer", is_hidden = true, response_from_input = keep_input } --: is(prompt, SshPrompt)
	return prompt
end

return M
