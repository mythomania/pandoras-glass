-- The interface for capturing what the screens show (docs/capture.md). Each implementation is for one way that a system offers.
local pixel_images = require("draw.pixel_image")
local results = require("results")

-- In logical pixels, in the space that all screens share.
--: ScreenRectangle = { x = Number, y = Number, width = Number, height = Number }
-- image: upright, in the screen's own pixels, in sRGB.
-- screen_name, logical_rectangle: nil if the system doesn't tell.
--: ScreenImage = { image = pixel_images.PixelImage, screen_name = Optional(String), logical_rectangle = Optional(ScreenRectangle) }
-- screen_images: in no particular order.
--: ScreenCapture = { screen_images = List(ScreenImage) }
-- capture_source: "screens" are all of them, each as an image of its own.
--: CaptureRequest = { capture_source = "screens", includes_pointer = Boolean }
-- When the system asks the user for permission.
--: CapturePrompt = OneOf("never", "once", "each_time")
-- screen_capture_prompt: nil if the screens can't be captured.
--: CaptureCapabilities = { screen_capture_prompt = Optional(CapturePrompt), can_include_pointer = Boolean }
-- get_capabilities: what is possible on this computer now.
-- capture: calls back with the capture, or with nil and an error message, or with nil and nil if the user refused or canceled. After the
-- operation is canceled, it doesn't call back.
local ScreenCapturer = {} --: is_interface(ScreenCapturer)
function ScreenCapturer.get_capabilities(on_capabilities)
	--: is(on_capabilities, Function({ CaptureCapabilities }, {}))
	--: returns()
end
function ScreenCapturer.capture(capture_request, on_capture)
	--: is(capture_request, CaptureRequest); is(on_capture, Function({ Optional(ScreenCapture), Optional(String) }, {}))
	--: returns(results.Operation)
end

return { ScreenCapturer = ScreenCapturer }
