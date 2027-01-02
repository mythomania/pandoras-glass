-- Words that names in code use for the same thing, for searching by name. A search for one also finds the others, ranked lower.
-- Chosen by an LLM; docs/vocabulary.md says which of them is the one to use.
local synonym_groups = {
	{ "delete", "remove", "erase", "discard" },
	{ "create", "make", "new", "build" },
	{ "find", "search", "look", "lookup", "locate" },
	{ "read", "load", "get", "fetch" },
	{ "write", "save", "store", "put" },
	{ "list", "enumerate", "all" },
	{ "parse", "decode", "deserialize" },
	{ "serialize", "encode", "format" },
	{ "show", "display", "render", "draw", "print" },
	{ "start", "begin", "launch", "open", "run" },
	{ "stop", "end", "finish", "close" },
	{ "cancel", "abort" },
	{ "check", "validate", "verify" },
	{ "error", "failure", "problem", "mistake" },
	{ "folder", "directory" },
	{ "rename", "move" },
	{ "copy", "duplicate", "clone" },
	{ "send", "transmit", "post" },
	{ "update", "change", "modify", "edit" },
	{ "notify", "tell", "emit" },
	{ "callback", "listener", "handler" },
	{ "image", "picture" },
} --: is(synonym_groups, List(List(String)))
return synonym_groups
