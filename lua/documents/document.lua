-- Texts with and without structure: reading them, changing them, making new ones.
--
--   Reader: read(original, told): the Document, and what of the original isn't in it. "failed" if it isn't in this format. formats: those it knows
--   Writer: write(new, told): the bytes of a new document. formats: those it can write. Losses: what this format has no place for
--   Document: what was read from `content`. It stays as it is: a change tells another one, and nothing is written anywhere
--     change(changes, told): all of them, in one step, or none. All that isn't changed stays as it is, byte by byte in a file that is text. Its losses are what
--       was lost that nobody asked for, such as the look of a part of a word. nil: it can't be changed in place, only written anew by a Writer
--     suggest(suggestion, told): the same, but as something that somebody can accept or reject. The old text stays, and the
--       new one follows it. nil where the format has none of that
--     read_picture(picture, told): its bytes, if they are in the document
--     leads_to: which links lead to a text in the document, or to something else in it that this is the first text after; nil: the reader can't say
--     find_in_source(passage, told): where it is in `content`, from its first to its last byte. nil if `content` isn't a text
--   A Block is one of these, by `discriminator`:
--     "paragraph", "heading" (level: 1 is the highest; name: what a link inside the document calls it), "code" (language: nil if nobody says so): a text with marks
--     "list": items: each has blocks. is_checked: nil if it has no box to check
--     "quote", "group": blocks. what: of a group, for people, such as "footer". A group "details" is folded until somebody unfolds it, except for a group "summary" that it begins with
--     "table": rows of cells, which have blocks. columns, rows: how many it covers
--     "line": a line across
--     "unknown": something is there that the reader doesn't know. what: for people
--   A Mark is something about the bytes from from_byte (0 is the first) to before to_byte of a text. If they are the same, it's at that place, and nothing of it is in the text:
--     "look": how it looks; "spoken" is what somebody says, with its quotation marks. "link": address, title. "code": of a single word or so
--     "substituted": the text under it stands where the source has a placeholder. written: the placeholder, which is what copying gives
--     "picture": address: how the source calls it; title. The text under it is what is said instead of it
--     "formula": source: how it's written, in this notation. is_alone: on a line of its own
--     "note": blocks. "citation": cited: what is cited, and what is said before and after it
--     "insertion", "deletion": suggested, and neither accepted nor rejected. The text has both. by, at_unix_seconds: nil if nobody says so
--     "comment": text
--     "tag": name, without the sign. The text under it is how it's written. "embedded": address: what is to be seen here comes from somewhere else, such as a part of another
--       text. The text under it is what is said instead of it
--     "unknown": as with blocks
--   A Change is one of these. All of them speak of the document as it is before any of them:
--     "new text": instead of the bytes from from_byte to before to_byte of the block. It gets the look of the first letter that it replaces, or if it replaces none, of the
--       one before it. What marks a place stays, such as a note
--     "marking": the block gets this mark. "unmarking": it's gone, but not the text under it
--     "removal": of a block. "addition": blocks after another one, or at the beginning
--     "acceptance", "rejection": of an insertion or a deletion of that block
--   What is given back has to be of this Document, and not of one before it.
--
-- For any document:
--   document.texts(blocks) -> all blocks with a text, in their order, with those in lists, tables and notes
--   document.plain(blocks) -> the text alone, a line for each
--   document.find(blocks, wanted, ignores_case) -> all Passages with that text. ignores_case: also accents and wide letters, as in unicode/folding.lua
--   document.accepted(block) -> its text as if all that is suggested were accepted
--   document.any_reader(tools, readers) -> a Reader for all that these read: the first that knows a format reads it
-- For impls:
--   document.problem_of_span(block, from_byte, to_byte) -> why that's no part of its text, or nil
--   document.format(formats, name) -> the one with this name, or nil
local fold = require("unicode.folding")
local results = require("results")

local M = {}

