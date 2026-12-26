// SQLite, as much of it as Lua needs. What a statement is given and what it finds are bytes, so no address of SQLite's gets out.
//
// Values, in both directions: 0 nothing | 1 and an int64_t | 2 and a double | 3 (text) or 4 (bytes), a uint32_t length and as many
// bytes. Numbers are as the processor has them. What fails gives -(the code of sqlite.org/rescode.html), and rows_why says it in words.
#include <stddef.h>

// An index of words (sqlite.org/fts5.html) can have the tokenizer "pairs": each character of a text together with the next one, but no
// line break as the first. Whoever looks for a word finds it anywhere in a text then, in any language: "arden" is ar rd de en. A text
// ends with a line break, so that its last character is in a pair, too, and what is looked for doesn't. It's there once anything was prepared.
typedef struct rows_db rows_db;
typedef struct rows_query rows_query;

// "rows-4". Another number as soon as anything here changes.
const char *rows_version(void);

// Makes the file if there is none, for this user only. NULL if it can't be opened.
rows_db *rows_open(const char *path);
// The file stays open until its queries have ended, too, and they can still be asked.
void rows_close(rows_db *db);
// Any number of statements without values, whose rows nobody wants.
int rows_do(rows_db *db, const char *sql);
// Writes what went wrong last, as much of it as fits. Returns its length.
int rows_why(rows_db *db, unsigned char *room, size_t size);

// One statement, with ? for its values. NULL if it's wrong, or if there are more: rows_why.
rows_query *rows_prepare(rows_db *db, const char *sql);
void rows_end(rows_query *query);
// How many values each of its rows has.
int rows_columns(rows_query *query);
// Starts it anew with these values; ? without one are nothing. 1: there are rows to get, 0: there are none, and it's done.
// While rows are left, the file is still being read as it was: its log can't be emptied, and once another process has written, this
// one can't. So whoever doesn't want the rest says so with rows_stop.
int rows_ask(rows_query *query, const unsigned char *values, size_t length);
void rows_stop(rows_query *query);
// Writes as many whole rows as fit. Returns how many bytes, 0 after the last row, or ROWS_LARGER - n if the next row alone needs n,
// which is ROWS_LARGER itself if that is more than 2^30, the most that can be given.
int rows_next(rows_query *query, unsigned char *room, size_t size);

#define ROWS_LARGER (-(1 << 30))

// A file that is there, in which nothing can be changed. A name as in sqlite.org/uri.html, "file:" and the path, with what it says of nobody else using it. NULL if it can't be opened.
rows_db *rows_open_to_read(const char *uri);
