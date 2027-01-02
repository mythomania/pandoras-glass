# Sound packs for keys

Mechvibes is a program that plays the sounds of a mechanical keyboard while one types. The user, on its sound packs: "we should recognize those just like vsixs".
The rest was decided by an LLM, including that a pack's folder opens as the pack first, not as a folder that offers it.

A pack opens as a page with a keyboard (`lua/pdog/viewers/sound_pack.lua`). It only sounds while that window has the keyboard; listening while other programs have
it isn't built. Also not built: `random_pitch` (the page says so), shipping a pack with the app, and installing one into Mechvibes.

## Recognition

A pack has no file extension, so every folder that is opened, and every ZIP that nothing else shows, is checked for `config.json`.

A ZIP also counts if its only top-level folder has the `config.json`. Listing a large archive takes about a second, so that folder is first guessed from the first
4 KB of the ZIP (`lua/key_sounds/zip_beginning.lua`). So the pack isn't recognized if large top-level files come before the folder. Mechvibes takes a `config.json`
at any depth; here a deeper one opens as an archive, and its folder as the pack.

## The two formats

From <https://github.com/hainguyents13/mechvibes> (MIT) at commit `a39e0b8a224cdcd7b66979fcd3fe12c76222bfe2`. Format 2 is documented there in
`docs/soundpack-config-v2.md`. Format 1 isn't documented; what's here is what `src/utils/config_converter.rs` does with it.

| | Format 1 | Format 2 |
|---|---|---|
| Told apart by (`soundpack_validator.rs`) | `config_version` 1, or none with `defines` and `sound` | `config_version` 2, number or text, with `definitions` or `defs` |
| Keys | `defines`, by iohook's numbers, in decimal | `definitions`, by W3C `KeyboardEvent.code` names; mouse buttons are `MouseLeft` and so on |
| One file for all keys | `key_define_type` "single": file `sound`, per key `[start, length]` in ms | `definition_method` "single": file `audio_file`, per key `timing`: `[[start, end], …]` in ms |
| A file per key | "multi": per key a file name, played whole; `null`, "" and "null" mean none | "multi": per key `audio_file`, else the pack's; without `timing` played whole |
| Sound on release | the key's number with a 0 in front, which Mechvibes uses in mouse packs | the second pair of `timing`. With more than two pairs Mechvibes plays nothing |
| Several recordings per key | no | `variants`, only with one file and not for mouse buttons |
| Loudness | no | `options.recommended_volume`, 0 to 2 |

Mechvibes converts a format 1 pack without `sound` by taking any sound file in the folder. We report that no file is named.

## Playing

- The MP3 encoder's delay (25 ms with LAME at 44.1 kHz) is removed, as the file states it. Mechvibes 3 keeps it (Symphonia 0.5.4 with `enable_gapless` off; read in
  `soundpack_loader.rs`, not run), so it plays such a file 25 ms earlier than we do. We keep ours: the times in Mechvibes' own packs fit the file without the delay
  (`vibrate.mp3`: sounds begin at 100 and 370 ms without it, at 125 and 395 ms with it; the pack says 99 and 368).
- WAV, FLAC, Ogg Vorbis, Opus and MP3 were checked to be exact to the sample, from the start and after seeking.
- From key press to the first samples reaching the output: median 5 ms, 95% under 11 ms (headless Sway, private PulseAudio, virtual keyboard). The first key in a
  window takes 55 to 77 ms, mostly because the window reads the compose table then.
- Windows reports neither which physical key was pressed nor releases, so there a key is found by what it types, as on a US keyboard, and only a click plays the
  release sound.
- Not tried: a real keyboard and speakers, GNOME, Hyprland, Windows. Format 1 and one file per key were only tried with packs made from format 2 ones.
