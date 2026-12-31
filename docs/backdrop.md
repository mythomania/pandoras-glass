# What is behind a surface

`backdrop_effects` in the settings is a list of effects that are applied one after another to what lies behind a translucent surface, before the surface's own color is drawn on it. (`transparent_picture_background` is something else: what is behind transparent pictures.)

```toml
[appearance.default.backdrop_effects]
window = []
menu = [{ kind = "blur", radius = 12 }, { kind = "color", saturation = 1.4 }, { kind = "noise", amount = 0.02 }]
```

- **Surfaces** are `window`, `search_window` (the command palette), `menu` (menus and the controls beside a window), `marking_menu` and `panel` (what opens over a window's content: the panels for sorting and filtering, suggestions and explanations while typing). `marking_menu` is as `menu` if it isn't set, and `panel` as `marking_menu`. The same holds for their `opacity`. Edges and text previews in folders have an opacity, but no effects.
- As usual it can be set for everything, a type or one thing. A later layer replaces the list of a surface as a whole.
- **An empty list** means no effect. If nothing is set, windows and the command palette are blurred where the desktop can do that, unless their opacity is 0, and menus have no effect.
- **Behind an opaque surface** nothing is calculated.
- **Tint** isn't an effect of its own: that's the surface's color with its `opacity`.
- **For all surfaces at once** there is `default`, as in the other tables of this kind ([settings.md](settings.md)): `backdrop_effects = { default = [] }` turns off all effects.

| Kind | Values | |
|---|---|---|
| `blur` | `radius` (logical pixels, the standard deviation as in CSS; 16 if not set), `method`: `gaussian` (usual), `box` or `dual`; `passes` for the last two | `dual`, making the content smaller and larger again, is what compositors do; it's cheaper for a large radius |
| `color` | `brightness`, `contrast`, `saturation`; 1 is unchanged | |
| `noise` | `amount`, 0 to 1; 0.04 if not set | hides steps in smooth gradients. The pattern is fixed to the surface |
| `glass`, `fisheye`, `magnifier`, `gravity` | `amount` | the lenses of `lua/lens/kinds`, stretched over the surface |

A kind is a file in `lua/backdrop/effect_types/` (`backdrop.effect_interface` has the fields) and an entry in `effects.KINDS`; the settings window takes its values from there. Each lens is a kind by itself.

## Who draws it

| What is behind | Drawn by | Used |
|---|---|---|
| Our own window, behind its menus, controls and panels | us (`lua/backdrop/backdrop_renderer.lua`) | everything |
| Other windows, behind our windows and the command palette | the compositor | whether there's a blur in the list. Its strength is in the compositor's settings |
| What is behind windows, the command palette, menus and panels in the page | the browser, by `backdrop-filter`; the noise is a picture (`lua/browser_client/backdrop.lua`) | `blur` with its radius (always Gaussian), `color` and `noise`, which always comes last. Not the lenses: only Chromium can distort what is behind an element |

- **Menus and panels are surfaces of their own (popups) over the window's.** So the effect is drawn into the window, below them, where a background is (`ground` in `ui.elements`). Where a popup extends past the window, what is there belongs to other programs. If the list has a blur, the compositor is asked to blur that part (`popup:blur`), and only that, so that nothing is blurred twice. Hyprland does so if its `decoration:blur:popups` is on, which it isn't by default.
- **The compositor's settings are never changed.** They're the user's, and they apply to all programs.
- **The settings window says what isn't used,** at the value, such as "Not used behind windows." The value stays in the file, since it can hold elsewhere.
- **Not built:** contrast and saturation by KWin (`org_kde_kwin_contrast`), since there was no KWin to try it with; Hyprland's `xray`, which the user can set there.

## Costs

- The changed content is kept in the window's own pixels. If nothing within reach of the effects changes, nothing is calculated again. A lens can show anything within its box, so any change in the box means all of it.
- The two painters have one operation for it, `list:filtered_group` (`draw.filter` has the passes that both draw). A Gaussian blur with a large radius is calculated on a smaller picture, so that there are never more than 64 samples for a pixel.
- Without effects, or without popups over the window, there's no additional work.
- `contrast.blurred` (when text gets an outline) counts for a surface that is blurred with a radius of at least 4.
