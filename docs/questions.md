# Questions for the user

Open questions that work didn't wait for. The user asked for this list on December 27, 2026: "feel free to bypass for now, and instead put the questions in a backlog or something so i can revisit later". Each entry says what was taken meanwhile, so an answer only has to say where that's wrong. Answered ones move to `docs/everything.md` with the user's words and are removed here.

## Editing and cropping
- **A cropped image keeps its location** when saved; the original goes to the trash. Taken: yes.
- **Dropping a cropped, unsaved image onto a folder** moves the uncropped original. Taken: left as it is.
- **An exact crop of a JPEG is usually saved as a PNG copy beside it,** because nothing is lost then. "Save" in place is only possible if the crop begins at one of the JPEG's blocks, or with Ctrl. The other way would be a JPEG of the same name that is encoded again, a little worse each time. Taken: PNG.
- **Edit begins with the crop tool.** Taken: yes, and the crop shows nothing until something is dragged.

## Windows
- **New windows open on top of the previous one** where windows float. Taken: left as it is.
- **The same file can't be open in two windows.** Taken: left as it is.
- **The marking menu and its panels are at least 90 % opaque** unless `opacity.marking` is set. Taken: yes.
- **The search window (Ctrl+K) at opacity 0** is text over text when it's over one of our own windows. Should it get a background like the marking menu? Taken: left as set, because `"opacity": 0` names it.

## Texts and code
- **Marks beside lines for what changed since the last Git commit.** Taken: not built.
- **Go to definition and find uses,** and what "our own" language support covers. Taken: not built; language servers are parked on branch `language-servers`.
- **Line and column show only on hover.** Taken: yes, with a setting for always.

## Films and models
- **Dragging turns a 3D model,** Shift+drag and the middle button pan. Taken: yes.
- **The light on a model.** Taken: one light from behind the viewer's left shoulder, above, and a weaker light from all around that is brighter from above. It stays where it is while the model is turned.
- **The view when a model opens.** Taken: from the front right and a bit above, all of it in the picture with a tenth of room around. The file's own cameras are choices beside the window, not the opening view.
- **Behind a model.** Taken: nothing, as for pictures, so the desktop shows through; `behind` in look.json changes it, for all models or one.
- **Which card draws models.** Taken: they are to follow the setting for windows. For now the driver that calculates on the processor draws them whatever the setting says. A picture of a model is drawn in pieces of about 50 ms, but that limit isn't strict, and a model made to take long could still hold a real card until the kernel resets it for every program on it; a strict limit is designed and not built. A picture that isn't done after 10 s is given up, and the window says that the model takes too long to draw: is 10 s right?
- **Other input on a model:** Ctrl+wheel and the keys for larger and smaller zoom toward the pointer, Home returns to the opening view, the arrow keys turn. Taken: these, all of them bindings.
- **A model that can't be read** says why in the window, and is shown by the next way (a `.gltf` as data, a `.glb` as an unknown file). Taken: yes.

## Fonts and look
- **With nothing set, the app's own font comes before the system's.** Taken: yes; the system's default can be chosen.
- **The page blurs only if `blur` is on.** Taken: yes.

## Sharing and devices
- **Other devices can only change files over encrypted connections** unless that's allowed in the sharing window. Taken: yes.
- **A file that a device saves over goes to the trash** once per series of saves. Taken: yes.
- **A folder is only indexed after a click.** Taken: yes.

## Clipboard
- **The clipboard history records the app's own copies from the first start,** other programs' only when switched on. Taken: yes.

## Graphics cards
- **The private compositor of an agent also renders on the built-in graphics** during trials there. Taken: yes.

## Repository
- **Full FFmpeg sources in git,** and cleaning the history before publishing. Taken: nothing changed.
- **Demos and `bin/loose`:** delete? Taken: kept.
- **CI or GitHub one day.** Taken: nothing.

## Launcher
The design is being written; its questions will be added here.

## Publishing
- **The repository `pterror/everything` is private.** The user's other repositories are mostly public. Taken: private, because the history holds built FFmpeg libraries (about 23 MB each, several versions), and publishing those means offering their sources too; once it's public, the history can't be cleaned quietly.
- **Which branches are pushed.** Taken: only `together`, as `master`. The local `master` is 976 commits behind it and wasn't moved, because the main checkout has an untracked `docs/everything.md`.
- **`docs/everything.md` holds the user's own words,** and paths of their other projects. Taken: pushed as it is, since the repository is private.

## Converting and automating
- **Converting between formats** (pictures, films, sound; one or many at once), as the user brought up with ezgif, FFmpeg, ImageMagick and HandBrake. Taken: not designed yet.
- **Automation,** which the user expects to need a small language that the app interprets. Taken: not designed; the user said it can't be designed properly yet.
