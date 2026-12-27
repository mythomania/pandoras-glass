-- What a file of model weights says about itself, whichever of the formats here it has: GGUF (weights.gguf) or safetensors (weights.safetensors).
-- Only the header is read, never the tensor data, so a file of 20 GB takes as long as one of 20 MB.
--
--   reading.is_named(name) -> whether the name ends like one of these
--   reading.matches(begins) -> whether a file that begins like this is one of these
--   reading.read(file, name, told) -> a Running: told(done(Read)); done(nil) for a file of another format; failed for one of these that is damaged, with the reason as a fragment
--   reading.show(file, name, told) -> the same as { json, open }, or done(nil)
--   reading.write_json(read) -> what is shown of it, for the view of data files: the facts first, then everything in the file, then the tensors as a list of records
--   reading.find_by(others) -> a files.finding ReadProperties: these of files that are named as weights, and what `others` reads of the rest
--   Read: facts: nil where the file doesn't say it. entries: metadata.entries'. open: the entries that are unfolded at first, as the view of data files names them
--   Found by (finding.property): format, title, architecture, quantization, base_model; parameter_count, tensor_count, context_length_tokens, network_rank, network_alpha
--
-- The parsers are checked Lua on strings, as those for image metadata, so a file that is made to break them can at most raise an error, and no locked
-- process is used. Headers over 64 MiB are refused.
local bytes = require("picture.metadata.bytes")
local entries = require("picture.metadata.entries")
local file_finding = require("files.finding")
local files = require("files.file")
local gguf = require("weights.gguf")
local json = require("web.json")
local property = require("finding.property")
local results = require("results")
local safetensors = require("weights.safetensors")
local tensors = require("weights.tensor")

local M = {}

--: local Entry = entries.Entry
-- quantization: of a GGUF its file type ("Q4_K_M"), otherwise the type of most parameters. present_bytes: of a truncated file, how much is there; expected_bytes: how much there should be.
--: Facts = {
--:   format = String,
--:   name = Optional(String),
--:   architecture = Optional(String),
--:   quantization = Optional(String),
--:   base_model = Optional(String),
--:   context_length = Optional(Number),
--:   network_rank = Optional(Number),
--:   network_alpha = Optional(Number),
--:   resolution = Optional(String),
--:   parameters = Number,
--:   tensor_count = Number,
--:   data_bytes = Number,
--:   present_bytes = Optional(Number),
--:   expected_bytes = Number,
--: }
--: Shown = { json = String, open = List(String) }
--: Read = {
--:   facts = Facts,
--:   entries = List(Entry),
--:   open = List(String),
--: }

-- Has to change when `find_by` returns something else for the same file.
local VERSION = "weights 1"
-- Bytes of the beginning, read at once: most headers without a vocabulary fit.
local FIRST = 2 ^ 16
-- Bytes of a text to find by.
local MOST_TO_FIND = 1000

function M.is_named(name)
	--: is(name, String)
	local ending = (name:match("%.([^.]+)$") or ""):lower()
	return ending == "gguf" or ending == "safetensors"
end
--: is_function(M.is_named, { String }, { Boolean })

function M.matches(begins)
	--: is(begins, String)
	return gguf.matches(begins) or safetensors.matches(begins)
end
--: is_function(M.matches, { String }, { Boolean })

local function fill(facts, all, size, ends_at)
	--: is(facts, Facts); is(all, List(tensors.Tensor)); is(size, Number); is(ends_at, Number)
	local sum = tensors.sum(all)
	facts.parameters, facts.tensor_count, facts.data_bytes, facts.expected_bytes = sum.parameters, #all, sum.size_bytes, ends_at
	facts.quantization = facts.quantization or sum.types[1]
	if ends_at > size then facts.present_bytes = size end
end
--: is_function(fill, { Facts, List(tensors.Tensor), Number, Number }, {})

local function begin(format)
	--: is(format, String)
	local facts = { format = format, parameters = 0, tensor_count = 0, data_bytes = 0, expected_bytes = 0 } --: is(facts, Facts)
	return facts
end
--: is_function(begin, { String }, { Facts })

