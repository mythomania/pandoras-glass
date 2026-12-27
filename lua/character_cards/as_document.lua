-- A character card as a text to read: Markdown as documents.chat_markdown reads it, with the card's texts as they are written.
--
--   as_document.markdown(card) -> the text. {{char}} is the card's nickname or name, {{user}} is as_document.USER
--   as_document.counted(count, one, several) -> "1 word", "3,000 words"
--   as_document.summary(label, text) -> "Description · 3,000 words", as a line of Markdown
--   as_document.front(card) -> the front matter alone, for a single text of the card. as_document.front_for(char): the same, of the name that {{char}} stands for
--   as_document.examples(text) -> `mes_example` as Markdown, and how many exchanges it has
--   as_document.is_long(text) -> whether it's more than a line, so worth folding
local cards = require("character_cards.card")
local chat_markdown = require("documents.chat_markdown")

local M = {}

-- What {{user}} shows: a card doesn't say who talks to its character.
M.USER = "You"
-- What is for the program and the model comes after what is for the reader.
local LATER = { creator_notes = true, system_prompt = true, post_history_instructions = true } --: is(LATER, Set(String))

function M.counted(count, one, several)
	--: is(count, Number); is(one, String); is(several, String)
	local digits = ("%d"):format(count)
	while true do
		local grouped, found = digits:gsub("^(%d+)(%d%d%d)", "%1,%2")
		if found == 0 then break end
		digits = grouped
	end
	return digits .. " " .. (count == 1 and one or several)
end
--: is_function(M.counted, { Number, String, String }, { String })

function M.summary(label, text)
	--: is(label, String); is(text, String)
	return chat_markdown.escaped(label) .. " · " .. M.counted(cards.words(text), "word", "words")
end
--: is_function(M.summary, { String, String }, { String })

function M.front(card)
	--: is(card, cards.Card)
	return chat_markdown.front({ names = { "title", "char", "user" }, by_name = { title = card.name, char = card.nickname or card.name, user = M.USER } })
end
--: is_function(M.front, { cards.Card }, { String })

function M.front_for(char)
	--: is(char, String)
	return chat_markdown.front({ names = { "title", "char", "user" }, by_name = { title = char, char = char, user = M.USER } })
end
--: is_function(M.front_for, { String }, { String })

-- Bytes: about what a row of a window holds.
local LINE = 80
function M.is_long(text)
	--: is(text, String)
	return #text > LINE or text:find("\n", 1, true) ~= nil
end
--: is_function(M.is_long, { String }, { Boolean })

function M.examples(text)
	--: is(text, String)
	local exchanges, said = cards.exchanges(text), {} --: is(said, List(String))
	for i, messages in ipairs(exchanges) do
		-- Not "---", which makes a heading of the line before it.
		if i > 1 then said[#said + 1] = "***" end
		for _, message in ipairs(messages) do
			local speaker = message.speaker
			if speaker then said[#said + 1] = "**{{" .. speaker .. "}}**" end
			if message.text ~= "" then said[#said + 1] = message.text end
		end
	end
	return table.concat(said, "\n\n"), #exchanges
end
--: is_function(M.examples, { String }, { String, Number })

function M.markdown(card)
	--: is(card, cards.Card)
	local out = { M.front(card), "# " .. chat_markdown.escaped(card.name ~= "" and card.name or "Character card") } --: is(out, List(String))
	local facts = {} --: is(facts, List(String))
	local function add_fact(label, value)
		--: is(label, String); is(value, Optional(String))
		if value and value ~= "" then facts[#facts + 1] = label .. ": " .. chat_markdown.escaped(value) end
	end
	--: is_function(add_fact, { String, Optional(String) }, {})
	add_fact("Nickname", card.nickname)
	add_fact("Creator", card.creator)
	add_fact("Character version", card.character_version)
	add_fact("Tags", table.concat(card.tags, ", "))
	facts[#facts + 1] = "Character card version " .. card.version
	out[#out + 1] = table.concat(facts, "\n")
	local function add_greetings(label, greetings)
		--: is(label, String); is(greetings, List(String))
		for i, one in ipairs(greetings) do out[#out + 1] = chat_markdown.folded(M.summary(label .. " " .. i, one), one) end
	end
	--: is_function(add_greetings, { String, List(String) }, {})
	for _, one in ipairs(card.texts) do
		if not LATER[one.id] then out[#out + 1] = chat_markdown.folded(M.summary(one.label, one.text), one.text) end
	end
	add_greetings("Alternate greeting", card.greetings)
	add_greetings("Group-only greeting", card.group_greetings)
	local said, count = M.examples(card.examples)
	if count > 0 then out[#out + 1] = chat_markdown.folded("Example messages · " .. M.counted(count, "exchange", "exchanges"), said) end
	for _, one in ipairs(card.texts) do
		if LATER[one.id] then out[#out + 1] = chat_markdown.folded(M.summary(one.label, one.text), one.text) end
	end
	return table.concat(out, "\n\n") .. "\n"
end
--: is_function(M.markdown, { cards.Card }, { String })

return M
