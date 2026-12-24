/* A library that has everything that core.lua handles, and that checks how it is used: see victim.c. */
typedef struct v_box v_box_t;
typedef struct v_group v_group_t;
typedef struct v_hooks v_hooks_t;
typedef _Bool v_bool_t;

typedef struct { int weight; float share; unsigned char kind; } v_item_t;
typedef struct { char text[4]; } v_label_t;
/* As `struct iovec`. */
typedef struct { unsigned char *bytes; unsigned long size; } v_slice_t;

typedef int (*v_visit_t)(v_box_t *box, unsigned index, void *data);
typedef void (*v_note_t)(const char *text, const v_item_t *items, unsigned count, void *data);

/* Boxes hold references to memory that isn't theirs. They count who has them. */
v_box_t *v_box_create(const unsigned char *bytes, unsigned length);
v_box_t *v_box_copy(const unsigned char *bytes, unsigned length);
void v_box_destroy(v_box_t *box);
v_box_t *v_box_empty(void);
unsigned v_box_sum(v_box_t *box);
const unsigned char *v_box_bytes(v_box_t *box, unsigned *length);
v_bool_t v_box_fill(v_box_t *box, unsigned char *out, unsigned *length);
int v_box_first(v_box_t *box, unsigned *first, unsigned *last);
const char *v_box_name(v_box_t *box);
/* One that belongs to the box, or NULL. */
v_box_t *v_box_inner(v_box_t *box);

/* Groups keep boxes. */
v_group_t *v_group_create(void);
void v_group_destroy(v_group_t *group);
v_bool_t v_group_add(v_group_t *group, v_box_t *box);
v_box_t *v_group_get(v_group_t *group, unsigned index);
v_box_t *v_group_peek(v_group_t *group, unsigned index);
unsigned v_group_count(v_group_t *group);
/* The sum of another box, after the first one of the group is gone. */
unsigned v_group_drop_first(v_group_t *group, v_box_t *other);
int v_group_finish(v_group_t *group);
/* Adds a box that the group makes itself. */
v_bool_t v_group_grow(v_group_t *group);
/* These two are NULL while the group is empty. */
const v_item_t *v_group_item(v_group_t *group);
const char *v_group_label(v_group_t *group);

/* Hooks keep callbacks. */
v_hooks_t *v_hooks_create(void);
void v_hooks_destroy(v_hooks_t *hooks);
void v_hooks_on_visit(v_hooks_t *hooks, v_visit_t visit, void *data);
void v_hooks_on_note(v_hooks_t *hooks, v_note_t note, void *data);
int v_hooks_run(v_hooks_t *hooks, v_group_t *group, unsigned rounds);

/* Plain memory. */
long v_items_sum(const v_item_t *items, unsigned count);
void v_items_fill(v_item_t *items, unsigned count);
void v_add(float *to, const float *from, unsigned count);
long v_gather(const v_slice_t *slices, unsigned count);
long v_scatter(const v_slice_t *slices, unsigned count, int value);
int v_flags(unsigned flags, int mode, float share);

/* Fills the text without an end; and how long it is, up to the end. */
void v_label_fill(v_label_t *label);
unsigned v_label_size(const v_label_t *label);

/* Says it wrote more than there was room for. */
void v_lie(unsigned char *out, unsigned *length);

const char *v_version(void);

/* Never returns. */
__attribute__((noreturn)) void v_stop(void);

/* For the tests: how many objects there are. */
unsigned v_alive(void);
