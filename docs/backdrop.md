# What is behind a surface

The `backdrop_effects` setting is a list of effects applied in order to what lies behind a translucent surface, before the surface's own color is drawn on it. (It
isn't `transparent_picture_background`, which is about transparent images.) Tint isn't an effect: it's the surface's color and `opacity`. Blur, color, noise and each
lens are effects; the lenses are stretched over the surface.

## Who draws it

| What is behind | Drawn by | What is used |
|---|---|---|
| Our own window, behind its menus, controls and panels | us (`backdrop.backdrop_renderer`) | everything |
| Other programs, behind our windows and popups | the compositor | only whether the list has a blur; its strength is the compositor's setting |
| Behind windows, menus and panels in the web page | the browser, by `backdrop-filter` | Gaussian blur, color, and noise (a picture, always last). No lenses: only Chromium can distort what is behind an element |

- **Menus and panels are popups**, separate surfaces above the window's. So their effects are drawn into the window, below them. Where a popup reaches past the window,
  the compositor is asked to blur only that part, so that nothing is blurred twice. Hyprland does so only with `decoration:blur:popups`, which is off by default.
- **The compositor's settings are never changed.** They are the user's and apply to all programs.
- The settings window says at a value when it isn't used there. The value stays in the file, as it can apply elsewhere.
- `dual` blur (downscaling and upscaling) is what compositors do; it's cheaper than Gaussian for a large radius.
- Nothing is blurred behind windows on Windows ([windows.md](windows.md)).
- Not built: contrast and saturation from KWin (`org_kde_kwin_contrast`, untried for lack of a KWin), and Hyprland's `xray`, which the user can set there.
