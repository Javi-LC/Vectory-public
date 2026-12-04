# ![Vectory. A vector-first editor for Android and Windows.](docs/media/header.svg)

Vectory is a visual editor for making posters, thumbnails, social graphics and community assets. It is built for people who want to start a composition quickly, adjust it precisely and come back to the same editable objects later.

Move an object directly on the canvas, then refine it in the inspector. The same document and editing rules power a compact mouse-and-keyboard workspace on Windows and contextual touch controls on Android. Shapes and text stay editable, while images can live alongside them as objects or textures.

[Public showcase](https://vectory-editor.marvelousbluebell32.chatgpt.site) · [Editor](#the-editor) · [Engineering](#engineering) · [Benchmarks](#measuring-the-renderer) · [Build from source](#build-from-source) · [Documentation](#documentation)

## The editor

<table>
  <tr>
    <td width="80%" valign="top"><a href="docs/media/windows-editor.png"><img src="docs/media/windows-editor.png" alt="Vectory on Windows with the Tidal poster, a selected ellipse, layers on the left and position controls on the right."></a></td>
    <td width="20%" valign="top"><a href="docs/media/android-editor.png"><img src="docs/media/android-editor.png" alt="Vectory on Android with the same Tidal poster, touch selection handles and a bottom toolbar."></a></td>
  </tr>
  <tr>
    <td><strong>Windows</strong> · Layers, canvas and contextual inspector</td>
    <td><strong>Android</strong> · Touch editor, API 36 emulator</td>
  </tr>
</table>

Both captures show the running editor with the same original vector composition. The current interface is in Spanish.

### Available in the development build

| Workflow | Editor capabilities |
| --- | --- |
| Compose | Rectangles, ellipses, triangles, stars, text, images and nested groups. Edit layer order, visibility and locks. |
| Place precisely | Pan and zoom, move and resize with snapping guides, rotate, edit corner radii, and align or distribute selections. The inspector exposes numeric controls alongside direct manipulation. |
| Develop a style | Solid fills, linear, radial and angular gradients, a local fill library, stacked borders and layered image textures. Embedded PNG, JPEG and WebP resources travel with the document data. |
| Edit type | Inter-based text blocks with multiline layout, alignment, lists, variable font controls, reusable format and search and replace in the active board. |
| Organize projects | Independent tabs, a project explorer with recents, folders, search and recoverable trash, explicit local saves, and separate recovery drafts. |
| Deliver | Export the active artboard as PNG or a defined SVG subset. Formatted text blocks, angular gradients, tiled textures and experimental glass require PNG. |

Vectory is in active development. The editor works with an active artboard, and the native project format is internal while file exchange and physical-device validation are under development. The Effects Lab is a separate environment for experiments such as projected shadows and glass. The main editor preserves existing experimental glass documents. [Application notes](apps/vectory/README.md) · [Effects Lab](labs/vectory_effects_lab/README.md) · [Current roadmap](docs/roadmap/README.md)

## Engineering

**The document owns editing semantics.** The Dart core models ordered artboards and nested nodes with stable IDs, geometry, appearance and embedded resources. Document commands, history and the codec use Dart types independent of Flutter. Selection, viewport state and in-progress gestures belong to the editing session. [Model](docs/architecture/document-model.md) · [Framework independence](docs/adr/0005-framework-independent-document.md)

| From input to output | Implementation |
| --- | --- |
| Edit | The controller previews a transform while input is active. On commit, the command captures enough state to apply and undo the operation. One drag becomes one history entry. Each document session has its own history, selection and camera. |
| Persist | The versioned JSON codec validates the document and reads earlier versions. The current schema is v11. The local adapter writes through a flushed temporary file, keeps a prior copy and recovers the latest valid revision it can read. A per-project journal protects committed edits independently of the manual save. Catalog and reusable fills have their own stores. |
| Render | Flutter paints the viewport with a shared canvas renderer that also draws PNG exports. Selection and guides are separate overlays. Image decoding is handled outside the paint path, with bounded caches and separate viewport and export resolutions. The core SVG encoder translates compatible artboard data directly. |

[Architecture and platform boundaries](docs/architecture/overview.md) · [Recovery ADR](docs/adr/0020-local-document-recovery-journal.md) · [Image resources ADR](docs/adr/0021-embedded-images-and-textures.md) · [Text layout ADR](docs/adr/0023-formatted-text-blocks.md)

## Measuring the renderer

Vectory selected Flutter for the application and its first renderer after measuring a Flutter canvas prototype and an independent Rust/Vello reference. The experiments isolated geometry, text, raster images, effects and interaction. The evidence supported one shared application stack, while the independent document and command contracts preserve the option to revisit rendering if a reproducible workload requires it. [Technology decision](docs/adr/0006-flutter-initial-application-and-renderer.md)

The [performance budget](docs/performance/performance-budget.md) targets **60 Hz** for supported workflows and **120 Hz** where the device and display allow it. The respective frame windows are **16.67 ms** and **8.33 ms**, with typical app-work targets of **13 ms** and **6.5 ms**. The charts below record instrumented prototypes from September 2026. Production-editor timing is a separate validation milestone.

### Windows · compare the same fixtures

![Windows frame interval p99 in milliseconds. GTX 1650 geometry, Flutter 17.087 and Vello 18.407. GTX 1650 cached content, 17.958 and 18.139. Intel UHD geometry, 16.676 and 17.960. Intel UHD cached content, 16.676 and 17.776.](docs/media/windows-frame-intervals.svg)

**Setup.** Acer Aspire A715-75G, Core i5-10300H, 15.8 GiB RAM, Windows, integrated 1920 × 1080 display at 60 Hz and a fixed 1280 × 720 client area. AC power, Balanced plan, ten independent release processes per engine and variant, 2 s warm-up and 20 s sampled. Flutter 3.47.4 / Dart 3.13.3 and Vello 0.10.0 / wgpu on D3D12.

**Scene and metric.** The cached-content fixture adds 200 precomputed labels and 40 clipped images to the geometry scene. The chart shows the median of per-process p99 recorded frame intervals, using the published campaign precision. The Flutter instrument was corrected to bound delayed `FrameTiming` batches by raster-finish wall time. [Per-process measurements](docs/media/windows-benchmark-data.json)

**Result and limits.** Both references clustered near one refresh period. On Intel UHD the geometry run’s campaign maximum reached **27.666 ms** in Flutter and **62.127 ms** in Vello. The rigs used a single 60 Hz laptop, a fixed run order and simplified text and effects. Each engine instruments its own pipeline stages, so GPU and app-work timings are unsuitable for direct comparison. [GTX 1650 runs](docs/research/flutter-rust-60hz-comparison-2026-09-18.md) · [Intel UHD runs](docs/research/flutter-rust-integrated-gpu-60hz-2026-09-18.md)

The earlier experiments trace how the fixtures and measurement tools were developed. [Flutter baseline](docs/research/flutter-windows-benchmark-2026-09-18.md) · [Vello baseline](docs/research/rust-vello-windows-benchmark-2026-09-18.md) · [Vello cached text](docs/research/rust-vello-cached-text-windows-2026-09-18.md)

### Android · measure mixed interaction

![Android internal pipeline p95 and p99. Realme 5 Pro at 60 Hz, 13.463 and 14.964 ms, longest interval 16.951 ms. POCO X6 Pro at 120 Hz, 5.856 and 6.714 ms, longest interval 24.891 ms.](docs/media/android-pipeline.svg)

**Setup.** Realme 5 Pro, Android 11 at 60 Hz with Impeller OpenGLES, and POCO X6 Pro, Android 16 at 120 Hz with Impeller Vulkan. Ten independent release processes per phone, battery saver off and Android thermal status 0. Metric v9 runs a 20 s script with five four-second phases.

**Scene and metric.** A 200-object fixture with effects, adaptive text atlas and live-text fallback runs through pan, zoom, selection and drag, text changes and idle. Internal pipeline time is `max(build, raster)`. The longest recorded frame interval is reported separately so isolated pacing stalls remain visible. [Per-process measurements](docs/media/android-benchmark-data.json)

**Result and limits.** Realme’s p95 of **13.463 ms** exceeded the 13 ms app target, while the longest interval stayed close to one refresh. POCO’s p95 of **5.856 ms** met its app-work target, with isolated intervals of about two or three refresh periods. The scripted test excludes system touch dispatch and IME. A separate single-run ADB probe measured **6.843 ms p95** from the Flutter callback to the next raster completion. Physical input-to-display latency remains unmeasured, and the energy proxy was inconclusive. [Interaction and input runs](docs/research/flutter-android-editor-interaction-2026-09-20.md) · [Effects comparison](docs/research/flutter-android-hybrid-effects-2026-09-20.md) · [Energy study](docs/research/flutter-android-energy-proxy-2026-09-21.md)

The Realme text campaign traced a bottleneck to live text rasterization. A bounded, derived atlas reduced repeated drawing under suitable zoom conditions, while the prototype kept live text for editing and switched back when the cache could no longer meet the quality threshold. The experiment informed the technology decision and remains in the benchmark harness. [Text atlas experiment](docs/research/flutter-android-realme-text-atlas-2026-09-20.md) · [Quality policy](docs/research/atlas-quality-policy-2026-09-20.md)

## Build from source

This repository contains a read-only source snapshot of the editor described here. The verified development toolchain used **Flutter 3.47.6 / Dart 3.13.5**. Run `flutter doctor -v` to check your setup. For Windows, install Visual Studio or Build Tools with **Desktop development with C++** and a Windows SDK. For Android, install the Android SDK, platform tools and a compatible JDK, accept the SDK licenses and connect a device or start an emulator.

From the repository root:

```powershell
cd apps/vectory
flutter pub get
flutter analyze
flutter test
```

| Target | Run | Build |
| --- | --- | --- |
| Windows | `flutter run -d windows` | `flutter build windows --release` |
| Android | `flutter devices`, then `flutter run -d <device-id>` | `flutter build apk --release` |

Windows outputs to `build/windows/x64/runner/Release/`. Keep the executable, DLLs and `data/` together. Android outputs `build/app/outputs/flutter-apk/app-release.apk`. The current Android release build uses local debug signing and is intended for development. [Application notes](apps/vectory/README.md)

## Roadmap

The current work runs from stabilizing local editing and recovery to validating complete projects across both platforms. Local recovery, embedded images and the first formatted-text increment already exist.

| Upcoming work | Evidence needed |
| --- | --- |
| Project interchange | Open and save through the system, transfer a project between Android and Windows, and recover it with editable objects and embedded resources intact. |
| Composition and delivery | Extend image cropping and text workflows, define export fidelity and validate real PNG/SVG delivery tasks. |
| Product validation | Measure the full editor on physical devices, including sustained sessions, accessibility, Android IME, input, memory and frame pacing. |
| Beta distribution | Complete signing and packaging, define supported configurations and validate clean installations. |

[Milestones and exit criteria](docs/roadmap/README.md) · [Development log](docs/devlog/README.md)

## Documentation

The [knowledge base](docs/README.md) is the entry point for the detailed documentation, maintained primarily in Spanish.

| Area | Start here |
| --- | --- |
| Product | [Vision](docs/product/vision.md) · [Principles](docs/product/principles.md) · [Scope](docs/product/scope.md) |
| UX | [Experience](docs/ux/experience.md) · [Workflows](docs/ux/workflows.md) · [Visual language](docs/ux/visual-language.md) · [Editor panels](docs/ux/editor-panels.md) · [UI Lab handoff](docs/ux/ui-lab-handoff.md) |
| Architecture | [Overview](docs/architecture/overview.md) · [Document model](docs/architecture/document-model.md) · [Platform strategy](docs/architecture/platform-strategy.md) · [Architecture decision records](docs/adr/README.md) |
| Performance and research | [Budget](docs/performance/performance-budget.md) · [Benchmark plan](docs/performance/benchmark-plan.md) · [Profiling guide](docs/performance/profiling-guide.md) · [Research index](docs/research/README.md) |
| Reproduce the experiments | [Flutter Canvas](benchmarks/flutter_canvas/README.md) · [Rust/Vello](benchmarks/rust_vello/README.md) · [Effects Lab](labs/vectory_effects_lab/README.md) |
| Project history | [Roadmap](docs/roadmap/README.md) · [Devlog](docs/devlog/README.md) · [Glossary](docs/glossary.md) · [Repository guide](AGENTS.md) |
