// What stands where in a text, by tree-sitter and the grammars of its languages: as much of it as Lua needs. The text itself is kept
// in here. Places are bytes from its beginning. Numbers in what is given and got have 4 bytes, as the processor has them. Any number
// can be given, and any bytes: what isn't there gives nothing, or fails.
#include <stddef.h>
#include <stdint.h>

typedef struct colors colors;

// "colors-2". Another number as soon as anything here changes.
const char *colors_version(void);

// NULL if there isn't enough memory.
colors *colors_new(void);
// The grammars stay loaded.
void colors_free(colors *all);

// From here on this process can open nothing but these files, only to read them, and it can start nothing and reach nobody that it has
// no descriptor of: for grammars that nobody here has looked at, as their code runs when they are loaded. files: their paths, each with a
// line break after it. Returns 0, or -1 if this system can't do that.
int colors_shut(const char *files);
// Loads a grammar, whose code runs from here on. path: a library, as it is or packed by gzip. symbol: its function, such as "tree_sitter_lua". names: what a text calls this
// language that has parts in it, with spaces around each, such as " js javascript ". Returns its number, from 0, or -1.
int colors_language(colors *all, const char *path, const char *symbol, const char *names);
// What is wanted of a language: the text of a query. is_inner: it finds the parts in other languages
// (injections.scm) instead of names for what is colored (highlights.scm). first_wins: if several patterns are about the same place, the
// first counts, and not the last. Returns how many patterns can't be used, as they ask for something that isn't known here, or
// -1 - the place of a mistake, which leaves the language without this query.
int colors_query(colors *all, int language, int is_inner, int first_wins, const unsigned char *text, size_t length);
// Writes the names that a language's query gives, each with a zero byte after it, as much of them as fits. Returns their length.
int colors_names(colors *all, int language, unsigned char *room, size_t size);

// The text is this now, in this language. Returns 0, or -1 if there isn't enough memory for it, or it has more than 2^31 bytes.
int colors_text(colors *all, int language, const unsigned char *text, size_t length);
// Does `count` edits one after the other: first there are three numbers for each, its place, how many bytes go and how many come, and
// then all that come. Returns 0, or -1 if one can't be, and then the text is what it was before that one.
int colors_edit(colors *all, uint32_t count, const unsigned char *edits, size_t length);
// Reads the text again after edits, as far as they changed something. Returns 0, or -1 if that can't be done.
int colors_read(colors *all);
// Writes what stands from `from` to before `to`: three numbers for each stretch, where it begins, where it ends, and
// its name's number + 65536 * its language's. In the order of the text, none in another, as many as fit. Returns how many, or -1 if
// there isn't enough memory.
int colors_find(colors *all, uint32_t from, uint32_t to, unsigned char *room, size_t size);
// Writes what the text calls languages of its parts that aren't there, as found since the last time, with a space before and after each, or nothing. Returns the length, at most
// COLORS_MISSING, or -1 if there isn't that much room.
#define COLORS_MISSING 1024
int colors_missing(colors *all, unsigned char *room, size_t size);