-- What comes before everything that the file has, in the words of its format.
local function list_facts(facts, type_label)
	--: is(facts, Facts); is(type_label, String)
	local out = {} --: is(out, List(Entry))
	local function add_number(name, n)
		--: is(name, String); is(n, Optional(Number))
		if n then out[#out + 1] = entries.source(name, json.number(n)) end
	end
	--: is_function(add_number, { String, Optional(Number) }, {})
	entries.add(out, "Format", facts.format)
	local present = facts.present_bytes
	if present then entries.add(out, "Truncated file", tensors.write_bytes(present) .. " of " .. tensors.write_bytes(facts.expected_bytes)) end
	entries.add(out, "Name", facts.name)
	entries.add(out, "Architecture", facts.architecture)
	entries.add(out, "Base model", facts.base_model)
	if facts.tensor_count > 0 then entries.add(out, "Parameters", tensors.write_count(facts.parameters)) end
	entries.add(out, type_label, facts.quantization)
	add_number("Context length", facts.context_length)
	add_number("Network rank", facts.network_rank)
	add_number("Network alpha", facts.network_alpha)
	entries.add(out, "Resolution", facts.resolution)
	if facts.tensor_count > 0 then entries.add(out, "Tensor data", tensors.write_bytes(facts.data_bytes)) end
	return out
end
--: is_function(list_facts, { Facts, String }, { List(Entry) })

local function finish(facts, type_label, metadata, all)
	--: is(facts, Facts); is(type_label, String); is(metadata, List(Entry)); is(all, List(tensors.Tensor))
	local out = list_facts(facts, type_label)
	if #metadata > 0 then out[#out + 1] = entries.group("Metadata", metadata) end
	out[#out + 1] = entries.source("Tensors", tensors.write_rows(all))
	local read = { facts = facts, entries = out, open = #metadata > 0 and { "/0/Metadata" } or {} } --: is(read, Read)
	return read
end
--: is_function(finish, { Facts, String, List(Entry), List(tensors.Tensor) }, { Read })

local function read_gguf(header, size)
	--: is(header, gguf.Header); is(size, Number)
	local facts = begin("GGUF " .. header.version .. (header.is_big_endian and ", big-endian" or ""))
	local function text_of(key)
		--: is(key, String)
		local one = header.by_key[key]
		local text = one and one.text
		return text and text ~= "" and bytes.text(text) or nil
	end
	--: is_function(text_of, { String }, { Optional(String) })
	local function number_of(key)
		--: is(key, String)
		local one = header.by_key[key]
		return one and one.number or nil
	end
	--: is_function(number_of, { String }, { Optional(Number) })
	local architecture = text_of("general.architecture")
	facts.name, facts.architecture, facts.base_model = text_of("general.name"), architecture, text_of("general.base_model.0.name")
	local file_type = number_of("general.file_type")
	facts.quantization = file_type and gguf.name_file_type(file_type) or nil
	facts.context_length = architecture and number_of(architecture .. ".context_length") or nil
	-- An adapter: general.type is "adapter", and its rank is only in the shapes.
	facts.network_alpha = number_of("adapter.lora.alpha")
	fill(facts, header.tensors, size, header.ends_at)
	local metadata = {} --: is(metadata, List(Entry))
	for i, one in ipairs(header.pairs) do metadata[i] = entries.source(bytes.text(one.key), one.value.json) end
	return finish(facts, "Quantization", metadata, header.tensors)
end
--: is_function(read_gguf, { gguf.Header, Number }, { Read })

-- What trainers write: sd-scripts (ss_…) and the Stability AI model specification (modelspec.…).
local function read_safetensors(header, size)
	--: is(header, safetensors.Header); is(size, Number)
	local facts, by_key, metadata = begin("safetensors"), {}, {} --: is(by_key, Map(String, String)); is(metadata, List(Entry))
	for i, one in ipairs(header.metadata) do
		by_key[one.key] = one.value
		metadata[i] = entries.value(one.key, one.value)
	end
	local function text_of(key)
		--: is(key, String)
		local text = by_key[key]
		return text and text ~= "" and text ~= "None" and text or nil
	end
	--: is_function(text_of, { String }, { Optional(String) })
	facts.name = text_of("modelspec.title") or text_of("ss_output_name")
	facts.architecture = text_of("modelspec.architecture") or text_of("ss_base_model_version")
	facts.base_model = text_of("ss_sd_model_name")
	facts.network_rank, facts.network_alpha = tonumber(text_of("ss_network_dim") or ""), tonumber(text_of("ss_network_alpha") or "")
	facts.resolution = text_of("modelspec.resolution") or text_of("ss_resolution")
	fill(facts, header.tensors, size, header.ends_at)
	return finish(facts, "Data type", metadata, header.tensors)
end
--: is_function(read_safetensors, { safetensors.Header, Number }, { Read })

local function read(file, name, told, is_brief)
	--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(Read))); is(is_brief, Boolean)
	local steps, size, is_over = results.steps(), file.size_bytes, false
	if not size then
		told(results.done(nil))
		return steps.running
	end
	local function part(at, count, give)
		--: is(at, Number); is(count, Number); is(give, Function({ String }, {}))
		if is_over then return end
		steps.now(file.read_part({ from_byte = at, count_bytes = count }, function(got)
			if got.is == "done" then return give(got.value) end
			is_over = true
			told(got)
		end))
	end
	--: is_function(part, { Number, Number, Function({ String }, {}) }, {})
	local first = math.min(size, FIRST)
	part(0, first, function(begins)
		-- The readers ask for the beginning again.
		local function need(at, count, give)
			--: is(at, Number); is(count, Number); is(give, Function({ String }, {}))
			if at + count <= #begins then return give(begins:sub(at + 1, at + count)) end
			part(at, count, give)
		end
		--: is(need, tensors.Need)
		local function fail(why)
			--: is(why, Optional(String))
			if not is_over then told(results.failed(why or "the file is damaged")) end
		end
		--: is_function(fail, { Optional(String) }, {})
		local ending = name and (name:match("%.([^.]+)$") or ""):lower() or ""
		if gguf.matches(begins) or ending == "gguf" then
			return gguf.read(size, need, function(header, why)
				if not header then return fail(why) end
				if not is_over then told(results.done(read_gguf(header, size))) end
			end, is_brief)
		end
		if safetensors.matches(begins) or ending == "safetensors" then
			return safetensors.read(size, need, function(header, why)
				if not header then return fail(why) end
				if not is_over then told(results.done(read_safetensors(header, size))) end
			end)
		end
		told(results.done(nil))
	end)
	return steps.running
end
--: is_function(read, { files.File, Optional(String), results.Told(Optional(Read)), Boolean }, { results.Running })

function M.read(file, name, told)
	--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(Read)))
	return read(file, name, told, false)
