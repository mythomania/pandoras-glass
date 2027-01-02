# Fonts

`lua/text/fonts.lua` decides which font draws a character, and `lua/text/system_fonts.lua` reads the installed fonts and fontconfig's rules.

## Which font draws a character

For each grapheme cluster, the first of these that has the glyphs:

1. The `family` setting. Without it, the system's `sans-serif`, or `monospace` for code.
2. The `fallback_families` setting, in order.
3. All system fonts, ranked by: color or not (emoji), the families that fontconfig prefers strongly, the languages that a font declares, the families that it prefers
   weakly, how much of the following text it covers, and weight and width.
4. `M PLUS 1p`, which comes with the app.

- **With nothing set, the system's own order applies.** General names (`sans-serif`, `monospace`, `system-ui`, …) aren't fonts: which font they mean is up to
  fontconfig and can depend on the language. So with a general name and no fallbacks, only rule 3 decides, for every character.
- A font that rule 3 chose is kept for the following text of the same script, except that an emoji font isn't kept for characters without color.
- What the user named counts more than the language of the text. Other fonts of the list are skipped for a script if they're made for another language, such as a
  Japanese font for Chinese text.
- fontconfig's aliases apply to the user's families, also to one that isn't installed (for example a replacement for Helvetica with the same widths).

## Settings

`font` and `code_font` in the layers of `appearance` ([settings.md](settings.md)), as defined in `lua/pdog/settings_schema.lua`. `code_font` doesn't have to be
fixed-width. OpenType features and variation axes belong to one font, so a layer that sets another `family` drops those of the layers below.

## In a web page

The page gets the settings of the computer that shares, and the browser applies them as CSS. The browser can't use a font file by path, only knows the fonts of the
device that shows the page, picks the fallbacks after the user's list itself, and doesn't say which font drew a character. With nothing set, it uses its `system-ui`
and `ui-monospace`.

## Font files

Font files are untrusted, so they're read in a sandboxed process (`lua/font/sandboxed_font_reader.lua`), which answers only with numbers that
`lua/font/font_reader.lua` checks. An opened font never becomes one of the app's own fonts. In a web page the browser draws the file itself; browsers only show the
first font of a collection.

The Brotli dictionary in `data/brotli/` is `c/common/dictionary.bin` of <https://github.com/google/brotli> 1.2.0.

## Installing

Fonts are installed for the current user only, in `$XDG_DATA_HOME/fonts`; fonts of all users are never touched.

- fontconfig notices the change by the folder's modification time, so `fc-cache` isn't run. Running programs see it after fontconfig's rescan interval (30 s by
  default), if they look again at all.
- On NixOS this works too (`/etc/fonts/fonts.conf` includes the folder), but the font isn't part of the system configuration.
- WOFF and WOFF2 can't be installed, as most programs don't read them.
- Windows and macOS aren't built. Windows needs a copy in `%LOCALAPPDATA%\Microsoft\Windows\Fonts`, a value in `HKCU\Software\Microsoft\Windows NT\CurrentVersion\Fonts`
  and a `WM_FONTCHANGE` message; macOS a copy in `~/Library/Fonts`.
