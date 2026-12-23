/* What libxkbcommon makes of a keymap, for keymap_conformance.lua:
 *
 *   keymap_reference <layout> <variant> <options> <keymap-out>
 *
 * Compiles the layout from the system's xkeyboard-config, writes the keymap
 * as text (what a compositor sends) to <keymap-out>, and prints for every key
 * that is in it one line per layout: "<keycode> <layout> <repeats>" and, for
 * each of the 256 states of the eight real modifiers, " <keysym>,<keysym>..."
 * of the level it selects, first held down and then locked.
 *
 * Built with: cc keymap_reference.c $(pkg-config --cflags --libs xkbcommon) */
#include <stdio.h>
#include <stdlib.h>
#include <xkbcommon/xkbcommon.h>

int main(int argc, char **argv) {
	if (argc != 5) return 2;
	struct xkb_context *ctx = xkb_context_new(XKB_CONTEXT_NO_FLAGS);
	struct xkb_rule_names names = { "evdev", "pc105", argv[1], argv[2], argv[3] };
	struct xkb_keymap *map = xkb_keymap_new_from_names(ctx, &names, XKB_KEYMAP_COMPILE_NO_FLAGS);
	if (!map) return 1;
	char *text = xkb_keymap_get_as_string(map, XKB_KEYMAP_FORMAT_TEXT_V1);
	FILE *out = fopen(argv[4], "w");
	fputs(text, out);
	fclose(out);
	struct xkb_keymap *again = xkb_keymap_new_from_string(ctx, text, XKB_KEYMAP_FORMAT_TEXT_V1,
		XKB_KEYMAP_COMPILE_NO_FLAGS);
	struct xkb_state *state = xkb_state_new(again);
	for (xkb_keycode_t key = xkb_keymap_min_keycode(again); key <= xkb_keymap_max_keycode(again); key++) {
		if (!xkb_keymap_num_layouts_for_key(again, key)) continue;
		for (xkb_layout_index_t layout = 0; layout < xkb_keymap_num_layouts(again); layout++) {
			printf("%u %u %d", key, layout, xkb_keymap_key_repeats(again, key));
			for (int how = 0; how < 2; how++)
				for (xkb_mod_mask_t mods = 0; mods < 256; mods++) {
					xkb_state_update_mask(state, how ? 0 : mods, 0, how ? mods : 0, 0, 0, layout);
					const xkb_keysym_t *syms;
					int n = xkb_state_key_get_syms(state, key, &syms);
					putchar(' ');
					for (int i = 0; i < n; i++) printf("%s%x", i ? "," : "", syms[i]);
				}
			putchar('\n');
		}
	}
	return 0;
}
