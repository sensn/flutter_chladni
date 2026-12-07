Here is a complete, ready-to-paste README.md tailored directly to your Chladni Plate application.
markdown
# Chladni · Next-Gen

An interactive, GPU-accelerated **Chladni acoustic resonance visualizer** built with **Flutter** and **GLSL fragment shaders**, featuring real-time FFT audio reactivity with native **PipeWire** graph routing on Linux and cross-platform audio capture fallback.

![Chladni Plate Visualizer](image.png)


# Linux (with native PipeWire per-app capture)
flutter run -d linux --release
GDK_BACKEND=x11 flutter run -d linux --release

---

## ✨ Features

### 🔬 Real-Time Chladni Physics & GLSL Shader Engine
- **Square & Circular Plate Geometries:** Smoothly morphs between rectangular standing-wave modes (\(\cos(n\pi x)\cos(m\pi y) - \cos(m\pi x)\cos(n\pi y)\)) and circular Bessel eigenmodes (\(J_m(k_n r)\cos(m\theta)\)).
- **Interactive Nodal Pins:**
  - **Double-tap / double-click** anywhere on the plate to place or remove up to **4 physical pins**.
  - **Click and drag** existing pins across the plate to deform nodal lines in real time.
  - **Dual Pin Modes:** Toggle between **`PIN: CLAMP`** (forces nodal zero-displacement at the pin) and **`PIN: DRIVER`** (injects a local harmonic excitation source).
- **Pointer Ripple Interaction:** Touching or dragging across unpinned areas introduces localized surface perturbations.
- **Disk Rim / Fullscreen Mask:** Switch seamlessly between a bounded circular Chladni disk rim and a full-bleed viewport canvas.

### 🎵 Real-Time FFT Audio Reactivity & PipeWire Graph Routing
- **1024-Point Hann-Windowed FFT (`fftea`):** Decomposes incoming audio into bass energy (`40–260 Hz`), treble energy (`260–4000 Hz`), dominant pitch, and RMS amplitude to drive radial/angular modes (`N`/`RAD`, `M`/`ANG`) and `MORPH` in real time.
- **Native Linux PipeWire Patchbay (`pw-dump` + `pw-record` + `pw-link`):**
  - **Per-Application Isolation:** Capture audio directly from individual playback streams (e.g., **Firefox**, **Spotify**, **Bitwig**, **mpv**) without creating virtual sinks or disrupting audio playback.
  - **System Monitors & Microphones:** Route any hardware output monitor (`Audio/Sink`) or microphone (`Audio/Source`) into a single persistent `chladni-capture` node.
  - **Auto-Relinking Watcher:** Automatically detects when a browser tab reloads or a media player restarts its audio stream and re-wires the new PipeWire node without manual intervention.
- **Live Audio Controls:**
  - **`GAIN` (`0.2x` – `5.0x`):** Adjust input sensitivity for quiet browser tabs or loud mixes.
  - **`SMOOTH` (`5%` – `95%`):** Asymmetric fast-attack, smooth-release envelope filter for fluid or snappy pattern transitions.
- **Cross-Platform Audio Fallback (`record`):** Automatically falls back to `package:record` device enumeration and PCM streaming on macOS, Windows, Android, iOS, and Web.

### 🎨 Visual Themes & Performance Controls
- **4 Animated Color Palettes:** Smoothly interpolate between **CYBER**, **EMBER**, **ABYSS**, and **AURORA**.
- **Auto-Harmonic Sweep (`SWEEP`):** Cycles through curated harmonic eigenmode sequences with smooth cubic easing.
- **Step vs. Smooth Quantization (`STEP` / `SMOOTH`):** Snap sliders to pure integer harmonics or explore continuous fractional modes.
- **Clean HUD Toggle:** Hide all UI overlays for distraction-free fullscreen visualization or projection mapping.

---

## 🛠️ Requirements

### Flutter & Dart
- **Flutter SDK:** `>= 3.24.0` (with desktop/shader support enabled)
- **Dart SDK:** `>= 3.5.0`