-- Addressed…(A): A is what a link leads to. So a function that needs links that are resolved can say so, and is refused those of a reader (documents.resolved_links).
-- name: for people and to tell them apart. file_extension: without the dot
--: Format = { name = String, file_extension = String }
--: LookOf = OneOf("emphasized", "strong", "struck", "underlined", "raised", "lowered", "highlighted", "spoken")
--: Notation = OneOf("TeX", "MathML", "Office")
--: Look = { discriminator = "look", from_byte = Number, to_byte = Number, text_style = LookOf }
--: InlineCode = { discriminator = "code", from_byte = Number, to_byte = Number }
--: function AddressedLink(A) return { discriminator = "link", from_byte = Number, to_byte = Number, address = A, title = Optional(results.Content(String)) } end
--: Picture = { discriminator = "picture", from_byte = Number, to_byte = Number, address = results.Content(String), title = Optional(results.Content(String)) }
--: Formula = { discriminator = "formula", from_byte = Number, to_byte = Number, notation = Notation, source = results.Content(String), is_display = Boolean }
--: function AddressedNote(A) return { discriminator = "note", from_byte = Number, to_byte = Number, blocks = List(AddressedBlock(A)) } end
--: Cited = { key = results.Content(String), prefix = results.Content(String), suffix = results.Content(String) }
--: Citation = { discriminator = "citation", from_byte = Number, to_byte = Number, cited = List(Cited) }
--: Insertion = { discriminator = "insertion", from_byte = Number, to_byte = Number, by = Optional(results.Content(String)), at_unix_seconds = Optional(Number) }
--: Deletion = { discriminator = "deletion", from_byte = Number, to_byte = Number, by = Optional(results.Content(String)), at_unix_seconds = Optional(Number) }
--: Comment = { discriminator = "comment", from_byte = Number, to_byte = Number, author_name = Optional(results.Content(String)), text = results.Content(String) }
--: Tag = { discriminator = "tag", from_byte = Number, to_byte = Number, name = results.Content(String) }
--: Embedded = { discriminator = "embedded", from_byte = Number, to_byte = Number, address = results.Content(String) }
--: Substituted = { discriminator = "substituted", from_byte = Number, to_byte = Number, placeholder = results.Content(String) }
--: UnknownMark = { discriminator = "unknown", from_byte = Number, to_byte = Number, description = results.Content(String) }
--: function AddressedMark(A) return OneOf(Look, InlineCode, AddressedLink(A), Picture, Formula, AddressedNote(A), Citation, Insertion, Deletion, Comment, Tag, Embedded, Substituted, UnknownMark) end
--: function AddressedParagraph(A) return { discriminator = "paragraph", text = results.Content(String), marks = List(AddressedMark(A)) } end
--: function AddressedHeading(A) return { discriminator = "heading", text = results.Content(String), marks = List(AddressedMark(A)), level = Number, name = Optional(String) } end
--: function AddressedCode(A) return { discriminator = "code", text = results.Content(String), marks = List(AddressedMark(A)), language = Optional(String) } end
--: function AddressedTextBlock(A) return OneOf(AddressedParagraph(A), AddressedHeading(A), AddressedCode(A)) end
--: function AddressedItem(A) return { blocks = List(AddressedBlock(A)), is_checked = Optional(Boolean) } end
--: function AddressedListBlock(A) return { discriminator = "list", items = List(AddressedItem(A)), is_numbered = Boolean, first_number = Number } end
--: function AddressedQuote(A) return { discriminator = "quote", blocks = List(AddressedBlock(A)) } end
--: function AddressedGroup(A) return { discriminator = "group", group_role = results.Content(String), blocks = List(AddressedBlock(A)) } end
-- align: "left", "center" or "right"; nil: not said.
--: function AddressedCell(A) return { blocks = List(AddressedBlock(A)), is_heading = Boolean, align = Optional(String), columns = Number, rows = Number } end
--: function AddressedTableBlock(A) return { discriminator = "table", rows = List(List(AddressedCell(A))) } end
--: Line = { discriminator = "line" }
--: Unknown = { discriminator = "unknown", description = results.Content(String) }
--: function AddressedBlock(A) return OneOf(AddressedParagraph(A), AddressedHeading(A), AddressedCode(A), AddressedListBlock(A), AddressedQuote(A), AddressedGroup(A), AddressedTableBlock(A), Line, Unknown) end
-- As a reader gives them, with addresses as the source has them.
--: Link = AddressedLink(results.Content(String)); Note = AddressedNote(results.Content(String)); Mark = AddressedMark(results.Content(String))
--: Paragraph = AddressedParagraph(results.Content(String)); Heading = AddressedHeading(results.Content(String)); Code = AddressedCode(results.Content(String)); TextBlock = AddressedTextBlock(results.Content(String))
--: Item = AddressedItem(results.Content(String)); ListBlock = AddressedListBlock(results.Content(String)); Quote = AddressedQuote(results.Content(String)); Group = AddressedGroup(results.Content(String))
--: Cell = AddressedCell(results.Content(String)); TableBlock = AddressedTableBlock(results.Content(String)); Block = AddressedBlock(results.Content(String))
--: Passage = { block = TextBlock, from_byte = Number, to_byte = Number }
--: Span = { from_byte = Number, to_byte = Number }
--: Lead = { link = Link, block = TextBlock }
--: NewText = { discriminator = "new text", block = TextBlock, from_byte = Number, to_byte = Number, text = results.Content(String) }
--: Marking = { discriminator = "marking", block = TextBlock, mark = Mark }
--: Unmarking = { discriminator = "unmarking", block = TextBlock, mark = Mark }
--: Removal = { discriminator = "removal", block = Block }
--: Addition = { discriminator = "addition", after = Optional(Block), blocks = List(Block) }
--: Acceptance = { discriminator = "acceptance", block = TextBlock, mark = Mark }
--: Rejection = { discriminator = "rejection", block = TextBlock, mark = Mark }
--: Change = OneOf(NewText, Marking, Unmarking, Removal, Addition, Acceptance, Rejection)
--: Suggestion = { by = String, at_unix_seconds = Optional(Number), texts = List(NewText) }
--: Document = { format = Format, content = results.Content(String), title = Optional(results.Content(String)), author_names = List(results.Content(String)), blocks = List(Block), change = Optional(results.ReadOnly(Function({ List(Change), results.ResultCallback(results.WithDataLosses(Document)) }, { results.Operation }))), suggest = Optional(results.ReadOnly(Function({ Suggestion, results.ResultCallback(results.WithDataLosses(Document)) }, { results.Operation }))), read_picture = Optional(results.ReadOnly(Function({ Picture, results.ResultCallback(results.Content(String)) }, { results.Operation }))), find_in_source = Optional(results.ReadOnly(Function({ Passage, results.ResultCallback(Span) }, { results.Operation }))), link_targets = Optional(List(Lead)) }
--: Original = { content = results.Content(String), format = Format }
--: DocumentReader = { formats = List(Format), read = results.ReadOnly(Function({ Original, results.ResultCallback(results.WithDataLosses(Document)) }, { results.Operation })) }
--: New = { format = Format, title = Optional(results.Content(String)), blocks = List(Block) }
--: Writer = { formats = List(Format), write = results.ReadOnly(Function({ New, results.ResultCallback(results.WithDataLosses(results.Content(String))) }, { results.Operation })) }

