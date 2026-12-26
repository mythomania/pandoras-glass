// See data/c/rows/rows.h. tools/native.sh makes librows.so of this and SQLite.
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "sqlite3.h"

#pragma GCC visibility push(default)
#include "rows.h"
#pragma GCC visibility pop

#define MOST (1 << 30)

struct rows_db {
	sqlite3 *sqlite;
	const char *why; // what went wrong last, if it wasn't SQLite that said it
	int has_pairs;
};

struct rows_query {
	sqlite3_stmt *statement;
	int waiting; // whether it stands on a row that rows_next hasn't given yet
};

const char *rows_version(void) {
	return "rows-4";
}

static int start_pairs(void *context, const char **arguments, int count, Fts5Tokenizer **made) {
	(void)context, (void)arguments, (void)count;
	*made = (Fts5Tokenizer *)&start_pairs; // it needs nothing, and NULL would be an error
	return SQLITE_OK;
}

static void end_pairs(Fts5Tokenizer *made) {
	(void)made;
}

// Where the character after the one at `at` begins, for UTF-8; for anything else, somewhere after it, up to `length`.
static int after(const char *text, int at, int length) {
	do
		at++;
	while (at < length && (text[at] & 0xC0) == 0x80);
	return at;
}

static int cut_into_pairs(Fts5Tokenizer *made, void *context, int why, const char *text, int length,
                          int (*found)(void *, int, const char *, int, int, int)) {
	(void)made;
	int at = 0, next = length > 0 ? after(text, 0, length) : 0, result = SQLITE_OK;
	// One character alone is only looked for, as the beginning of a pair.
	if (length > 0 && next == length && why & FTS5_TOKENIZE_QUERY)
		result = found(context, 0, text, length, 0, length);
	while (!result && next < length) {
		int end = after(text, next, length);
		if (text[at] != '\n')
			result = found(context, 0, text + at, end - at, at, end);
		at = next;
		next = end;
	}
	return result == SQLITE_DONE ? SQLITE_OK : result;
}

// fts5.html, section 7.1: how a tokenizer is added.
static int add_pairs(sqlite3 *sqlite) {
	fts5_api *api = NULL;
	sqlite3_stmt *statement = NULL;
	fts5_tokenizer pairs = { start_pairs, end_pairs, cut_into_pairs };
	int result = sqlite3_prepare_v2(sqlite, "select fts5(?1)", -1, &statement, NULL);
	if (!result)
		result = sqlite3_bind_pointer(statement, 1, (void *)&api, "fts5_api_ptr", NULL);
	if (!result)
		sqlite3_step(statement);
	sqlite3_finalize(statement);
	return result ? result : api ? api->xCreateTokenizer(api, "pairs", NULL, &pairs, NULL) : SQLITE_ERROR;
}

rows_db *rows_open(const char *path) {
	rows_db *db = calloc(1, sizeof *db);
	if (!db)
		return NULL;
	if (sqlite3_open_v2(path, &db->sqlite, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_EXRESCODE, NULL)) {
		sqlite3_close(db->sqlite);
		free(db);
		return NULL;
	}
	// No statement can damage the file on purpose, such as through writable_schema.
	sqlite3_db_config(db->sqlite, SQLITE_DBCONFIG_DEFENSIVE, 1, NULL);
	return db;
}

void rows_close(rows_db *db) {
	sqlite3_close_v2(db->sqlite);
	free(db);
}

int rows_do(rows_db *db, const char *sql) {
	db->why = NULL;
	return -sqlite3_exec(db->sqlite, sql, NULL, NULL, NULL);
}

int rows_why(rows_db *db, unsigned char *room, size_t size) {
	const char *why = db->why ? db->why : sqlite3_errmsg(db->sqlite);
	size_t length = strlen(why);
	if (length > size)
		length = size;
	if (length > MOST)
		length = MOST;
	if (length)
		memcpy(room, why, length);
	return (int)length;
}

// Whether something other than spaces and comments is left, right or wrong.
static int is_statement(rows_db *db, const char *sql) {
	sqlite3_stmt *statement = NULL;
	while (*sql) {
		const char *rest;
		int result = sqlite3_prepare_v3(db->sqlite, sql, -1, 0, &statement, &rest);
		sqlite3_finalize(statement);
		if (result || statement)
			return 1;
		if (rest == sql)
			break;
		sql = rest;
	}
	return 0;
}

rows_query *rows_prepare(rows_db *db, const char *sql) {
	const char *rest;
	rows_query *query = calloc(1, sizeof *query);
	db->why = NULL;
	if (!query) {
		db->why = "out of memory";
		return NULL;
	}
	// Not in rows_open, as it reads the file, and what's wrong with that couldn't be said there.
	int result = db->has_pairs ? SQLITE_OK : add_pairs(db->sqlite);
	db->has_pairs = !result;
	if (!result)
		result = sqlite3_prepare_v3(db->sqlite, sql, -1, SQLITE_PREPARE_PERSISTENT, &query->statement, &rest);
	if (!result && !query->statement)
		db->why = "no statement";
	else if (!result && is_statement(db, rest))
		db->why = "more than one statement";
	if (result || db->why) {
		sqlite3_finalize(query->statement);
		free(query);
		return NULL;
	}
	return query;
}

