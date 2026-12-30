-- A Way for files that are also texts, such as some formats of images: “Show as text” shows and edits the text in the same window, and another action goes back.
--
--   also_text(inner, { text, back }) -> a Way with the id of `inner`. text: the Way for texts. back: the id of the action that goes back, such as "as_picture"
--
-- pdog.viewers.alternative_views with the text as the only other view.
local also = require("pdog.viewers.alternative_views")
local way = require("pdog.viewer")

--: Options = { text = way.Viewer, back = String }

return function(inner, o)
	--: is(inner, way.Viewer); is(o, Options)
	return also.new(inner, { alternative_views = { also.text(o.text) }, return_action_id = o.back })
end
