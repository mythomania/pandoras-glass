-- What the tests of the line hand to a page: at least one of everything that can cross.
--: Song = { id = String, title = String, seconds = Optional(Number) }
--: Tree = { name = String, inside = List(Tree) }
--: Got = OneOf({ is = "here", song = Song }, { is = "gone" }, { is = "waiting" })
--: Ids = OneOf({ is = "here", ids = List(String) }, { is = "waiting" })
--: Found = OneOf({ is = "found", by = Map(Number, Song), first = Optional(String), who = OneOf("me", "you") }, { is = "waiting" })
--: Ended = OneOf({ is = "done" }, { is = "refused", why = String }, { is = "unknown" })
--: Place = OneOf(String, Number, Boolean, { is = "tree", tree = Tree }, { is = "song", song = Song })
--: Count = OneOf(Number, { is = "waiting" })
--: Titles = { count = Function({}, { Count }) }
--: Songs = { get = Function({ String }, { Got }), ids = Function({}, { Ids }), find = Function({ Set(String), Optional(Number) }, { Found }), rename = Function({ String, String, Function({ Ended }, {}) }, {}), move = Function({ Map(String, Number), Place }, {}), all = Function({ Boolean, Function({ Set(String) }, {}) }, {}), titles = Titles }
--: Handed = { songs = Songs }
local M = {}
return M
