-- What 3D models need from the computer: a locked process that reads one (model_3d.model_reader), and a process in which they
-- are drawn on a graphics card (linux.gpu_process), apart from the one that draws windows: a model that takes too long for a
-- frame ends its process, and the windows stay. It starts with the first model.
--
--   models.new({ card, share, which, preferred, files, reading }) -> { read, drawing, choose, limit }
--     limit(most_memory, most_ms): for the models that are read from now on, as model_3d.model_reader's options have them
--     files: files.file_system's. reading: model_3d.model_reader's options. read(from, done) -> { cancel }: model_3d.model_reader's read
--       for { path } or { bytes }, as video.media_source has them. Whoever gets a model closes it
--     card: linux.gpu_process's options, without new_writer. share(size): linux.descriptors' shared_memory
--     preferred(): which file in /dev/dri "auto" means, as linux.gpu_process's preferred()
--     which, choose(which): the card that draws windows, as linux.gpu_process's choose has it. Models are
--       drawn on the same one
--     drawing: model_3d.card_drawer's Card
local cards = require("linux.gpu_process")
local card_drawers = require("model_3d.card_drawer")
local card_writers = require("model_3d.card_writer")
local descriptors = require("linux.descriptors")
local memories = require("bind.memory")
local on_disk = require("files.file_system")
local readings = require("model_3d.model_reader")
local solid = require("gpu.triangle_pipeline")
local sources = require("video.media_source")

local M = {}

--: extends(card_writers.Writer, cards.Writer)
--: Options = { card = cards.Options, share = Function({ Number }, { Optional(descriptors.SharedMemory), Optional(String) }), which = String, preferred = Function({}, { Optional(Number), Optional(Number) }),
--:     files = on_disk.FileSystem, reading = readings.ModelReaderOptions }
--: Own = { read = Function({ sources.MediaSource, readings.ModelReadCallback }, { readings.Request }), drawing = card_drawers.Card, choose = Function({ String }, {}),
--:     limit = Function({ Number, Number }, {}) }

function M.new(o)
	--: is(o, Options)
	--: returns(Own)
	local card, writer, which = nil, nil, o.which
	--: is(card, Optional(cards.Card)); is(writer, Optional(card_writers.Writer))
	local memory = o.card.memory
	-- The card that draws windows, and the software driver if none does, or if it can't be used at all. MODELS_ON in the environment names another, as
	-- linux.gpu_process's choose has it, for trials.
	local function on(chosen)
		--: is(chosen, String)
		--: returns(String)
		return o.card.getenv("MODELS_ON") or chosen ~= "none" and chosen or "software"
	end
	local function started()
		--: returns(cards.Card)
		local before = card
		if before then return before end
		local opts = o.card
		local tell = opts.told
		opts.told = function(why, has_drawn)
			tell(why, has_drawn)
			local own = card
			-- One that has drawn models and then failed isn't replaced: it can be the model that is too much for it.
			if own and not has_drawn and not opts.getenv("MODELS_ON") then own:choose("software") end
		end
		opts.new_writer = function(costs)
			--: is(costs, solid.Costs)
			--: returns(card_writers.Writer)
			local new = card_writers.new(memory, costs)
			writer = new
			return new
		end
		local own = cards.new(opts)
		card = own
		own:prefer(o.preferred())
		own:choose(on(which))
		return own
	end
	local drawing = { writer = function()
		return started():writer() and writer or nil
	end, submit_commands = function(pixels, done)
		local shared = pixels and o.share(4 * pixels)
		local mapped = shared and shared:map_pixels()
		if pixels and not (shared and mapped) then
			if shared then shared:free() end
			-- Sent all the same, so that the writer is empty for the next order.
			return started():submit_commands(nil, function() done(false, nil) end)
		end
		started():submit_commands(shared and shared.fd, function(is_done)
			local px = nil --: is(px, Optional(memories.UInt32s))
			if is_done and pixels and mapped then
				px = memory.UInt32s(pixels)
				px:copy(0, mapped, 0, pixels)
			end
			if shared then shared:free() end
			done(is_done, px)
		end)
	end }
	--: is(drawing, card_drawers.Card)
	local reading = readings(o.reading)
	local function read(from, done)
		--: is(from, sources.MediaSource)
		--: is(done, readings.ModelReadCallback)
		--: returns(readings.Request)
		local opened, why = sources(o.files, from)
		if opened then return reading.read(opened, done) end
		local is_cancelled = false
		o.reading.schedule(function()
			if not is_cancelled then done(nil, "Can't read this model: " .. (why or "the file can't be opened") .. ".") end
		end, 0)
		local request = { cancel = function() is_cancelled = true end }
		--: is(request, readings.Request)
		return request
	end
	return { read = read, drawing = drawing, limit = function(most_memory, most_ms)
		--: is(most_memory, Number); is(most_ms, Number)
		o.reading.most_memory, o.reading.max_cpu_ms = most_memory, most_ms
	end, choose = function(new)
		if new == which then return end
		which = new
		local own = card
		if own then own:choose(on(new)) end
	end }
end

return M
