# Wallpaper styles

`WallpaperPanel.qml` owns the sheet, folder picker, apply logic (`aww img`)
and the persistent selected index. The visual selector is pluggable: styles
are standalone QML files in this folder, loaded by `Loader` and selected from
the top-right `Fan` / `Strip` buttons (or `S` to cycle). The chosen style id
is stored as `style` in `~/.local/state/mydots/wallpaper.json`;

## Contract

Every style root is an `Item` with:

| Member | Meaning |
|---|---|
| `property var files` | array of `{ name, path, url, thumb, strip }` from `wallpapers.py list`; `url` is the original full-res `file://` URL, while `thumb` (pre-rounded 504×700 PNG for the Fan card) and `strip` (440×280 JPG for the Strip card) are cached thumbnails. Always prefer `thumb`/`strip` (fall back to `url`) — decoding the multi-megapixel originals on open is what makes the picker feel slow |
| `property real openProgress` | panel reveal progress 0..1 (use it for a rise/spread/entrance effect) |
| `property bool inputEnabled` | false while the folder picker is open; navigation/click handlers should return early |
| `property int selectedIndex` | style-owned current selection (0..files.length-1, or -1 when empty) |
| `signal picked(int index)` | emit when the user selects a different card (parent stores it for `Enter` to apply) |
| `function reset(index)` | set the selection instantly without animation (called on folder reload, style switch and initial load) |
| `function step(delta)` | move selection by ±1 (keyboard `←`/`→` and mouse wheel); update `selectedIndex`, emit `picked`, and animate |

The parent overlays the title, style buttons and folder control at the top of
the sheet, so styles should keep the top ~52 px clear and draw inside the full
`width × height` of the sheet (height = `320` logical px).

## Existing styles

- **Fan** (`WallpaperFan.qml`) — a dense hand-fan of large, slightly rounded
  portrait cards (228×316) floating directly over the desktop with no sheet
  background. Cards pivot around a point near the bottom centre and overlap
  tightly along an upper arc (~132°, the lower half stays hidden), like a
  spread deck of playing cards without the hand. They are dealt up from the
  bottom edge. The selected card sits at the top, upright, raised and scaled
  up; the rest follow the tight fan around it. Cards wrap endlessly through a
  faded seam at the edges. Click a card to bring it to the top; circular
  endless selection.
- **Strip** (`WallpaperCarousel.qml`) — endless horizontal bottom band of
  touching slanted parallelogram cards; the selected card scales and centres.

To add a style: copy one of these files, implement the contract above, add an
entry to `styleOptions` in `WallpaperPanel.qml`, and map its id in
`styleSource` (and add its id to `STYLES` in `scripts/wallpapers.py`). If the
style needs different card dimensions, add a matching cached thumbnail variant
in `scripts/wallpapers.py` (`list_images`/`build_thumbs`).

## Thumbnail cache

`scripts/wallpapers.py list` builds missing thumbnails in parallel with
ImageMagick into `~/.cache/mydots/wallpapers/` (keyed by path + mtime + size +
version, so edits invalidate automatically) and returns them as `thumb` /
`strip` file URLs. `list` runs at shell startup and on panel refresh, so the
first open after login already has every thumbnail on disk; cached `list` takes
~60 ms. Fan thumbnails have their rounded corners baked into the alpha so the
style needs no `OpacityMask` per card.
