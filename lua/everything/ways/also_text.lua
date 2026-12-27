-- A Way for files that are also texts, such as some formats of images: “Show as text” shows and edits the text in the same window, and another action goes back.
--
--   also_text(inner, { text, back }) -> a Way with the id of `inner`. text: the Way for texts. back: the id of the action that goes back, such as "as_picture"
--
-- everything.ways.also with the text as the only other view.
local also = require("everything.ways.also")
local way = require("everything.way")

--: Options = { text = way.Way, back = String }

return function(inner, o)
	--: is(inner, way.Way); is(o, Options)
	return also.new(inner, { others = { also.text(o.text) }, back = o.back })
end
