-- What the tests of the line hand to a page: at least one of everything that can cross.
--: Song = { id = String, title = String, seconds = Optional(Number) }
--: Tree = { name = String, inside = List(Tree) }
--: Got = OneOf({ discriminator = "here", song = Song }, { discriminator = "gone" }, { discriminator = "waiting" })
--: Ids = OneOf({ discriminator = "here", ids = List(String) }, { discriminator = "waiting" })
--: Found = OneOf({ discriminator = "found", by = Map(Number, Song), first = Optional(String), who = OneOf("me", "you") }, { discriminator = "waiting" })
--: Ended = OneOf({ discriminator = "done" }, { discriminator = "refused", why = String }, { discriminator = "unknown" })
--: Place = OneOf(String, Number, Boolean, { discriminator = "tree", tree = Tree }, { discriminator = "song", song = Song })
--: Count = OneOf(Number, { discriminator = "waiting" })
--: Titles = { count = Function({}, { Count }) }
--: Songs = { get = Function({ String }, { Got }), ids = Function({}, { Ids }), find = Function({ Set(String), Optional(Number) }, { Found }), rename = Function({ String, String, Function({ Ended }, {}) }, {}), move = Function({ Map(String, Number), Place }, {}), all = Function({ Boolean, Function({ Set(String) }, {}) }, {}), titles = Titles }
--: Handed = { songs = Songs }
local M = {}
return M
