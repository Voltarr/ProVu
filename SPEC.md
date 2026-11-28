# TECHNICAL SPECIFICATION: ProVu (MVP v0.1)

## Architecture Overview
- **Target OS:** macOS 13.0+ (Ventura, Sonoma, Sequoia)
- **Architectures:** Universal Binary (Apple Silicon M1-M4 & Intel x86_64)
- **Language / Framework:** Swift 6 / SwiftUI / AppKit
- **Audio Capture Engine:** Apple CoreAudio HAL + AVAudioEngine
- **DSP Engine:** Accelerate Framework (vDSP) for real-time RMS, ballistics, and inter-sample peak calculation.

---

## Functional Components

### 1. Audio Ingestion (`AudioCaptureService.swift`)
- Enumerates available CoreAudio input devices (USB mics, built-in mics, audio interfaces).
- Attaches an `AVAudioEngine` input tap at native hardware sample rate (44.1 kHz / 48 kHz, 32-bit float).
- Sub-millisecond buffer processing (256 or 512 frames) with zero audio output / pass-through (monitoring only, no feedback loops).

### 2. Ballistic & DSP Engine (`BallisticsEngine.swift`)
- **Analog VU Filter:** Implements an asymmetric 2nd-order IIR filter matching ANSI C16.5:
  - 300ms integration time to reach 99% of steady-state value on a 1 kHz tone.
  - ~1.0% to 1.5% needle overshoot.
  - Symmetrical 300ms decay time.
- **Reference Calibration:**
  - Default: `0 VU = -18 dBFS`
  - User selectable: `-14 dBFS` (hot / commercial) or `-20 dBFS` (SMPTE broadcast standard).
- **True-Peak Detection (`dBTP`):**
  - 4x oversampling filter (polyphase FIR via `vDSP`) to detect inter-sample analog peaks.
  - Red LED indicator illuminates when True-Peak exceeds `-1.0 dBTP`.
- **LUFS Calculation:**
  - K-weighting pre-filter (high-shelf + high-pass) per ITU-R BS.1770-4.
  - Short-Term (3-second window) and Integrated loudness calculation.

### 3. User Interface & Menu Bar (`ProVuApp.swift` & `VUMeterView.swift`)
- **Status Item (Menu Bar):**
  - Displays compact micro-meter (mini analog needle or responsive dual-LED indicator) in the macOS top menu bar.
  - Clicking opens a popover with the full-sized vintage VU meter face.
- **Detachable Floating Mini-Window:**
  - Option to pop out the meter into a tiny, borderless, always-on-top window.
  - Adjustable opacity (50% to 100%) so creators can see through it while recording.
- **Skeuomorphic Meter Face:**
  - Authentic buff-colored dial face, vintage typography, arc scale from `-20` to `+3 VU`.
  - Realistic needle animation with spring physics matching the 300ms ballistic time constant.

---

## Build & Project Structure
```
ProVu/
  README.md
  SPEC.md
  MARKETING_PLAN.md
  Package.swift
  Sources/
    ProVu/
      App/
        ProVuApp.swift
        AppDelegate.swift
      Audio/
        AudioCaptureService.swift
        BallisticsEngine.swift
        TruePeakDetector.swift
        LoudnessMeter.swift
      UI/
        VUMeterView.swift
        NeedleArcView.swift
        FloatingMeterWindow.swift
        SettingsPopover.swift
```


---

## v0.2 Enhancements & Calibration Reference (Broadcast Engineering Spec)

### 1. Built-in Reference Test Tone Generator (`ToneGeneratorService.swift`)
- **Frequency:** 400 Hz (SMPTE / NAB broadcast calibration standard; secondary switch for 1 kHz).
- **Calibrated Line-Level Equivalents:**
  - **`0 VU = +4 dBu = 1.228 V RMS`** (Standard pro-audio line level across 600 Ω).
  - `0 dBu` = 0.7746 V RMS (`sqrt(0.001 W * 600 Ω)`).
  - `+4 dBu` = `0.7746 * 10^(4/20) = 1.228 V RMS`.
  - Consumer reference: `-10 dBV = 0.316 V RMS` (1 V RMS ref).
- **Tone Output & Calibration Loopback:**
  - Allows injecting a calibrated digital test tone directly into the ballistics engine to visually prove needle steady-state alignment at `0 VU`.
  - User can toggle tone ON/OFF to verify system alignment.

### 2. CoreAudio Input Device Selector (`AudioCaptureService.swift` v0.2)
- Enumerates all available hardware input devices via CoreAudio HAL (`AudioObjectGetPropertyData`).
- Populates an interactive device picker in the MenuBar popup:
  - USB Mics (e.g. Logitech, Shure, Rode)
  - Audio Interfaces (e.g. Focusrite, Universal Audio)
  - Built-in microphones and virtual loopbacks (BlackHole)
- Hot-swaps the active input device without restarting the app.


---

## Future Roadmap: ProVu Studio Tier (Multichannel & 5.1 Surround)

### 1. Multichannel CoreAudio Monitoring (JRiver, DAWs, & Post-Production)
- **Stereo Dual-Movement View:** Left / Right dual-needle side-by-side or concentric movements.
- **5.1 Cinema Surround Bridge:** 6 discrete calibrated ballistic movements:
  - Left (L), Center (C), Right (R)
  - Low-Frequency Effects (LFE / Sub)
  - Left Surround (Ls), Right Surround (Rs)
- **Compatibility:** Direct CoreAudio monitoring for **JRiver Media Center**, BlackHole multichannel loopbacks, and CoreAudio audio interfaces (Focusrite, MOTU, Apollo).
- **Target Commercial Tier:** ProVu Studio ( one-time).

---

## v0.3 Architecture: Simultaneous Dual-Meter (Needle + Short-Term LUFS)

### 1. Dual-Meter Visual Stack (`DualMeterContainerView.swift`)
- **Top Element:** Authentic Analog VU Meter Dial
  - 300 ms integration rise/fall (ANSI C16.5).
  - Red **True-Peak LED** mounted at top-right near `+3 VU`, flashing on `-1.0 dBTP` inter-sample peaks (4x oversampled).
- **Bottom Element:** Real-Time Short-Term LUFS Bar Graph (3-Second Sliding Window)
  - Color-Coded Segments:
    - `< -20 LUFS`: Cool Gray / Muted Blue (Too quiet for Zoom/streaming).
    - `-20 to -13 LUFS`: Broadcast Green (The creator sweet spot).
    - `> -12 LUFS`: Amber / Red (Over-compressed or approaching distortion).
  - **Peak-Hold Floating Tick:** Retains maximum short-term loudness for 5–10 seconds for easy pre-stream soundcheck.
- **Workflow Calibration Switch:**
  - **Streaming / Zoom Mode:** `0 VU = -14 LUFS`
  - **Broadcast / Film Mode:** `0 VU = -20 dBFS / -24 LUFS`
