// Replaces lua/ui/text_field_renderer.lua in a page, where the browser edits text and provides the keyboard shortcuts and the menu.

/**
 * @param {unknown} _field
 * @returns {{ id: string, label: string, run: () => void }[]}
 */
export function list_available_commands(_field) {
	return [];
}
