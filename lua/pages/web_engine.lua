-- The interface of a browser engine in its own process, which shows an HTML page as images: for pages that need more than lua/pages
-- supports. Implemented by pages.chromium and pages.webkit.
local pixel_images = require("draw.pixel_image")
local results = require("results")
local ui_search = require("ui.search")

local M = {}

--: LoadedResource = { content = results.Content(String), media_type = String }
-- Gets the URL as it's written in the page, such as "../x.png", or the absolute URL if the page has a <base>.
--: LoadPageResource = Function({ String, results.ResultCallback(LoadedResource) }, { results.Operation })
-- width, height: in logical pixels, which are the CSS pixels of the page.
--: EngineViewport = { width = Number, height = Number, device_pixel_ratio = Number, is_dark = Boolean }
-- font_size_px: the user's preferred font size, for text without a size of its own (CSS pixels).
-- load_page_resource: loads everything that the page requests. No request leaves the engine any other way. nil: nothing is loaded. If loading
-- fails, the resource is missing for the page. Images and styles in the page itself (data: URLs) are shown without a call.
-- runs_scripts: runs the scripts of the page. They can only make GET requests, also through load_page_resource, and have no cookies and no
-- storage.
--: EngineSource = { html = results.Content(String), viewport = EngineViewport, font_size_px = Number, load_page_resource = Optional(LoadPageResource), runs_scripts = Boolean }
--: is_data_type(EngineSource)
-- A resource that wasn't loaded, or a link that the user activated (is_link). The page stays where it is in both cases.
-- url: in the same form as for LoadPageResource.
--: UnloadedRequest = { url = String, is_link = Boolean }
-- on_frame(image): called with each new image of the page, in device pixels. After a resize, one or two more in the old size can arrive.
-- on_unloaded_request(request): called once for each resource that wasn't loaded, and each time a link is activated, except for links
-- within the page, to which the page scrolls. Frames, objects, audio and video from outside the page are never loaded, only reported.
-- on_content_changed(): called when read_accessibility_tree might return something else, even if only positions changed.
-- on_ended(error_message): called if the engine exits by itself. No other callback follows.
--: EngineCallbacks = { on_frame = Function({ pixel_images.PixelImage }, {}), on_unloaded_request = Function({ UnloadedRequest }, {}), on_content_changed = Function({}, {}), on_ended = Function({ String }, {}) }
--: is_data_type(EngineCallbacks)
-- x, y: from the upper left corner of the view, in logical pixels. press_count: 2 for the second press of a double-click.
-- scroll_x, scroll_y: how far "wheel" scrolls.
--: EnginePointerInput = { pointer_action = OneOf("down", "up", "move", "wheel", "leave"), x = Number, y = Number, button = OneOf("left", "middle", "right", "none"), press_count = Number, scroll_x = Number, scroll_y = Number, is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, is_alt_pressed = Boolean }
-- key_name, text: as in ui.control.Key.
--: EngineKeyInput = { key_name = String, text = Optional(String), is_shift_pressed = Boolean, is_ctrl_pressed = Boolean, is_alt_pressed = Boolean }
-- From the upper left corner of the view, in logical pixels. Can be outside of the view, where the page isn't scrolled to.
--: ElementRectangle = { x = Number, y = Number, width = Number, height = Number }
-- role: an ARIA role. rectangle: nil if the element isn't displayed.
--: AccessibilityNode = { role = String, name = String, value = Optional(String), level = Optional(Number), is_focused = Boolean, rectangle = Optional(ElementRectangle), children = List(AccessibilityNode) }
-- current_match_index: from 1, or nil if there is no match. current_match_text: the match with the text around it.
--: EngineSearchState = { match_count = Number, current_match_index = Optional(Number), current_match_text = String }
--: extends(ui_search.SearchState, EngineSearchState)
-- Whoever gets a view has to close it.
-- insert_text(text): inserts text from an input method.
-- find_text(search_text, offset, callback): highlights all matches, and moves by this many matches forward or backward, wrapping around.
-- Selects the first match that isn't above the view if offset is 0 or the text is new. "" ends the search.
-- read_selected_text(callback): calls back with "" if nothing is selected.
-- activate(node): scrolls to the element, focuses it and clicks it. scroll_into_view(node): scrolls the page until the element is visible.
-- get_scroll_fraction(): returns how far the page is scrolled, from 0 to 1. The engine doesn't draw the page's scroll bar, so that the
-- caller can.
local EngineView = {} --: is_interface(EngineView)
function EngineView.resize(viewport)
	--: is(viewport, EngineViewport)
	--: returns()
end
function EngineView.send_pointer_input(pointer_input)
	--: is(pointer_input, EnginePointerInput)
	--: returns()
end
function EngineView.send_key_input(key_input)
	--: is(key_input, EngineKeyInput)
	--: returns()
end
function EngineView.insert_text(inserted_text)
	--: is(inserted_text, String)
	--: returns()
end
function EngineView.find_text(search_text, match_offset, on_searched)
	--: is(search_text, String); is(match_offset, Number); is(on_searched, results.ResultCallback(EngineSearchState))
	--: returns(results.Operation)
end
function EngineView.read_selected_text(on_text_read)
	--: is(on_text_read, results.ResultCallback(String))
	--: returns(results.Operation)
end
function EngineView.select_all()
	--: returns()
end
function EngineView.read_accessibility_tree(on_tree_read)
	--: is(on_tree_read, results.ResultCallback(AccessibilityNode))
	--: returns(results.Operation)
end
function EngineView.activate(accessibility_node)
	--: is(accessibility_node, AccessibilityNode)
	--: returns()
end
function EngineView.scroll_into_view(accessibility_node)
	--: is(accessibility_node, AccessibilityNode)
	--: returns()
end
function EngineView.get_scroll_fraction()
	--: returns(Number)
end
function EngineView.scroll_to_fraction(scroll_fraction)
	--: is(scroll_fraction, Number)
	--: returns()
end
function EngineView.close()
	--: returns()
end
-- name: the name of the browser engine for the user.
-- open_page(source, callbacks, callback): calls back as soon as the first image of the page is there.
local WebEngine = {} --: is_interface(WebEngine)
WebEngine.name = {} --: is_interface_field(WebEngine.name, String)
function WebEngine.open_page(page_source, engine_callbacks, on_opened)
	--: is(page_source, EngineSource); is(engine_callbacks, EngineCallbacks); is(on_opened, results.ResultCallback(EngineView))
	--: returns(results.Operation)
end

M.EngineView = EngineView
M.WebEngine = WebEngine
return M
