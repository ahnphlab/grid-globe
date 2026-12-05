# Grid Globe — 격자 세계지도와 대륙 이동 지구본

A world map drawn only with axis-aligned rectangles, put on a rotating 3D globe, then animated from Pangaea (320 Ma) to today — with Korean, English, and Japanese (`한국어 / EN / 日本語`) language support across all pages and 197 capitals.

## Structure

- `index.html` — Landing page linking the continental-drift globe, present-day globe, and flat grid map gallery.
- `drift/` — Continental-drift globe (320 Ma → present) with an interactive vertical ICS geological time column (top = present, bottom = 4.6 Ga), 197 capitals riding on their tectonic plates (hover for flag/info; click to plant a flag and trace its drift track), and present-day national borders.
  - `index.html`, `frames.json` (321 grid frames: continental crust + present-day land), `capitals.json` (positions every 1 Myr with KO/EN/JA names & notes), `borders.json`, `flags.png`.
- `globe/` — `index.html`: standalone rotating present-day globe (yellow land, Tiffany-blue sea) with 2.8° / 5.6° continent blocks, Europe detail, 197 capitals, coordinate/cell readout, and regional jump shortcuts.
- `maps/` — Flat grid maps (SVG + PNG): quadtree rectangle decompositions, outline-only versions, mixed-resolution, and Europe-detail variants.
- `macos/` — Native Apple Silicon **SwiftUI + Metal** desktop app (`Grid Globe.app`): 4× MSAA 120Hz rendering, Nishita/Bruneton Rayleigh + Mie atmospheric scattering, 3D spherical Coriolis curl-noise planetary clouds with zonal circulation (trade winds, westerlies, polar easterlies) and projected surface shadows, Force Touch trackpad haptics on the geological time column, 197-capital search (`⌘F`), high-resolution PNG export (`⌘S`), and full KO/EN/JA localization.
- `scripts/` — Python generators (`pygplates`, `numpy`, `Pillow`). Set `PLATES_DATA_DIR` to your local GPlates/PALEOMAP dataset folder when regenerating plate frames (`gen2.py`).

## Run locally

### Web
The drift page loads its JSON data via `fetch`, so serve the repository root over HTTP:

```bash
python3 -m http.server 8000
# open http://localhost:8000
```

### macOS Desktop App (SwiftUI + Metal)
Requires macOS 14+ and Xcode Command Line Tools (no Node/Electron needed):

```bash
./macos/build.sh
open "macos/build/Grid Globe.app"
```

## Data and verification

- Plate model: PALEOMAP (C. R. Scotese) rotations and continental plate polygons, reconstructed with GPlates `pygplates` every 1 Myr, gridded at 1.4°.
- Checked against paleomagnetism (Newark Basin at 201 Ma: model 20.7°N vs 17.9°N from the Kent & Olsen 2008 pole), against the Müller et al. (2019) model, and against published breakup ages. Full details and references are included on the drift page.
- Land outlines: Natural Earth via `world-atlas`. Capital coordinates: `capitals-coordinates` (hand-corrected). Flags: `flag-icons` (MIT).
