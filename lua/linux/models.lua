-- What 3D models need from the computer: a locked process that reads one (model.reading), and a process in which they
-- are drawn on a graphics card (linux.card), apart from the one that draws windows: a model that takes too long for a
-- frame ends its process, and the windows stay. It starts with the first model.
--
--   models.new({ card, share, which, files, reading }) -> { read, drawing, choose }
--     files: files.on_disk's. reading: model.reading's options. read(from, done) -> { cancel }: model.reading's read
--       for { path } or { bytes }, as film.source has them. Whoever gets a model closes it
--     card: linux.card's options, without new_writer. share(size): linux.descriptors' shared_memory
--     which, choose(which): the card that draws windows, as linux.card's choose has it. Models are to be drawn on the
--       same one; for now the driver that calculates on the processor draws them (see `on`)
--     drawing: model.card_drawer's Card
local cards = require("linux.card")
local card_drawers = require("model.card_drawer")
local card_writers = require("model.card_writer")
local descriptors = require("linux.descriptors")
local memories = require("bind.memory")
local on_disk = require("files.on_disk")
local readings = require("model.reading")
local sources = require("film.source")

local M = {}

--: extends(card_writers.Writer, cards.Writer)
--: Options = { card = cards.Options, share = Function({ Number }, { Optional(descriptors.SharedMemory), Optional(String) }), which = String,
--:     files = on_disk.Files, reading = readings.Options }
--: Own = { read = Function({ sources.From, readings.Done }, { readings.Request }), drawing = card_drawers.Card, choose = Function({ String }, {}) }


function M.new(o)
	--: is(o, Options)
	local card, writer, which = nil, nil, o.which
	--: is(card, Optional(cards.Card)); is(writer, Optional(card_writers.Writer))
	local memory = o.card.memory
	-- TODO: draw on the card that draws windows (`which`, unless it's "none") once an order's time on a card has a
	-- strict limit: the pieces of a picture (model.card_drawer) are short on what was tried, but a file can be made
	-- for which one isn't, and an order that runs into the kernel's timeout resets the card for every program on it
	-- (docs/models.md, "In which order"). Until then MODELS_ON in the environment names a card, as linux.card's choose
	-- has it, for trials.
	local function on(_)
		--: is(_, String)
		return o.card.getenv("MODELS_ON") or "software"
	end
	--: is_function(on, { String }, { String })
	local function started()
		local before = card
		if before then return before end
		local opts = o.card
		opts.new_writer = function()
			local new = card_writers.new(memory)
			writer = new
			return new
		end
		local own = cards.new(opts)
		card = own
		-- Nobody says which card the compositor uses for these, so "auto" takes what it finds.
		own:prefer(nil, nil)
		own:choose(on(which))
		return own
	end
	--: is_function(started, {}, { cards.Card })
	local drawing = { writer = function()
		return started():writer() and writer or nil
	end, send = function(pixels, done)
		local shared = pixels and o.share(4 * pixels)
		local mapped = shared and shared:map()
		if pixels and not (shared and mapped) then
			if shared then shared:free() end
			-- Sent all the same, so that the writer is empty for the next order.
			return started():send(nil, function() done(false, nil) end)
		end
		started():send(shared and shared.fd, function(is_done)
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
		--: is(from, sources.From)
		--: is(done, readings.Done)
		local opened, why = sources(o.files, from)
		if opened then return reading.read(opened, done) end
		local is_cancelled = false
		o.reading.wake(function()
			if not is_cancelled then done(nil, "Can't read this model: " .. (why or "the file can't be opened") .. ".") end
		end, 0)
		local request = { cancel = function() is_cancelled = true end }
		--: is(request, readings.Request)
		return request
	end
	--: is_function(read, { sources.From, readings.Done }, { readings.Request })
	return { read = read, drawing = drawing, choose = function(new)
		which = new
		local own = card
		if own then own:choose(on(new)) end
	end }
end
--: is_function(M.new, { Options }, { Own })

return M
