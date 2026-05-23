# Changelog

All notable changes to Photogrammetry Studio will be documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).
Photogrammetry Studio uses [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.0.0] — 2026-05-23

### Initial release

**Core processing**
- RealityKit Object Capture integration for reconstructing 3D USDZ models from photo sets
- Support for all detail levels: Preview, Reduced, Medium, Full, Raw
- Sequential and Unordered sample ordering
- Normal and High feature sensitivity modes
- Live session log with timestamped progress messages and colour-coded severity
- Suppression of unreliable early time estimates from the Object Capture API

**GLB export**
- Native USDZ → GLB conversion via bundled USDZToGLB Swift library — no Blender or external tools required
- Produces fully spec-compliant GLB 2.0 files (validated against glTF 2.0 specification)
- Embeds albedo texture directly in the GLB binary chunk
- Automatic albedo texture identification from multi-texture Object Capture output

**Web-optimised export**
- Optional automatic Medium-detail re-export generating `-web.usdz` and `-web.glb` (~20–40MB)
- Web export skipped automatically if Medium detail is already selected
- Web versions preferred automatically in the HTML embed snippet when available

**HTML embed snippet**
- Generates ready-to-paste model-viewer embed code with correct file paths
- Three variants: Basic, With AR, With Poster
- Configurable server base URL (persisted between launches)
- One-click copy to clipboard
- Poster image support — select a local image, path auto-populated in snippet
- Reminder to upload poster image to server when using the Poster variant

**File management**
- Smart output path suggestion based on input folder location
- Load existing USDZ without reprocessing — automatically detects existing GLB alongside it
- Removes existing output file before processing to avoid PhotogrammetrySession overwrite error
- Show in Finder for output folder
- Preview output in Quick Look / Reality Composer Pro

**UI**
- App icon displayed in header
- Version number in header sourced from bundle Info.plist
- Aligned options column for consistent right-hand control layout
- Progress bar with percentage, turns green on completion
- Load Existing USDZ button on far left of footer, visually distinct from processing actions
- About panel with credits and acknowledgements
- Help menu linking to README sections on GitHub
- Contact and issue reporting via app menu