end
--: is_function(M.read, { files.File, Optional(String), results.Told(Optional(Read)) }, { results.Running })

-- What everything.ways.facts takes.
function M.show(file, name, told)
	--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(Shown)))
	return read(file, name, function(found)
		if found.is ~= "done" then return told(found) end
		local own = found.value
		local shown = nil --: is(shown, Optional(Shown))
		if own then shown = { json = entries.write(own.entries), open = own.open } end
		told(results.done(shown))
	end, false)
end
--: is_function(M.show, { files.File, Optional(String), results.Told(Optional(Shown)) }, { results.Running })

function M.write_json(read_)
	--: is(read_, Read)
	return entries.write(read_.entries)
end
--: is_function(M.write_json, { Read }, { String })

local function list_properties(facts)
	--: is(facts, Facts)
	local out = {} --: is(out, List(property.Property))
	local function add_text(name, text)
		--: is(name, String); is(text, Optional(String))
		-- Not in the middle of a character.
		if text and #text > MOST_TO_FIND then text = text:sub(1, MOST_TO_FIND):gsub("[\192-\255]?[\128-\191]*$", "") end
		if text then out[#out + 1] = { is = "text", name = name, text = text } end
	end
	--: is_function(add_text, { String, Optional(String) }, {})
	local function add_number(name, n)
		--: is(name, String); is(n, Optional(Number))
		if n and n == n and math.abs(n) ~= math.huge then out[#out + 1] = { is = "number", name = name, number = n } end
	end
	--: is_function(add_number, { String, Optional(Number) }, {})
	add_text("format", facts.format:match("^%S+"))
	add_text(property.names.title, facts.name)
	add_text("architecture", facts.architecture)
	add_text("quantization", facts.quantization)
	add_text("base_model", facts.base_model)
	if facts.tensor_count > 0 then add_number("parameter_count", facts.parameters) end
	add_number("tensor_count", facts.tensor_count)
	add_number("context_length_tokens", facts.context_length)
	add_number("network_rank", facts.network_rank)
	add_number("network_alpha", facts.network_alpha)
	return out
end
--: is_function(list_properties, { Facts }, { List(property.Property) })

function M.find_by(others)
	--: is(others, file_finding.ReadProperties)
	local function read_properties(file, name, told)
		--: is(file, files.File); is(name, Optional(String)); is(told, results.Told(Optional(List(property.Property))))
		if not name or not M.is_named(name) then return others.read(file, name, told) end
		return read(file, name, function(found)
			-- Without them, the file can still be found by its name.
			if found.is == "failed" then return told(results.done(nil)) end
			if found.is ~= "done" then return told(found) end
			local own = found.value
			told(results.done(own and list_properties(own.facts) or nil))
		end, true)
	end
	--: is(read_properties, file_finding.ReadPropertiesOf)
	local own = { version = others.version .. ", " .. VERSION, read = read_properties } --: is(own, file_finding.ReadProperties)
	return own
end
--: is_function(M.find_by, { file_finding.ReadProperties }, { file_finding.ReadProperties })

return M
