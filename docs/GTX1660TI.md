# GTX 1660 Ti laptop build

This checkout adds **experimental non-DXR rendering** and a starting preset for
**GTX 1660 Ti 6 GiB VRAM, Ryzen 9 4900H, 16 GiB system RAM**. It is a source
adaptation, not a measured performance release. Windows linking, DXC compilation,
and a real laptop run must pass before treating it as hardware-validated.

## What to expect

The GTX path compiles separate versions of 64 ray-query replacement shaders.
They report every traced ray as a miss, retaining the surrounding render-pass
writes. This is an approximation: ray-traced occlusion, shadows, reflections and
indirect light can be missing or incorrect. It does not implement software ray
tracing. Geometry still needs hardware mesh shaders, Shader Model 6.6, Resource
Binding Tier 3, wave32, and the enhanced-barrier support Vodka already requires.
The core checks the shader requirements and selects a high-performance adapter.

RTX GPUs keep their hardware-query variants. An unsupported DXR shader without a
validated no-RT replacement is diagnosed and skipped before PSO creation. A
skipped essential pass can leave missing rendering; inspect the log rather than
treating a successful launch as proof that the whole scene is correct.

## Build on Windows

The GTX branch is available in the user's fork:

```powershell
git clone --branch codex/gtx1660ti-6gb https://github.com/AryanKedare/vodka.git vodka-gtx1660ti
Set-Location vodka-gtx1660ti
```

For a Git checkout with the provided patch:

```powershell
git clone https://github.com/skuza-oss/vodka.git vodka-gtx1660ti
Set-Location vodka-gtx1660ti
git switch -c gtx1660ti 8c65543e1b02bdb7c3c84e28a6f285f5685c7121
git apply ..\vodka-gtx1660ti.patch
```

The accompanying source ZIP already contains the changes. It omits `.git`, so
use the core-only build below directly, or use the Git checkout above for the
portable release script, which requires a commit identity.

Install Rust (the checkout pins 1.98.1), Visual Studio C++ Build Tools with a
recent Windows SDK including `dxc.exe`, Node.js 24 and pnpm/Corepack. Use an
x64 Developer PowerShell. The existing runtime downloader verifies upstream
hashes; do not substitute DLLs from the reference repositories.

For a portable build with both the core and launcher:

```powershell
$env:CARGO_BUILD_JOBS = '4'
.\scripts\build-release.ps1 -AllowDirty
Set-Location .\dist\vodka-win64
.\scripts\get-runtimes.ps1 -Components D3D12,FSR,SDL3
.\scripts\play-gtx1660ti.ps1 -GameDir 'D:\Games\MyDump'
```

`-AllowDirty` marks this as a local test build. The produced package must include
`shader-replace\no-rt\*.dxil`; an upstream `vodka.exe` plus a preset is insufficient.
The packaging script requires the sidecars and retains their paths in the ZIP.

To build only the command-line core:

```powershell
$env:CARGO_BUILD_JOBS = '4'
cargo build --release --locked -p larp --target x86_64-pc-windows-msvc
.\scripts\get-runtimes.ps1 -Destination .\target\x86_64-pc-windows-msvc\release -Components D3D12,FSR,SDL3
.\scripts\play-gtx1660ti.ps1 -GameDir 'D:\Games\MyDump'
```

The script finds that executable and `target\shader-replace` automatically.
It requires Agility's `D3D12\D3D12Core.dll` beside the executable. Supply `-Exe`
if using a custom target directory. Supply your own complete title files.

## Starting preset

| Option | Starting value |
| --- | --- |
| Console | Series S |
| Output | 1280 × 720 |
| Upscaling | FSR Quality (roughly 848 × 480 internal, aligned to 16 pixels) |
| Texture detail | Two levels down |
| Frame cap | 30, a limit rather than a promise |
| Frame generation | Off |
| DLSS / Ray Reconstruction / MFG | Disabled |
| Card budget | 4608 MiB; Windows' lower budget still wins |
| Streaming category target | 2048 MiB; required loads can exceed it |
| Retained texture mips | 128 MiB |
| Subrender workers | 6 |
| Pipeline compilation | 4 workers in the script; RAM-aware default in GUI |

The budgets are targets for the existing memory manager, not hard limits on all
allocations or total process RAM. Required resources remain allocatable. The
DirectStorage change accounts raw file bounce buffers and simultaneous zlib /
BCPack intermediates against its existing concurrent staging limit.

The script uses `%LOCALAPPDATA%\vodka-gtx1660ti\data` and `cache`, and restores its
environment after exit. These are separate saves/settings/cache from a normal
Vodka installation. Copy wanted saves deliberately; they are not imported by this
script. It enables the performance overlay so you can inspect frame times and
memory. It changes no driver, pagefile or global Windows setting.

In the GUI, Settings → Upscaling offers **Apply GTX 6 GB / 16 GB Setup** when a
6 GiB GTX 16-series adapter is detected. It saves the same graphics/budget values
in the selected GUI profile. GTX controls do not offer DLSS. Keep the launcher
and core from this same build. The CLI script's isolated profile is independent
of GUI settings.

Use AC power, a current NVIDIA driver, Windows 10/11 x64, and an SSD with room
for shader caches and a System Managed pagefile. First-run compilation is slower
than subsequent runs. On hybrid displays, the log's selected adapter should name
the GTX rather than the integrated Radeon.

After a stable native-frame baseline, optionally test:

```powershell
.\scripts\play-gtx1660ti.ps1 -GameDir 'D:\Games\MyDump' -FrameGeneration
```

This selects FSR 2× frame generation and needs additional GPU time/memory.
Generated display frames do not improve simulation speed or native-frame latency.
There is no measured FPS claim for this laptop.

## Validation before claiming support

Run the included **GTX source validation** GitHub Actions workflow on a fork, or
run its Windows commands locally. It builds the native core and both HLSL modes,
tests shader selection/cache identity, DirectStorage staging, blob scoping and
launcher behavior. It does not benchmark a physical GTX.

On the actual laptop, verify a cold-cache start, warm restart, indoors/outdoors,
day/night, water, alpha geometry, a scene transition and a sustained session.
Record native frame time / 1% low, dedicated and shared GPU memory, physical RAM
and Windows commit. Repeat a short run with `LARP_D3D12_DEBUG=1` and inspect
validation messages. Compare the approximation visually; do not assume RT fidelity.

See [GTX-study.md](GTX-study.md) for the pinned comparison and local validation
results. No game files or proprietary runtimes are included in this source tree.
