# Sound packs for keys

The user, on the packs of Mechvibes, a program that plays the sounds of a mechanical keyboard while one types: "we should recognize those just like vsixs". The rest here was concluded by an LLM.

## What is built

- **A pack opens as a page** (`pdog/ways/sound_pack.lua`), whether it's a folder or a ZIP: name, author, icon, how many keys have a sound, what is wrong with it, and a keyboard. A key that is pressed in the window, or clicked, sounds, also
  when it's let go where the pack has a sound for that. "Show files" leads to the files, and "Show as sound pack" back.
- **Keys play there instead of doing something**, so Delete doesn't move the pack to the trash. Tab, Escape, the menu key, Shift+F10 and everything with Ctrl, Alt or Super keep their meaning.
- **Only keys in that window** are heard. When it loses the keyboard, what still sounds ends, and no key counts as held. Listening while other programs have the keyboard isn't built.
- **The assistant's choices**, not the user's: that the folder of a pack opens as the page first, and not as a folder that offers the page; and that a ZIP with the pack inside a folder is recognized as well.
- **Not built:** the slightly different pitch each time that a pack can ask for (`random_pitch`; the page says so), shipping a pack, installing one into Mechvibes. A mouse pack opens too: its buttons are below the keyboard and are clicked.

## How a pack is recognized

It has no ending of its own. For each folder that is opened, and each file that begins as a ZIP and that nothing else shows, `config.json` is looked up at the top. It's read if it isn't longer than 1 MiB, and only parsed if it has the names of the
fields that one of the formats needs (`mechvibes_pack.may_be_pack`). A folder on another computer costs one more question to it.

A ZIP is also a pack if there is exactly one folder at its top with such a `config.json` in it. `__MACOSX`, which macOS adds, doesn't count, as in Mechvibes. Which folder that could be is read from the first 4 KB of the ZIP, which name its first files
(`key_sounds/zip_beginning.lua`), and only if a pack's `config.json` is in it, the archive is listed: that takes 0.7 to 1.3 s for one with 20,000 entries at the top. So it isn't recognized if larger files at the top come before the folder in the ZIP.
Mechvibes takes a `config.json` in any folder; one that lies deeper opens as an archive here, and the folder in it as the pack.

Measured for what is no pack: 0.2 to 1.6 ms for a folder on the disk, also with 20,000 files in it, and 3 to 4 ms with a `config.json` of 900 KB. A small ZIP opens in 17 to 24 ms with the question and in 16 to 21 ms without it, as its list of files is
kept for the archive's own view. Looking into its only folder adds up to 1 ms for what has no `config.json` there, also with 20,000 entries, and about 2 ms for a pack. A folder on another computer wasn't measured.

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

**Where a sound begins** is exact to the sample in WAV, FLAC, Ogg Vorbis, Opus and MP3, at the beginning of a file and after a jump in it: files with bursts at known times were encoded with FFmpeg and compared with what the keys get. An encoder puts
some silence before an MP3 (25 ms with LAME at 44.1 kHz) and says so in the file; the decoder takes it away. If the file doesn't say it, nobody can know, and all is that much later.

Mechvibes 3 leaves that silence in: it decodes with Symphonia 0.5.4, whose `enable_gapless` is off unless asked for (`soundpack_loader.rs`; read, not run). So it plays such an MP3 25 ms earlier in the file than here. The times in its own packs fit
the file without the silence: in `vibrate.mp3` the sounds begin at 100 and 370 ms without it and at 125 and 395 ms with it, and the pack says 99 and 368. So it stays as it is here.

A pack comes from a stranger. Paths that lead out of it are refused before anything is looked up, and links aren't followed. The decoder runs in the locked process that films have. Limits: 64 MB for a file, 10 s for a sound, 64 MB of memory for all sounds of
a pack, 20 s for decoding a file and 60 s for all. What is left out is listed in the page, as are wrong times.

Measured in a headless Sway with a private PulseAudio, on 61 presses, some after a rest of 25 s and 52 of them 60 ms apart: from just before a virtual keyboard sent the key to the moment when the output took the first samples, the median is 5 ms and
95 % are below 11 ms. The first key in a window took 55 to 77 ms: 70 ms of that is the table of compose sequences, which each window reads at its first key (16 ms in a second window), also without a pack.
Not in it: the way from a real keyboard to the compositor, and what comes after: the sound server, which is asked to keep 50 ms of a short sound, its mixing, and the device.

Tried with packs from Mechvibes' repository (CC BY 4.0). They are all of the second format with one file, Ogg or MP3; the first format and a file for each key were tried with packs made of the same sounds. A recording from the sound server was
compared with the part that the pack names. A null sink's monitor loses up to 10 ms at the start of a sound, also with `paplay`; a pipe sink doesn't.

Not measured or tried: a real keyboard and speakers, GNOME, Hyprland, Windows. Windows says neither which key it was nor when it's let go, so there the key is found by what it types, as on a US keyboard, and only a click has the sound for letting go.
Beside a folder, in its preview, a pack can only be clicked. The app's web page has no such view; its list of Ways shows a pack as the folder or archive that it is.
