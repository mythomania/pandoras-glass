# Fonts

`lua/text/fonts.lua` decides which font draws a character, `lua/text/system_fonts.lua` knows the installed fonts and fontconfig's rules, and `lua/pdog/look*.lua` have the user's settings.

## Which font draws a character

For each grapheme cluster, the first that has glyphs for it:

1. `family` of the settings. The default is the system's: `sans-serif`, and for code `monospace`.
2. The fonts of `fallback_families`, in their order.
3. The system's fonts, by: whether colors (emoji) are wanted, the families that fontconfig prefers strongly for the user's families and the language, the languages that a font declares, the families that it prefers weakly, how much of the following text the font covers, weight and width.
4. `M PLUS 1p`, which comes with the program. It's also used if the system has no fonts at all, and can be chosen as `family` or in `fallback_families`. If it doesn't have the character either, the missing glyph of the first font.

**With nothing set, the system's own order applies.** General names (`sans-serif`, `serif`, `monospace`, `system-ui` and others that fontconfig knows) aren't fonts: fontconfig says which font they mean, which can depend on the language. So with a general name and no `fallback_families`, only the rules in 3 decide, for every character. A font that was chosen by them is kept for the following text of the same script if it has the characters, except that an emoji font isn't kept for spaces, digits and symbols without color. With `fallback_families`, the font that fontconfig names first for it is used as `family`, and the user's list comes after it.

What the user has named counts more than the language of the text. The program's font and those of a general name are skipped for a script where they're made for another language, such as a Japanese font for Chinese text.

With `family`, fontconfig is asked for the user's families, so its aliases apply, also for a family that isn't installed: its replacement is used, such as a font with the same widths for Helvetica.

## Settings

In every layer of `appearance` ([settings.md](settings.md)), later ones override earlier ones:

```toml
[appearance.default.font]
family = "Inter"
fallback_families = ["Noto Sans JP"]
opentype_features = { ss01 = 1 }

[appearance.by_type.text.code_font]
family = "~/fonts/Iosevka.ttc"
size_scale = 1.1

[appearance.by_type.interface.font]
weight = 500
```

- `font` is for everything, and `code_font` for code and other text that is fixed-width by default. It doesn't have to be fixed-width.
- `family`, and each entry of `fallback_families`: the name of an installed family, a general name, or the path of a font file (from `/` or `~/`; `#2` at the end is the third font in a collection).
- `size_scale` is a factor from 0.5 to 4, because fonts of the same size look differently large. The size of all text is `text_scale`, and zooming multiplies both.
- `weight`: 1 to 1000. The nearest one that the family has, or exactly that for variable fonts. Bold text is 700, or 200 more than the weight.
- `opentype_features`: OpenType features by their four letters; 0 turns one off. `variation_axes`: variation axes by their four letters. They belong to one font, so a layer that sets another `family` starts without those of the layers below.
- `by_type.interface` applies to what belongs to no file: toolbars, menus, names beside windows, search.
- A family that isn't installed, or a file that can't be read, is reported once and skipped.

While editing, the settings window offers the general names with the fonts they currently mean, the font of the program, and the installed families, each written in itself; for `code_font`, fixed-width ones come first. "Fixed-width only" leaves out the others. Typing goes to a name. A path is typed as the value. Everything that is drawn asks for the fonts of its window (`ui/user_preferences.lua`), so a change shows at once.

**Costs:** the installed fonts are read at each start, from a cache. Without the cache, the first window took 0.1 s longer (0.4 instead of 0.3 s, Ryzen 9 9900X). A changed setting only opens the fonts that it names. Whether a font has a character is kept, so for each further font in `fallback_families` a character costs one more lookup in a table.

## Which font was it?

"Show font" (command palette and menu) says for the character under the pointer, in any window of the program: the character, the font and its file, and why it was chosen: own list and position, font of the program, or the system, with the rule that decided.

## In a page

With nothing set, text has the browser's `system-ui` and code its `ui-monospace`, or else `monospace`: the defaults of the device that shows the page.

The page gets the settings of the computer that shares. The browser gets family, fallback, size, weight, features and axes as CSS. It can't use font files by path, only knows fonts that are installed on the device showing the page, chooses the fallback after the user's list by itself, and doesn't tell which font it drew a character with.

## Font files

TTF, OTF, TTC, WOFF and WOFF2 files open as a specimen (`lua/pdog/viewers/font.lua`): what the font says of itself, a sample text that can be changed, sliders for the axes of a variable font, and all characters by Unicode block. "Font", "Style" and "OpenType features" are beside the window.

- The file is read in a locked process (`lua/font/sandboxed_font_reader.lua`), with HarfBuzz and the program's own layout. It answers with numbers: glyphs, places and outlines. `lua/font/font_reader.lua` checks them, and the window draws them (`lua/font/view.lua`). The font never becomes one of the program's own.
- The sample is a sentence in a language that the font declares and covers (`lua/font/samples.lua`), or its first characters.
- The names of characters are in `data/unicode/names.txt.gz`, which `lua/unicode/from_ucd/character_names.lua` generates from the Unicode Character Database.
- WOFF2 files are compressed with Brotli, which `lua/brotli.lua` decompresses, in pieces too, as `lua/inflate.lua` does. Its dictionary is `data/brotli/dictionary.bin.gz`: `c/common/dictionary.bin` of https://github.com/google/brotli, 1.2.0. `lua/font/woff2.lua` undoes the transforms of the tables. No request asks for `br` yet: `lua/net/http.lua` asks for no compression.
- In folders, a font is shown with a few of its letters (`lua/font/font_thumbnail.lua`).

In a page, the browser draws all of it with the file itself, as a `FontFace` (`page/pdog/font_specimen.js`). The computer only says what the locked process has read (`lua/pdog/font_views.lua`): names, axes, features, blocks, the names of the characters that are seen, and the outlines of the letters for a preview. Browsers only show the first font of a collection, and fonts can't be installed from a page.

"Show metadata" lists all that the font says of itself, with its axes, styles, features and blocks as tables (`lua/font/font_metadata.lua`).

### Installing

"Install…" copies the file to `$XDG_DATA_HOME/fonts`, for this user only, and "Uninstall…" moves a file in that folder with the same content to the trash. Both ask first, name the file, and can be undone. Fonts installed for all users are never touched (`lua/pdog/installing_fonts.lua`).

- fontconfig searches that folder unless its configuration was changed, and notices a change by the folder's modification time, so `fc-cache` isn't run. Programs that are open look again after the configured interval (30 s by default), if they look again at all.
- On NixOS, the folder works in the same way: `/etc/fonts/fonts.conf` has it. Such a font isn't part of the system's configuration, so it isn't there on another computer with the same configuration.
- WOFF and WOFF2 files can't be installed, as they are for web pages, and most programs don't read them.
- Windows and macOS: not yet. Windows needs a copy in `%LOCALAPPDATA%\Microsoft\Windows\Fonts`, a value in `HKCU\Software\Microsoft\Windows NT\CurrentVersion\Fonts`, and a `WM_FONTCHANGE` message. macOS needs a copy in `~/Library/Fonts`.
