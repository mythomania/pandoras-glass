-- Shows what a file says about itself in its headers, as a tree: the facts first, then everything else, with lists that "Show as table" sorts.
-- For files that have no view of their own: model weights (model_weights.model_weights) and programs (executable_files.executable_metadata). What a reading finds is converted
-- to JSON, which the Way for data files displays, as pdog.viewers.metadata does for images. The file is never read whole.
--
--   facts({ id, data, reading, picture_of }) -> { shown, asked }: two Ways. data: pdog.viewers.data's Way
--     shown: what opening such a file shows. asked: the same in a window of its own, with "Show metadata": for a file in a folder, and for one
--       that another Way shows, such as a program that is also an archive
--     reading: is_named(name), matches(begins), show(file, name, told): told(done({ json, open })), done(nil) for another format, or failed with the reason as a fragment
--       icon(file, told): told(done(the bytes of an image file)) or done(nil), for the preview in lists; nil: these have no previews
--     also_fits(name, at): whether "Show metadata" is offered for a file that another Way shows though it isn't named as one of these; nil: never
--     picture_of(bytes, side, told): decodes an image file to at most `side` pixels: told(image or nil)
local file_at = require("pdog.resource_file")
local files = require("files.file")
local json = require("web.json")
local entries = require("image.metadata.entries")
local pixel_images = require("draw.pixel_image")
local results = require("results")
local thing = require("pdog.resource")
local way = require("pdog.viewer")
local json_codec_types = require("web.json_codec_types")

--: local Shown = entries.JsonDocumentView
local Reading = {} --: is_interface(Reading)
function Reading.is_named(file_name)
	--: is(file_name, String)
	--: returns(Boolean)
end
function Reading.matches(file_beginning)
	--: is(file_beginning, String)
	--: returns(Boolean)
end
function Reading.show(shown_file, file_name, on_metadata_read)
	--: is(shown_file, files.File); is(file_name, Optional(String)); is(on_metadata_read, results.ResultCallback(Optional(Shown)))
	--: returns(results.Operation)
end
Reading.icon = {} --: is_interface_field(Reading.icon, Optional(Function({ files.File, results.ResultCallback(Optional(String)) }, { results.Operation })))

--: Options = {
--:   id = String,
--:   data = way.Viewer,
--:   reading = Reading,
--:   also_fits = Optional(Function({ String, String }, { Boolean })),
--:   picture_of = Optional(Function({ String, Number, Function({ Optional(pixel_images.PixelImage) }, {}) }, {})),
--: }
--: is_data_type(Options)
--: Ways = { shown = way.Viewer, asked = way.Viewer }

return function(data_loss_json_codec, file_byte_range_codec, o)
	--: is(data_loss_json_codec, json_codec_types.DataLossJsonCodec)
	--: is(file_byte_range_codec, json_codec_types.FileByteRangeCodec); is(o, Options)
	local reading = o.reading
	local function open(around, told)
		--: is(around, way.ViewerContext); is(told, Function({ Optional(way.View) }, {}))
		--: returns()
		around.begins(function(begins)
			local name = around.resource.name
			local is_named = reading.is_named(name)
			if begins.discriminator ~= "done" or not is_named and not reading.matches(begins.value) then return told(nil) end
			local file = file_at.new(data_loss_json_codec, file_byte_range_codec, { reach = around.resource_client, types = around.types, shows = "files.file.File", at = around.get_address })
			local unfolded = {} --: is(unfolded, List(json.Json))
			local function read(hear)
				--: is(hear, results.ResultCallback(String))
				--: returns()
				file.look(function(looked)
					if looked.discriminator ~= "done" then return hear(looked) end
					reading.show(looked.value, name, function(found)
						if found.discriminator ~= "done" then return hear(found) end
						local own = found.value
						if not own then return hear(results.failed("unsupported file type")) end
						unfolded = {}
						for i, one in ipairs(own.open) do unfolded[i] = one end
						hear(results.success(own.json))
					end)
				end)
			end
			read(function(first)
				if first.discriminator ~= "done" then
					-- A file that only begins like one of these by chance is left to the other Ways without a word.
					if is_named then around.refuse("Can't read “" .. name .. "”: " .. results.error_message_from_result(first) .. ".") end
					return told(nil)
				end
				local text = first.value
				local saved = around.saved_state --: is(saved, Optional(json.Json))
				if saved == nil then saved = { discriminator = "object", fields = { as = "tree", open = { discriminator = "list", items = unfolded } } } end
				local function part_of(one)
					--: is(one, thing.Resource)
					--: returns(thing.Resource)
					return { address = one.address, versioned_address = one.versioned_address, type_name = one.type_name, name = one.name .. ".json", value = {}, can = {} }
				end
				local derived = { is_draft = false, is_derived = true, timers = around.timers, tried_background = around.tried_background, click = around.click, drag_of = around.drag_of, refuse = around.refuse, clock = around.clock, opens = around.opens, link_to = around.link_to, frame = around.frame, applied = nil, resource = part_of(around.resource), viewed_part = part_of(around.viewed_part), saved_state = saved, resource_client = around.resource_client, types = around.types, person = around.person, kept = around.kept, now_ms = around.now_ms,
					log = around.log, show_message = around.show_message, begins = function(hear) hear(results.success(text:sub(1, way.BEGINS))) end, read = function(hear) hear(results.success(text)) end, read_again = read,
					replace = function(_, hear) hear(results.failed("Metadata can't be edited.")) end, note = around.note, label = around.label, key = around.key, sign = around.sign, get_address = around.get_address, follow = around.follow, add = around.add, put_in_trash = around.put_in_trash, get_theme = around.get_theme, small = around.small, small_again = around.small_again,
					did = around.did, on_state_changed = around.on_state_changed, copy = around.copy, copied = around.copied, edited = around.edited, run = around.run } --: is(derived, way.ViewerContext)
				o.data.open(derived, told)
			end)
		end)
	end
	local icon, picture_of = reading.icon, o.picture_of
	local small = nil --: is(small, Optional(Function({ String, Function({ results.ResultCallback(String) }, {}), Number, Function({ Optional(way.Thumbnail) }, {}), way.ThumbnailRequest }, {})))
	if icon and picture_of then
		small = function(begins, _, side, told, of)
			--: is(begins, String); is(side, Number); is(told, Function({ Optional(way.Thumbnail) }, {})); is(of, way.ThumbnailRequest)
			--: returns()
			if not reading.matches(begins) then return told(nil) end
			file_at.new(data_loss_json_codec, file_byte_range_codec, { reach = of.reach, types = of.types, shows = "files.file.File", at = function() return of.at end }).look(function(looked)
				if looked.discriminator ~= "done" then return told(nil) end
				icon(looked.value, function(found)
					local image = found.discriminator == "done" and found.value or nil
					if not image then return told(nil) end
					picture_of(image, side, function(picture) told(picture and { picture = picture, is_shaped = true } or nil) end)
				end)
			end)
		end
	end
	local shown = { id = o.id, supported_type_name = "files.file.File", open = open, create_thumbnail = small } --: is(shown, way.Viewer)
	local asked = { id = o.id .. "_metadata", supported_type_name = "files.file.File", open = open, on_demand_options = { action = "show_metadata", control = "info", fits = function(name, shown_by, at)
		local also = o.also_fits
		return shown_by ~= o.id and (reading.is_named(name) or shown_by ~= nil and also ~= nil and also(name, at))
	end, title = function(name) return "Metadata of " .. name end } } --: is(asked, way.Viewer)
	local both = { shown = shown, asked = asked } --: is(both, Ways)
	return both
end
