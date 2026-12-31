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

--: Source = { fill = Function({ Number, memories.Bytes, Function({ Optional(String) }, {}) }, {}),
--:     picture = Function({ Number, Function({ Optional(pixel_images.PixelImage), Optional(Number), Optional(Number) }, {}) }, {}) }
--: Shown = { bounds_min = List(Number), bounds_max = List(Number), warnings = List(scenes.SceneWarning),
--:     draw = Function({ cameras.Projection, Number, Number, Function({ Optional(pixel_images.PixelImage), Optional(String) }, {}) }, {}),
--:     subscribe_to_changes = Function({ Function({}, {}) }, {}), is_whole = Function({}, { Boolean }), close = Function({}, {}) }
--: Drawer = { show = Function({ scenes.Scene, Source, Function({ Optional(Shown), Optional(String) }, {}) }, {}) }

return M
