-- Short texts in Markdown, such as the explanation of a name in a program.
--
--   short_markdown.blocks(text) -> its Blocks; {} if it isn't a text
--   short_markdown.plain(text, most_bytes) -> its words, without the marks
--   short_markdown.cut(text, most_bytes) -> not longer than that but for the "…" at the end, and never within a character
--   short_markdown.parts(text, most_bytes) -> List(Part): the same as paragraphs in a row, for who shows it without knowing Blocks. depth: how many lists and quotes it's in. sign: what stands before it, such as "•" or "2."; ""
--     for none. runs: its text in order; how: how it looks. A picture is what is said instead of it, and a link has no address
local documents = require("documents.document")
local markdown = require("documents.markdown")

local M = {}

local language = nil --: is(language, Optional(Function({ String }, { List(documents.DocumentBlock) })))
function M.blocks(text)
	--: is(text, String)
	--: returns(List(documents.DocumentBlock))
	local known = language
	if not known then
		local own = markdown.language(markdown.default_syntax)
		known = function(content)
			local reading = own.parse({ content })
			return reading and reading.blocks or {}
		end
		language = known
	end
	return known((text:gsub("\r\n?", "\n")))
end

function M.truncate(text, most)
	--: is(text, String); is(most, Number)
	--: returns(String)
	if #text <= most then return text end
	most = math.max(0, most)
	-- The byte after the cut tells whether it's within a character.
	while most > 0 do
		local next_ = text:byte(most + 1) or 0
		if next_ < 0x80 or next_ >= 0xc0 then break end
		most = most - 1
	end
	return text:sub(1, most) .. "…"
end

function M.plain(text, most)
	--: is(text, String); is(most, Number)
	--: returns(String)
	return M.truncate(documents.plain_text_from_blocks(M.blocks(text)):gsub("%s+$", ""), most)
end

--: Run = { text = String, text_style = String }
--: Part = { block_type = OneOf("text", "heading", "code", "line"), depth = Number, sign = String, runs = List(Run) }

local HOW = { strong = "strong", emphasized = "emphasized" } --: is(HOW, Map(String, String))

function M.parse_flat_blocks(text, most)
	--: is(text, String); is(most, Number)
	--: returns(List(Part))
	local out, left = {}, most --: is(out, List(Part)); is(left, Number)
	-- What the next part begins with.
	local sign = ""
	local function add(kind, depth, words, marks)
		--: is(kind, OneOf("text", "heading", "code", "line")); is(depth, Number); is(words, String); is(marks, List(documents.InlineMark))
		--: returns()
		if left <= 0 or kind ~= "line" and not words:find("%S") then return end
		local shown, sorted, runs, at = M.truncate(words, left), {}, {}, 0 --: is(sorted, List(documents.InlineMark)); is(runs, List(Run))
		-- The marks of one that was cut could be about what is gone.
		local is_whole = #words <= left
		left = left - #words
		for i, one in ipairs(marks) do sorted[i] = one end
		table.sort(sorted, function(a, b) return a.start_byte < b.start_byte end)
		for _, one in ipairs(is_whole and sorted or {}) do
			local how = one.discriminator == "style" and HOW[one.text_style] or one.discriminator == "code" and "code" or one.discriminator == "link" and "link" or nil
			-- Of several at one place the outermost counts.
			if how and one.start_byte >= at and one.start_byte < one.end_byte then
				if one.start_byte > at then runs[#runs + 1] = { text = shown:sub(at + 1, one.start_byte), text_style = "plain" } end
				runs[#runs + 1], at = { text = shown:sub(one.start_byte + 1, one.end_byte), text_style = how }, one.end_byte
			end
		end
		if at < #shown then runs[#runs + 1] = { text = shown:sub(at + 1), text_style = "plain" } end
		out[#out + 1] = { block_type = kind, depth = depth, sign = sign, runs = runs }
		sign = ""
	end
	local go = nil --: is(go, Optional(Function({ List(documents.DocumentBlock), Number }, {})))
	local function inside(blocks, depth)
		--: is(blocks, List(documents.DocumentBlock)); is(depth, Number)
		--: returns()
		if go then go(blocks, depth) end
	end
	go = function(blocks, depth)
		for _, one in ipairs(blocks) do
			if left <= 0 then break end
			if one.discriminator == "paragraph" then add("text", depth, one.text, one.marks)
			elseif one.discriminator == "heading" then add("heading", depth, one.text, one.marks)
			elseif one.discriminator == "code" then add("code", depth, one.text:gsub("\n+$", ""), {})
			elseif one.discriminator == "thematic break" then add("line", depth, "", {})
			elseif one.discriminator == "quote" then inside(one.blocks, depth + 1)
			elseif one.discriminator == "group" then inside(one.blocks, depth)
			elseif one.discriminator == "list" then
				for i, item in ipairs(one.items) do
					if item.is_checked ~= nil then sign = item.is_checked and "☑" or "☐" else sign = one.is_ordered and (one.first_item_number + i - 1) .. "." or "•" end
					inside(item.blocks, depth + 1)
				end
				sign = ""
			elseif one.discriminator == "table" then
				for _, row in ipairs(one.rows) do
					local cells = {} --: is(cells, List(String))
					for i, cell in ipairs(row) do cells[i] = documents.plain_text_from_blocks(cell.blocks):gsub("\n", " ") end
					add("text", depth, table.concat(cells, " · "), {})
				end
			else end
		end
	end
	inside(M.blocks(text), 0)
	return out
end

return M
