-- Pictures of what the screens show, whichever system takes them (docs/capture.md). An implementation returns pixels; what becomes of them is the caller's.
--
--   Capturing: describe(told): told(Can): what this implementation can do on this computer now, so that only that is offered
--     take(wanted, told) -> Running: told(taken), or told(nil, why); told(nil, nil): the person refused or canceled. stop() gives up, and told isn't called after it
--   Wanted: from: "screens": all of them. with_pointer: Boolean
--   Taken: parts, in no order
--   Part: picture: upright, in the screen's own pixels, premultiplied 0xAARRGGBB in sRGB. name: of the screen, or nil
--     place: where it is in the space that the screens share, in logical pixels; nil if the system doesn't say
--   Can: screens: nil: not possible. "free", "asked once", "asked each time": what it costs the person. pointer: nil: it can't be in the picture; "in the picture"
--
-- There's no region: a region is a crop of what was taken. Windows as sources, a pointer that comes apart from the pixels and colors beyond sRGB are in the design and not here yet, as nothing takes them.
local pixel_images = require("draw.pixel_image")
local results = require("results")

--: ScreenRectangle = { x = Number, y = Number, width = Number, height = Number }
--: ScreenImage = { image = pixel_images.PixelImage, screen_name = Optional(String), logical_rectangle = Optional(ScreenRectangle) }
--: ScreenCapture = { screen_images = List(ScreenImage) }
--: CaptureRequest = { capture_source = String, includes_pointer = Boolean }
--: CaptureCapabilities = { screen_capture_prompt = Optional(String), can_include_pointer = Optional(String) }
--: ScreenCapturer = { get_capabilities = Function({ Function({ CaptureCapabilities }, {}) }, {}), capture = Function({ CaptureRequest, Function({ Optional(ScreenCapture), Optional(String) }, {}) }, { results.Operation }) }

return {}