function M.text_block(block)
	--: is(block, Block)
	--: returns(Optional(TextBlock))
	if block.discriminator == "paragraph" then return block elseif block.discriminator == "heading" then return block elseif block.discriminator == "code" then return block else return nil end
end

-- The blocks right in it, without those in notes.
function M.get_child_blocks(block)
	--: is(block, Block)
	--: returns(List(Block))
	local all = {}
	--: is(all, List(Block))
	if block.discriminator == "quote" then return block.blocks
	elseif block.discriminator == "group" then return block.blocks
	elseif block.discriminator == "list" then
		for _, item in ipairs(block.items) do for _, one in ipairs(item.blocks) do all[#all + 1] = one end end
	elseif block.discriminator == "table" then
		for _, row in ipairs(block.rows) do for _, cell in ipairs(row) do for _, one in ipairs(cell.blocks) do all[#all + 1] = one end end end
	else return all end
	return all
end

function M.texts(blocks)
	--: is(blocks, List(Block))
	--: returns(List(TextBlock))
	local all = {}
	--: is(all, List(TextBlock))
	local function add(list)
		--: is(list, List(Block))
		--: returns()
		for _, block in ipairs(list) do
			local own = M.text_block(block)
			if own then
				all[#all + 1] = own
				for _, mark in ipairs(own.marks) do if mark.discriminator == "note" then add(mark.blocks) else continue end end
			else add(M.get_child_blocks(block)) end
		end
	end
	add(blocks)
	return all
end

-- Those in a note; none for all other marks.
function M.noted(mark)
	--: is(mark, Mark)
	--: returns(List(TextBlock))
	if mark.discriminator == "note" then return M.texts(mark.blocks) else return {} end
end

function M.plain(blocks)
	--: is(blocks, List(Block))
	--: returns(String)
	local lines = {}
	--: is(lines, List(String))
	for _, block in ipairs(M.texts(blocks)) do lines[#lines + 1] = block.text end
	return table.concat(lines, "\n")
end

function M.accepted(block)
	--: is(block, TextBlock)
	--: returns(String)
	local text, gone = block.text, {}
	--: is(gone, List(Span))
	for _, mark in ipairs(block.marks) do if mark.discriminator == "deletion" then gone[#gone + 1] = { from_byte = mark.from_byte, to_byte = mark.to_byte } else continue end end
	table.sort(gone, function(a, b) return a.from_byte > b.from_byte end)
	for _, one in ipairs(gone) do text = text:sub(1, one.from_byte) .. text:sub(one.to_byte + 1) end
	return text
end

-- Where each letter begins, and past the last one.
local function letters(text)
	--: is(text, String)
	--: returns(List(Number))
	local starts = {}
	--: is(starts, List(Number))
	for at in text:gmatch("()[^\128-\191]") do if type(at) == "number" then starts[#starts + 1] = at end end
	starts[#starts + 1] = #text + 1
	return starts
end

function M.find_text(blocks, wanted, ignores_case)
	--: is(blocks, List(Block)); is(wanted, String); is(ignores_case, Boolean)
	--: returns(List(Passage))
	local found = {}
	--: is(found, List(Passage))
	if ignores_case then wanted = fold(wanted) end
	if wanted == "" then return found end
	for _, block in ipairs(M.texts(blocks)) do
		local text = block.text
		if not ignores_case then
			local from, to = text:find(wanted, 1, true)
			while from and to do
				found[#found + 1] = { block = block, from_byte = from - 1, to_byte = to }
				from, to = text:find(wanted, to + 1, true)
			end
		elseif fold(text):find(wanted, 1, true) then
			-- Folding changes lengths, so each letter is folded by itself to know where it came from. One that is folded to nothing belongs to the one before.
			local starts, folded, from_letter, length = letters(text), {}, {}, 0
			--: is(folded, List(String)); is(from_letter, Map(Number, Number))
			for i = 1, #starts - 1 do
				local one = fold(text:sub(starts[i] or 1, (starts[i + 1] or 1) - 1))
				folded[i] = one
				for k = 1, #one do from_letter[length + k] = i end
				length = length + #one
			end
			local whole = table.concat(folded)
			local from, to = whole:find(wanted, 1, true)
			while from and to do
				local first, last = from_letter[from] or 1, (from_letter[to] or 1) + 1
				while folded[last] == "" do last = last + 1 end
				found[#found + 1] = { block = block, from_byte = (starts[first] or 1) - 1, to_byte = (starts[last] or 1) - 1 }
				from, to = whole:find(wanted, to + 1, true)
			end
		end
	end
	return found
end

function M.problem_of_span(block, from_byte, to_byte)
	--: is(block, TextBlock); is(from_byte, Number); is(to_byte, Number)
	--: returns(Optional(String))
	local text = block.text
	if from_byte < 0 or to_byte < from_byte or to_byte > #text or from_byte % 1 ~= 0 or to_byte % 1 ~= 0 then return ("there is no part of this text from %s to %s"):format(from_byte, to_byte) end
	for _, at in ipairs({ from_byte, to_byte }) do
		local first = text:byte(at + 1) or 0
		if first >= 128 and first < 192 then return ("byte %d is in the middle of a letter"):format(at) end
	end
	return nil
end

function M.any_reader(tools, readers)
	--: is(tools, results.EventLoop); is(readers, List(DocumentReader))
	--: returns(DocumentReader)
	local formats, by_name = {}, {}
	--: is(formats, List(Format)); is(by_name, Map(String, DocumentReader))
	for _, reader in ipairs(readers) do
		for _, format in ipairs(reader.formats) do
			if not by_name[format.name] then formats[#formats + 1], by_name[format.name] = format, reader end
		end
	end
	return { formats = formats, read = function(original, told)
		local reader = by_name[original.format.name]
		if not reader then return results.deliver_later(tools, told, results.failed(original.format.name .. " isn't supported")) end
		return reader.read(original, told)
	end }
end

function M.format(formats, name)
	--: is(formats, List(Format)); is(name, String)
	--: returns(Optional(Format))
	for _, one in ipairs(formats) do if one.name == name then return one end end
	return nil
end

return M