void rows_end(rows_query *query) {
	sqlite3_finalize(query->statement);
	free(query);
}

int rows_columns(rows_query *query) {
	return sqlite3_column_count(query->statement);
}

static int give(sqlite3_stmt *statement, const unsigned char *values, size_t length) {
	size_t at = 0;
	for (int i = 1; at < length; i++) {
		int kind = values[at++], result;
		if (kind == 0) {
			result = sqlite3_bind_null(statement, i);
		} else if (kind == 1 || kind == 2) {
			int64_t whole;
			double number;
			if (length - at < 8)
				return SQLITE_MISUSE;
			memcpy(&whole, values + at, 8);
			memcpy(&number, values + at, 8);
			at += 8;
			result = kind == 1 ? sqlite3_bind_int64(statement, i, whole) : sqlite3_bind_double(statement, i, number);
		} else if (kind == 3 || kind == 4) {
			uint32_t size;
			if (length - at < 4)
				return SQLITE_MISUSE;
			memcpy(&size, values + at, 4);
			at += 4;
			if (size > length - at)
				return SQLITE_MISUSE;
			result = kind == 3 ? sqlite3_bind_text64(statement, i, (const char *)values + at, size, SQLITE_TRANSIENT, SQLITE_UTF8)
			                   : sqlite3_bind_blob64(statement, i, values + at, size, SQLITE_TRANSIENT);
			at += size;
		} else {
			return SQLITE_MISUSE;
		}
		if (result)
			return result;
	}
	return SQLITE_OK;
}

// To the next row. Resetting ends the reading, so nothing is held on to after the last one.
static int step(rows_query *query) {
	int result = sqlite3_step(query->statement);
	query->waiting = result == SQLITE_ROW;
	if (!query->waiting)
		sqlite3_reset(query->statement);
	return query->waiting ? 1 : result == SQLITE_DONE ? 0 : -result;
}

int rows_ask(rows_query *query, const unsigned char *values, size_t length) {
	query->waiting = 0;
	sqlite3_reset(query->statement);
	sqlite3_clear_bindings(query->statement);
	int result = give(query->statement, values, length);
	return result ? -result : step(query);
}

void rows_stop(rows_query *query) {
	query->waiting = 0;
	sqlite3_reset(query->statement);
}

static size_t size_of_row(sqlite3_stmt *statement, int columns) {
	size_t size = 0;
	for (int i = 0; i < columns; i++) {
		int type = sqlite3_column_type(statement, i);
		size += type == SQLITE_NULL ? 1 : type == SQLITE_INTEGER || type == SQLITE_FLOAT ? 9 : 5 + (size_t)sqlite3_column_bytes(statement, i);
	}
	return size;
}

static unsigned char *write_row(sqlite3_stmt *statement, int columns, unsigned char *to) {
	for (int i = 0; i < columns; i++) {
		int type = sqlite3_column_type(statement, i);
		if (type == SQLITE_NULL) {
			*to++ = 0;
		} else if (type == SQLITE_INTEGER) {
			int64_t whole = sqlite3_column_int64(statement, i);
			*to++ = 1;
			memcpy(to, &whole, 8);
			to += 8;
		} else if (type == SQLITE_FLOAT) {
			double number = sqlite3_column_double(statement, i);
			*to++ = 2;
			memcpy(to, &number, 8);
			to += 8;
		} else {
			// Text first, as this may convert it, and then its length.
			const void *bytes = type == SQLITE_TEXT ? (const void *)sqlite3_column_text(statement, i) : sqlite3_column_blob(statement, i);
			uint32_t size = bytes ? (uint32_t)sqlite3_column_bytes(statement, i) : 0;
			*to++ = type == SQLITE_TEXT ? 3 : 4;
			memcpy(to, &size, 4);
			to += 4;
			if (size)
				memcpy(to, bytes, size);
			to += size;
		}
	}
	return to;
}

int rows_next(rows_query *query, unsigned char *room, size_t size) {
	int columns = sqlite3_column_count(query->statement);
	unsigned char *to = room;
	if (size > MOST)
		size = MOST;
	while (query->waiting) {
		size_t needed = size_of_row(query->statement, columns);
		if (needed > size - (size_t)(to - room)) {
			if (to > room)
				break;
			return needed > MOST ? ROWS_LARGER : ROWS_LARGER - (int)needed;
		}
		to = write_row(query->statement, columns, to);
		int result = step(query);
		if (result < 0)
			return result;
	}
	return (int)(to - room);
}

rows_db *rows_open_to_read(const char *uri) {
	rows_db *db = calloc(1, sizeof *db);
	if (!db)
		return NULL;
	if (sqlite3_open_v2(uri, &db->sqlite, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_EXRESCODE, NULL)) {
		sqlite3_close(db->sqlite);
		free(db);
		return NULL;
	}
	sqlite3_db_config(db->sqlite, SQLITE_DBCONFIG_DEFENSIVE, 1, NULL);
	return db;
}
