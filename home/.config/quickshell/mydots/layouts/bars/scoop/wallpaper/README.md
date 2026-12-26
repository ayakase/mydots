# Wallpaper styles

`WallpaperPanel.qml` owns the sheet, folder picker, apply logic (`aww img`)
and the persistent selected index. The visual selector is pluggable: styles
are standalone QML files in this folder, loaded by `Loader` and selected from
the top-right style buttons, the WALLPAPER tiles in the Super+U shell menu, or
`S` to cycle (overlay styles and Strip are listed in that order). Both pickers
share the `WallpaperStyle` singleton, so a change in one updates the other
live. The chosen style id
is stored as `style` in the `wallpaper` key of `~/.local/state/mydots/mydots.db`;

## Contract

Every style root is an `Item` with:

| Member | Meaning |
|---|---|
| `property var files` | array of `{ name, path, url, thumb, strip, land }` from `wallpapers.py list`; `url` is the original full-res `file://` URL, while `thumb` (pre-rounded 504×700 portrait PNG used by Fan/Louver), `strip` (440×280 landscape JPG for Strip) and `land` (pre-rounded 560×360 landscape PNG used by Mobile) are cached thumbnails. Always prefer a cache variant (fall back to `url`) — decoding the multi-megapixel originals on open is what makes the picker feel slow |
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
- **Louver** (`WallpaperLouver.qml`) — one horizontal row of tall rounded
  slats with wide, readable image slices and a breathing gap between them; the
  selected slat opens like a venetian shutter to the full portrait card while
  the rest stay closed. All slats share a fixed baseline with no lift and no
  vertical bounce while switching; slat width is capped so the whole row fits
  the screen. Overlay style.
- **Mobile** (`WallpaperMobile.qml`) — landscape prints (420×270 at 1200 px
  height) hang from thin cords on a horizontal rail like a hanging mobile: the
  selected print hangs lowest at centre, the others rise, shrink and overlap
  outwards with a slight outward tilt, tipping with a damped swing on
  selection. Horizontal gaps between consecutive prints are slightly
  irregular (0.9–1.1× the base gap, fixed per session). Cords drop out of the
  rail on open with a stagger. Overlay style.
- **Strip** (`WallpaperCarousel.qml`) — endless horizontal bottom band of
  touching slanted parallelogram cards; the selected card scales and centres.

To add a style: copy one of these files, implement the contract above, add an
entry to `styleOptions` in `WallpaperPanel.qml` (`overlay: true` draws directly
over the desktop at full height with no sheet background; otherwise it uses the
full-width bottom sheet), map its id in `styleSource`, and add its id to
`STYLES` in `scripts/wallpapers.py`. If the style needs different card
dimensions, add a matching cached thumbnail variant in `scripts/wallpapers.py`
(`list_images`/`build_thumbs`). Use the cached thumbnails (`thumb` / `strip`),
never the original full-resolution `url`, and keep any shader/mask effects out
of per-card delegates.

## Thumbnail cache

`scripts/wallpapers.py list` builds missing thumbnails in parallel with
ImageMagick into `~/.cache/mydots/wallpapers/` (keyed by path + mtime + size +
version, so edits invalidate automatically) and returns them as `thumb` /
`strip` / `land` file URLs. `list` runs at shell startup and on panel refresh, so the
first open after login already has every thumbnail on disk; cached `list` takes
~60 ms. `thumb` (Fan/Louver) and `land` (Mobile) have their rounded corners
baked into the alpha so those styles need no `OpacityMask` per card.
