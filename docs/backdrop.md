# What is behind a surface

A design; nothing of it is built yet. Today `blur` in `look.json` is true or false. On the desktop it says whether the compositor blurs behind our windows, and in the page a fixed `blur(16px)` is always on.

## An effect with a kind and values

`behind` already says what is behind transparent pictures, so the new setting is called `backdrop`: a list of effects that are applied one after another to what lies behind a surface, before the surface's own color is drawn on it.

```json
{ "all": {
  "backdrop": {
    "window": [],
    "menu": [{ "kind": "blur", "radius": 12 }, { "kind": "color", "saturation": 1.4 }, { "kind": "noise", "amount": 0.02 }]
  } } }
```

- **Surfaces** are those of `opacity`: `window`, `finder`, `menu`, `marking` and `small`. A list directly in `backdrop` is for all of them; what isn't named follows the same rule as for `opacity`, so `marking` is as `menu`. As usual it can be set for everything, a type or one thing, and a later layer replaces the list of a surface as a whole.
- **An empty list** means no effect. Without the setting it stays as now: the desktop decides, and there's no blur where the background is fully transparent.
- **Tint** isn't an effect of its own: that's the surface's color with its `opacity`.

| Kind | Values | |
|---|---|---|
| `blur` | `radius` (logical pixels), `method`: `gaussian`, `box` or `dual`; `passes` for the last two | `gaussian` is exact and the default. `dual` (halving and enlarging again) is what compositors do; it's cheaper for a large radius and slightly blocky when something moves |
| `color` | `saturation`, `brightness`, `contrast`; 1 is unchanged | |
| `noise` | `amount`, 0 to 1 | hides steps in smooth gradients. The pattern is fixed to the surface, so it doesn't flicker |
| `glass`, `fisheye`, … | `amount` | the lenses of `lua/lens/kinds`, stretched over the surface instead of a circle |

A kind is a file in `lua/backdrop/kinds/`, similar to a lens: `id`, `label`, its values with least, most and usual (from which `look_described.lua` makes the settings), `reach(values)` (how far around a point it reads), `draw` for our own drawing, and optionally `css(values)` and `asks(values)`, which say what a page or a compositor can do of it. Another kind is another file.

**`blur: true` and `false` keep working.** `false` is the same as `"backdrop": []`. `true` is `[{ "kind": "blur" }]`: the usual blur of whoever draws. If both are in the same layer, `backdrop` counts.

## Who draws it, and what is possible there

| What is behind | Drawn by | Possible |
|---|---|---|
| Our own content: lenses, panels and menus inside a window, small previews, later our own compositor | us | everything |
| Windows and dialogs in the page | the browser | `blur` with its radius (always Gaussian) and `color`, as `backdrop-filter`. `noise` as a picture over it. Not `method`, `passes` or lenses |
| Other programs' windows: KDE | KWin | blur on or off (`org_kde_kwin_blur`); contrast, intensity and saturation (`org_kde_kwin_contrast`). The blur's strength is in KDE's settings |
| Hyprland | the compositor | on or off per surface (`ext-background-effect-v1`, or the rule `no_blur`), and `xray`: only the wallpaper and what is on the bottom layers is behind. Size, passes, noise, contrast and saturation are only in its settings, for all windows |
| Others with `ext-background-effect-v1` | the compositor | on or off |
| SwayFX | the compositor | on or off per window by its commands. Radius, passes, noise, brightness, contrast and saturation for all windows |
| Sway, GNOME, Windows as built | | nothing |

**We never change the settings of the compositor.** They're the user's, and they apply to all programs. The settings window can say where they are.

**What can't be honored is said, not ignored silently.** Whoever draws a surface answers for each effect and value: honored, or not and why. In the settings window it's a note at the value: "Not used for windows here: Hyprland decides how strong the blur is." or "Not used in web pages." The value stays in the file, since it holds elsewhere. If only a part is possible, that part is done.

## Costs

- **What we draw is kept.** The result is a picture under the surface, together with what it was made from: the version of the content behind it, the place, the size, and the values. If all are the same, it's drawn again without computing anything. That holds for a caret that blinks in the surface, or a button that lights up there.
- **If something behind changes,** only what lies within `reach` of the changed part is computed again. The drawing of a window already knows these parts.
- **If the surface moves,** the kept picture can't be moved with it, but the blurred content can be reused: the content behind is blurred with a margin around the surface, and only the strips that newly come into view are computed.
- **On the processor, a moving blur is less sharp:** it's computed at a quarter of the resolution, and exactly as soon as nothing moves. A large radius isn't visibly different at that size. Without a graphics card nothing larger than a menu should be blurred while it moves; that has to be measured before the limits are set.
- **An empty list costs nothing:** no copy of the background is made. Neither is one if the surface is opaque.
- **Something needs a floor:** a film behind a blurred panel changes with each picture, so the panel is computed with each one. If that takes too long, the panel gets every second picture, never the film.

## What it touches

- `contrast.blurred` (when text gets an outline) needs to know whether something is blurred. It asks whoever draws the surface, as `is_blurred` does now, and `blur` with a radius under 4 doesn't count.
- `draw.list` gets one operation, `behind(box, effects)`, which reads what was drawn before it. The painters for the processor and the card implement it; it's the filter that docs/screens.md left out.
- The page's fixed `backdrop-filter` becomes a variable that is set from the look, so that no blur is possible there too.

## Open questions

- **What is the page to do without the setting?** Today it blurs with 16 px. Suggestion: keep that, as long as `blur` isn't `false`.
- **`xray` on Hyprland:** is it wanted as a value of its own (`"see": "desktop"` or `"everything"`), or left to the user's Hyprland settings? Suggestion: leave it out until somebody asks.
