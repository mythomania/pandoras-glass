-- Converts the prompts that `ssh` sends to an SSH_ASKPASS program into prompts for a window. Recognizes the texts of OpenSSH (sshconnect.c,
-- sshconnect2.c, readpass.c). Other texts are shown unchanged, because servers can send any prompt (keyboard-interactive, RFC 4256).
local M = {}

-- input_label: nil if no input is needed.
-- is_hidden: Whether the input must be masked.
-- response_from_input(input): Returns the text to send to `ssh`.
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

-- prompt_type: The value of SSH_ASKPASS_PROMPT: "confirm" for yes or no, "none" for a message without a response, or "text" for input.
-- host: The machine as the user entered it.
-- previous_prompt_count: How often `ssh` has already sent the same text during this login.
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
	-- SSH_ASKPASS doesn't say whether the input may be shown, so it's masked.
	local prompt = { title = "“" .. host .. "” asks", description = trimmed_text, confirm_button_label = "Continue", input_label = "Answer", is_hidden = true, response_from_input = keep_input } --: is(prompt, SshPrompt)
	return prompt
end

return M