### Pub Dependencies (`pubspec.yaml`)
```yaml
dependencies:
  flutter:
    sdk: flutter
  fftea: ^1.5.0
  flutter_animate: ^4.5.0
  record: ^5.1.2

flutter:
  uses-material-design: true
  shaders:
    - shaders/chladni.frag
Verwende Code mit Vorsicht.

Linux System Dependencies (for Native PipeWire Routing)

Ensure PipeWire CLI utilities are installed (included by default on most modern PipeWire distributions):
• pw-dump
• pw-record
• pw-link
• pactl & pkill (for legacy cleanup)
bash
# Arch / CachyOS / EndeavourOS
sudo pacman -S pipewire pipewire-pulse libpulse

# Ubuntu / Debian / Pop!_OS
sudo apt install pipewire-bin pulseaudio-utils

# Fedora
sudo dnf install pipewire-utils pulseaudio-utils
Verwende Code mit Vorsicht.

🚀 Getting Started

1. Clone the repository and install packages:bash
git clone https://github.com
cd chladni-plate
flutter pub get
Verwende Code mit Vorsicht.
2. Verify your fragment shader path:
Ensure your GLSL shader is located at shaders/chladni.frag and listed under flutter: shaders: in pubspec.yaml.
3. Run the application:bash
# Linux (with native PipeWire per-app capture)
flutter run -d linux --release
GDK_BACKEND=x11 flutter run -d linux --release

# macOS / Windows
flutter run -d macos --release
flutter run -d windows --release
Verwende Code mit Vorsicht.

🎮 Controls & Usage Guide


Control / Gesture	Action
Double-Tap / Double-Click
	Place a new pin (up to 4) or remove an existing pin
Click & Drag on Pin
	Slide pin across the plate to warp nodal lines
Click & Drag on Plate
	Create localized acoustic ripples
CLEAR (N)
	Remove all active pins from the plate
Dice Icon (🎲)
	Jump to a random harmonic mode
Eye Icon (👁️)
	Toggle HUD visibility for clean fullscreen display
CYBER / EMBER / ABYSS / AURORA
	Switch color palette with smooth color transitions
Audio Dropdown + 🔄
	Select a specific app stream (🎵), output monitor (🔊), or mic (🎙)
SQUARE / CIRCULAR
	Switch between rectangular and circular plate physics
DISK RIM / FULLSCREEN
	Toggle circular plate boundary mask
STEP / SMOOTH
	Quantize N/M sliders to integers or allow continuous values
SWEEP
	Start/stop automated harmonic progression
PIN: CLAMP / PIN: DRIVER
	Switch pins between nodal clamps and active wave drivers
AUDIO
	Toggle live FFT audio reactivity
GAIN & SMOOTH Sliders
	Tune audio input sensitivity and envelope smoothing (visible when AUDIO is on)
Preset Chips (1:2, 3:5, etc.)
	Smoothly morph to classic Chladni nodal figures
N/RAD, M/ANG, MORPH
	Manually control wave numbers and mode blending


🧩 Architecture Overview

lib/main.dart
 ├── ChladniApp / HomeScreen
 │    ├── AnimationControllers
 │    │    ├── _timeCtrl      ──► Continuous elapsed time uniform (uTime)
 │    │    ├── _paramCtrl     ──► Cubic interpolation for N & M modes
 │    │    ├── _plateCtrl     ──► Square ↔ Circular geometry morph
 │    │    ├── _maskCtrl      ──► Fullscreen ↔ Disk rim transition
 │    │    ├── _pinModeCtrl   ──► Clamp ↔ Driver pin physics blend
 │    │    ├── _themeCtrl     ──► Smooth RGB palette transitions
 │    │    └── _touchCtrl     ──► Pointer ripple decay envelope
 │    ├── PipeWire Audio Engine (Linux)
 │    │    ├── _refreshAudioTargets() ──► Parses `pw-dump` JSON for Apps, Sinks & Sources
 │    │    ├── _routePipeWireTarget() ──► Patches ports into `chladni-capture` via `pw-link`
 │    │    ├── _startRelinkWatcher()  ──► 1.5s watchdog that re-links restarted browser tabs
 │    │    └── _processPcmChunk()     ──► Hann window + 1024-pt Real FFT + envelope filter
 │    └── _ChladniPainter    ──► Passes 31 float uniforms to `shaders/chladni.frag`


🔍 Troubleshooting (qpwgraph / PipeWire)

• Inspecting Connections: Open qpwgraph or helvum while AUDIO is enabled. You will see a single capture client named Chladni Plate (chladni-capture) linked directly to your chosen app's output_FL/FR or output device's monitor_FL/FR.
• Browser Tab Restarted: If you close or reload a YouTube/audio tab in Firefox or Chromium, wait up to 1.5 seconds—the auto-relink watcher will automatically detect the new stream node and reconnect it.
• No Movement on Quiet Audio: Increase the GAIN slider (up to 5.0x) when AUDIO is active.

📄 License

This project is open-source and available under the MIT License.


