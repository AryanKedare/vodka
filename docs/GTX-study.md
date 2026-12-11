# GTX adaptation: source comparison and validation

Reviewed 11 December 2026. This is a focused source investigation of device
selection, ray-query replacement, memory management and launch configuration.
No shipped binary, game assets or running application was reverse engineered,
so the invoked REA skill directed this work to ordinary source tools. Evidence
below uses pinned commits and source paths instead of invented REA Evidence IDs.

## Source identities

| Repository | Reviewed commit | Role |
| --- | --- | --- |
| [skuza-oss/vodka](https://github.com/skuza-oss/vodka/tree/8c65543e1b02bdb7c3c84e28a6f285f5685c7121) | `8c65543e1b02bdb7c3c84e28a6f285f5685c7121` | Modification baseline |
| [makcometp/Larp-GTX](https://github.com/makcometp/Larp-GTX/tree/9613f0e0690fe264f66a73828abbd813d193a87c) | `9613f0e0690fe264f66a73828abbd813d193a87c` | Compatible no-RT shader mechanism |
| [zaidaanshiraz/Victory-LITE-GTX1660](https://github.com/zaidaanshiraz/Victory-LITE-GTX1660/tree/86ac015f83ad3f157c6929e9f353ce85f3c9ffd4) | `86ac015f83ad3f157c6929e9f353ce85f3c9ffd4` | Alternative renderer and RAM pressure comparison |

All three use GPL-3.0-or-later project licensing. The no-RT shader header credits
Larp-GTX. Its all-miss strategy is adapted to Vodka's current shaders and binding
contracts; replacement shader bodies retain Vodka's fixes.

## Findings and decisions

| Question | Source observation | Decision / confidence |
| --- | --- | --- |
| Is switching Vodka RT off enough? | Baseline `larp-gpu/src/rt.rs:200–275` still initializes DXR and an empty TLAS. | No. A non-DXR shader path is required. High confidence from source. |
| Can Larp-GTX's path be reused? | Its `apps/larp/build.rs`, `shader_replace.rs`, `no_rt_stub.hlsli`, `pipeline/host.rs` and `pipeline/manifest.rs` implement sidecars, stripped RT interfaces and cache separation. | Adapt that mechanism with automatic DXR tier selection. Preserve ordinary title-memory bindings that its broader cleanup removes. |
| Does the shader coverage match? | All 64 current Vodka HLSL replacements using ray queries / acceleration structures have corresponding guardable reference versions. | Add guarded variants to these 64 current sources. Verified by bounded scan and preprocessing. |
| What does the fallback render? | Larp's stub never advances a ray query and reports no committed hit. | Every ray misses. Keep pass outputs, disclose incomplete shadows/occlusion/reflections/GI. This is not software ray tracing. |
| Is Victory interchangeable? | `victory-shader/src/emit/intersect.rs` has a different shader translation path; `victory-gpu/src/ambient.rs` supplies a screen-radiance light approximation. | Do not copy its renderer or environment names into Vodka. A correct ambient port would require separate resource-state/root-state validation. |
| Are Victory's presets appropriate? | `Play-4GB-VRAM.cmd` uses a .30 scene scale, small texture caps and renderer-specific skip lists. | Use Vodka's existing FSR and texture controls. No performance numbers from another fork are treated as measurements of this build. |
| Which memory ideas are already present? | Vodka `descriptor.rs:764–803` normalizes placed descriptors; `shadow.rs:756+` has a 64 MiB reuse pool and `1913–1948` pressure-aware reclamation; `cardmem.rs:296–332` reduces pools below 10 GiB. | Retain these protections and the current sparse/pool policies. |
| Should tiny shadow windows be copied? | Vodka `shadow.rs:5260–5268` records increased copies and evictions with a finer grid. | Do not apply Victory's 512 KiB window tuning to this architecture. |
| Is there a concrete RAM accounting gap? | Baseline `larp-hle/src/modules/dstorage.rs:825+` counts compressed file source, while `1200+` allocates raw file bounce buffers and `1274+` simultaneously holds a zlib/BCPack intermediate. | Account both file input and the live intermediate using widened arithmetic; preserve singleton admission for an oversized request. |
| Can cache variants mix? | Native PSO blobs already have adapter/driver/PIX scoping. Capability-selected replacement bytes change the pipeline description even with identical environment variables. | Keep blob scoping and add no-RT mode plus active replacement identity to the warm manifest. Translated shader cache remains portable; sidecars are applied afterward. |
| Can a hybrid laptop select the wrong GPU? | Baseline core creates a device on the default adapter; launcher enumerates high-performance adapters. | Align core enumeration with the launcher, check SM6.6/mesh/binding/wave contracts, and omit Streamline initialization without inline-query support. |

Reference defects are not adopted: Larp-GTX still has an opt-in startup gate for
tier-zero devices; Vodka has no equivalent gate in this baseline. Victory's
`VICTORY_BVH_MISS` changes translation but is absent from its shader-cache setting
list in the reviewed revision. This adaptation selects compiled sidecars and
represents the mode in pipeline identity.

## Implemented surface

- Automatic no-DXR sidecar selection after device initialization. Querying
  replacement identity before device creation cannot cache the wrong mode or
  recursively initialize the device.
- Runtime validation rejects a sidecar that still declares inline ray queries
  or host RT buffers. Missing/invalid alternatives cannot fall back to a DXR PSO.
- RT-only binding cleanup preserves ordinary address-emulated title memory.
- A 6 GiB GTX laptop preset, dedicated launch script, capability-aware DLSS UI,
  corrected unsupported-GPU guidance, and nested sidecar release packaging.
- DirectStorage source/intermediate accounting and a small existing cross-platform
  build fix: `larp-game` uses `tracing` in portable prompt code, so its dependency
  is moved out of the Windows-only dependency section. No version changes.

## Validation performed locally

The host is macOS arm64, without NVIDIA hardware, the Windows SDK or DXC. The
pinned Rust compiler was installed inside the task's `work` directory.

| Check | Result and boundary |
| --- | --- |
| Launcher `npm run build` | TypeScript check and Vite production build passed. |
| Launcher preset tests | 2 tests passed, including GTX/RTX discrimination, 4 GiB exclusion, budget headroom and incompatible-feature defaults. |
| `larp-core`, `larp-game`, `larp-pipeline` tests | 69 tests passed (12 core, 57 game, no pipeline unit tests). |
| Actual `shader_replace.rs` tests in a portable harness | 6 passed through `#[path]` using the real shader/parser/hash dependencies. Unavailable Windows host access and RT slot helpers are boundary stubs. This does not execute a GPU. |
| DirectStorage allocation estimate tests | 2 passed using verbatim extraction of the real function, request layout, constants and tests. The full Windows scheduler test remains unexecuted locally. |
| Windows Rust `cargo check --tests` for GPU/HLE | Passed targeting `x86_64-pc-windows-msvc` in a separate snapshot. Only that snapshot skipped native C/C++ build scripts and enabled BLAKE3's pure-Rust implementation. Delivered native build scripts remain intact. No native link was performed. |
| Shader guard checker | 64 shaders passed. RTX token streams match the pinned baseline; GTX streams have no active DXR types or host RT root buffers. Preprocessing only, not DXC validation. |
| Replacement build script | Compiled standalone with Rust 1.98.1; no shader compiler invoked. |
| PowerShell syntax | New launch script and modified release script parse successfully in PowerShell 7.7.1. |
| Launch-script fixture | Mock executable verified default/optional FSR generation, child arguments, incompatible generator removal, environment restoration, and failure reporting. This did not run Vodka. |
| Packaging fixture | Mock binaries/shaders exercised release packaging twice: all 64 GTX sidecars, normalized ZIP paths, launch script and both docs are included. A missing sidecar is rejected while preserving the previous package. This is not a native executable test. |
| `git diff --check` | Passed. |

The included `gtx-validation.yml` workflow requires a real Windows native build,
DXC validation of both modes, runtime-loader validation of all compiled sidecars,
and relevant GPU/HLE/launcher tests. The local validation above did not run this
workflow on GitHub; it does not establish native Windows or hardware results.

## Checklist and residual unknowns

- **Answered:** source identities and relevant capability/renderer differences.
- **Answered:** compatible no-DXR mechanism, binding safety, cache separation and
  source coverage across the 64 replacement shaders.
- **Answered:** existing memory protections, an additional staging-accounting fix,
  and a conservative preset for the requested CPU/RAM/VRAM combination.
- **Partially answered:** build/packaging correctness. Portable checks and Windows
  Rust type-checking pass; actual DXC/native linking still require Windows.
- **Unresolved:** actual laptop launch, scene completeness, visual quality, frame
  rate/frame pacing, peak VRAM/RAM/commit and long-session stability. These need
  the user's Windows laptop and own title files. The 30 FPS setting is a cap.

Follow [GTX1660TI.md](GTX1660TI.md) to build, launch and record those results.
