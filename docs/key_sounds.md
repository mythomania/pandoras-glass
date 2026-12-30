# Sound packs for keys

The user, on the packs of Mechvibes, a program that plays the sounds of a mechanical keyboard while one types: "we should recognize those just like vsixs". The rest here was concluded by an LLM.

## What is built

- **A pack opens as a page** (`pdog/ways/sound_pack.lua`), whether it's a folder or a ZIP: name, author, icon, how many keys have a sound, what is wrong with it, and a keyboard. A key that is pressed in the window, or clicked, sounds, also
  when it's let go where the pack has a sound for that. "Show files" leads to the files, and "Show as sound pack" back.
- **Keys play there instead of doing something**, so Delete doesn't move the pack to the trash. Tab, Escape, the menu key, Shift+F10 and everything with Ctrl, Alt or Super keep their meaning.
- **Only keys in that window** are heard. Listening while other programs have the keyboard isn't built.
- **Not built:** the slightly different pitch each time that a pack can ask for (`random_pitch`; the page says so), shipping a pack, installing one into Mechvibes. A mouse pack opens too: its buttons are below the keyboard and are clicked.

## How a pack is recognized

It has no ending of its own. For each folder that is opened, and each file that begins as a ZIP and that nothing else shows, `config.json` is looked up at the top. It's read if it isn't longer than 1 MiB, and only parsed if it has the names of the
fields that one of the formats needs (`mechvibes_pack.may_be_pack`). A folder on another computer costs one more question to it. Mechvibes itself takes a `config.json` in any folder of a ZIP; here such a ZIP opens as an archive, and the folder in it
as the pack.

Measured for what is no pack: 0.2 to 1.6 ms for a folder on the disk, also with 20,000 files in it, and 3 to 4 ms with a `config.json` of 900 KB. A small ZIP opens in 17 to 24 ms with the question and in 16 to 21 ms without it, as its list of files is
kept for the archive's own view. A folder on another computer wasn't measured.

## The two formats

Read in <https://github.com/hainguyents13/mechvibes> (MIT) at commit `a39e0b8a224cdcd7b66979fcd3fe12c76222bfe2`. The second is described in `docs/soundpack-config-v2.md` there. For the first no description was found; what is said of it is what
`src/utils/config_converter.rs` does with it.

| | First | Second |
|---|---|---|
| Which it is (`soundpack_validator.rs`) | `config_version` 1, or none with `defines` and `sound` | `config_version` 2, a number or a text, with `definitions` or `defs` |
| Keys | `defines`, by the numbers of iohook, in decimal | `definitions`, by the names of W3C's `KeyboardEvent.code`; for a mouse `MouseLeft` and so on |
| One file for all | `key_define_type` "single": the file `sound`, and for each key `[start, length]` in ms | `definition_method` "single": the file `audio_file`, and for each key `timing`: `[[start, end], …]` in ms |
| A file for each key | "multi": for each key the name of its file, which is played whole; `null`, "" and "null": none | "multi": for each key `audio_file`, else the pack's; without `timing` it's played whole |
| Letting go | the number with a 0 before it, which Mechvibes uses in packs for a mouse | the second pair of `timing`. With more than two, Mechvibes plays nothing |
| Several recordings | no | `variants`, only with one file and not for a mouse. The last one isn't repeated, with four or more the last two |
| Loudness | no | `options.recommended_volume`, 0 to 2 |

Different from Mechvibes: it converts a pack of the first format without `sound` by taking any sound file in the folder. Here the page says that no file is named.

## Playing

`key_sounds/decoded_sounds.lua` decodes what the keys use when the pack is opened, each part once, and `key_sounds/typed_sounds.lua` plays it from memory through the app's sound output, up to 32 at once; another one ends the oldest.

A pack comes from a stranger. Paths that lead out of it are refused before anything is looked up, and links aren't followed. The decoder runs in the locked process that films have. Limits: 64 MB for a file, 10 s for a sound, 64 MB of memory for all sounds of
a pack, 20 s for decoding a file and 60 s for all. What is left out is listed in the page, as are wrong times.

Measured in a headless Sway with a private PulseAudio, on 61 presses, some after a rest of 25 s and 52 of them 60 ms apart: from just before a virtual keyboard sent the key to the moment when the output took the first samples, the median is 5 ms and
95 % are below 11 ms. The first key in a window took 55 to 77 ms: 70 ms of that is the table of compose sequences, which each window reads at its first key (16 ms in a second window), also without a pack.
Not in it: the way from a real keyboard to the compositor, and what comes after: the sound server, which is asked to keep 50 ms of a short sound, its mixing, and the device.

Not measured or tried: a real keyboard and speakers, GNOME, Hyprland, Windows. Windows says neither which key it was nor when it's let go, so there the key is found by what it types, as on a US keyboard, and only a click has the sound for letting go.
Beside a folder, in its preview, a pack can only be clicked. The app's web page has no such view; its list of Ways shows a pack as the folder or archive that it is.
