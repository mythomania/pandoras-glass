-- What draws a scene (model_3d.scene) as frames, for those who have a scene and those who can draw one: neither knows
-- the other. model_3d.card_drawer is one that draws on the GPU.
--
--   Drawer: show(scene, source, told): told(shown), or told(nil, why) if it can't show this scene. Until then it has
--     taken what it needs from the source and checked it, in pieces that take a few milliseconds each
--   Source: fill(buffer, into, done): copies the bytes of this buffer of the scene, all of them, to `into`; done(why),
--     nil if they are there. picture(image, done): done(the image of the scene decoded, colors not multiplied with
--     alpha), or done(nil)
--   Shown: least, most: the corners of the box around all that it draws. lacks: what of the scene it doesn't show.
--     draw(projection, w, h, done): done(a frame of w x h device pixels, colors multiplied with alpha), or done(nil, why);
--       one after the other. changed(hear): hear() whenever the same call would give another frame, as after a
--       texture has arrived. is_whole(): no texture is still on its way. close()
local cameras = require("model_3d.camera")
local memories = require("bind.memory")
local pixel_images = require("draw.pixel_image")
local scenes = require("model_3d.scene")

local M = {}

local Source = {} --: is_interface(Source)
function Source.fill(buffer_index, destination_bytes, on_buffer_filled)
	--: is(buffer_index, Number)
	--: is(destination_bytes, memories.Bytes)
	--: is(on_buffer_filled, Function({ Optional(String) }, {}))
	--: returns()
end
function Source.picture(image_index, on_image_decoded)
	--: is(image_index, Number)
	--: is(on_image_decoded, Function({ Optional(pixel_images.PixelImage), Optional(Number), Optional(Number) }, {}))
	--: returns()
end
local Shown = {} --: is_interface(Shown)
Shown.bounds_min = {} --: is_interface_field(Shown.bounds_min, List(Number))
Shown.bounds_max = {} --: is_interface_field(Shown.bounds_max, List(Number))
Shown.warnings = {} --: is_interface_field(Shown.warnings, List(scenes.SceneWarning))
function Shown.draw(camera_projection, frame_width_px, frame_height_px, on_frame_drawn)
	--: is(camera_projection, cameras.Projection)
	--: is(frame_width_px, Number)
	--: is(frame_height_px, Number)
	--: is(on_frame_drawn, Function({ Optional(pixel_images.PixelImage), Optional(String) }, {}))
	--: returns()
end
function Shown.subscribe_to_changes(on_shown_model_changed)
	--: is(on_shown_model_changed, Function({}, {}))
	--: returns()
end
function Shown.is_whole()
	--: returns(Boolean)
end
function Shown.close()
	--: returns()
end
local Drawer = {} --: is_interface(Drawer)
function Drawer.show(model_scene, geometry_source, on_model_shown)
	--: is(model_scene, scenes.Scene)
	--: is(geometry_source, Source)
	--: is(on_model_shown, Function({ Optional(Shown), Optional(String) }, {}))
	--: returns()
end

M.Source, M.Shown, M.Drawer = Source, Shown, Drawer

return M
