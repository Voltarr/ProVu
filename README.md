# ProVu — Calibrated Analog VU Meter Companion for macOS Creators

[![Purchase ProVu](https://img.shields.io/badge/Instant%20Download-Stripe%20%2419-blue?style=for-the-badge&logo=stripe)](https://buy.stripe.com/fZu3cnfUF3Wl7lCfw85os01)

> **Studio-grade analog ballistic VU metering & broadcast loudness monitoring right on your macOS menu bar. Designed for Screen Studio, Loom, OBS, and podcast creators.**

---


## Key Features (v0.1.1)

- **Universal 2 Binary:** Native high-performance execution on both Apple Silicon (M1–M4) and Intel-based Macs (Core i5/i7/i9).
- **Analog Ballistic VU Movement:** Standardized 300 ms rise/fall integration time calibrated to 0 VU.
- **ITU-R BS.1770 Loudness Monitoring:** Integrated true-peak detection and short-term LUFS metering.
- **Calibrated Monitoring Modes:**
  - **Streaming / Zoom [-14]:** 0 VU = -14 dBFS RMS, target -14 LUFS.
  - **Broadcast / Film [-24]:** 0 VU = -20 dBFS RMS, target -24 LUFS.
- **Smart Channel Selection:**
  - For multi-channel interfaces (Focusrite, Apollo, MOTU): select `Ch 1 (Mono)` [default unity gain], `Ch 2 (Mono)`, or `Stereo (L+R)`.
  - Single-channel mics (webcams, USB mics) auto-detect and meter 1:1.
- **Audible Reference Tone Generator:** Built-in 400 Hz and 1 kHz precision sine wave for meter self-test, with optional speaker/output routing (strictly muted by default for safety).
- **Instant Stream Mute:** One-click mute in the menu bar to pause metering and release the macOS microphone privacy indicator.
- **Floating Always-On-Top Panel:** Resizable, draggable borderless meter panel with adjustable opacity that stays above your DAW, editor, or browser.

## The Problem

Modern screencasters and desktop creators rely on uncalibrated consumer software green-bars (in Screen Studio, Loom, Zoom, QuickTime, and macOS System Settings). 

These consumer meters:
- Lack standardized reference levels (no concept of `0 VU = -18 dBFS`).
- Have zero ballistic modeling (no 300ms rise/fall integration time).
- Miss inter-sample True-Peak clipping that distorts on mobile speakers and YouTube.
- Force audio-conscious creators to guess their actual headroom.

Professional DAW metering plugins (like Klanghelm VUMT or Waves VU) exist, but **only run inside DAWs** (Pro Tools, Logic, Reaper). You cannot float a DAW plugin over Screen Studio while recording a desktop demo.

---

## The Solution: ProVu

ProVu is a lightweight, native macOS menu-bar and floating desktop companion providing:
- **Calibrated ANSI C16.5 Analog Ballistics:** True 300ms needle rise/fall time modeled on vintage Western Electric & BBC broadcast meters.
- **Selectable Digital Reference:** Switchable between `-18 dBFS`, `-14 dBFS`, and `-20 dBFS` for 0 VU.
- **Broadcast Loudness & True-Peak Monitoring:**
  - Integrated LUFS target indicators (`-14 LUFS` for YouTube/Spotify, `-16 LUFS` for Podcasts).
  - True-Peak (`dBTP`) inter-sample ceiling warning light (`-1.0 dBTP`).
  - Switchable ballistic standards: ANSI VU, BBC PPM (Type IIa), EBU R128, and DIN/Nordic.
- **Zero-Latency Native Architecture:** Built in pure Swift + SwiftUI with Apple CoreAudio / AVAudioEngine. Sub-15MB RAM footprint with sub-millisecond audio capture.
- **Floating Always-On-Top Mini-Widget:** Sits quietly in the corner of your screen or directly in the macOS menu bar while recording without obstructing your workspace.

---


---

## Pro-Audio Standards & Calibration Math

ProVu is calibrated to authentic **broadcast engineering standards**, bridging the digital-to-analog domain:

### Key Standards & Mathematical Reference:
- **0 VU = +4 dBu = 1.228 V RMS:** Standard VU meters in professional broadcast consoles and tape machines are calibrated so that a `0 VU` reading corresponds to a `+4 dBu` nominal line level.
- **The 0 dBu Reference:** `0 dBu` is defined as the voltage required to dissipate 1 milliwatt of power across a 600-ohm load, which equals **0.7746 V RMS** (`sqrt(0.001 W * 600 Ω)`).
- **Calculating +4 dBu:** `0.7746 * 10^(4/20) = 1.228 V RMS` (commonly referenced as 1.23 V RMS).
- **Consumer Comparison:** Consumer gear operates at `-10 dBV`, which equals **0.316 V RMS** (referenced to 1 V RMS rather than 0.775 V RMS).

### Important Physical Caveats:
- **Steady-State Sine vs. Speech:** The `1.228 V RMS` equivalence strictly applies to a steady-state sine wave (400 Hz SMPTE tone or 1 kHz tone). Because real mechanical and modeled VU meters have an **ANSI C16.5 300 ms integration time**, complex dynamic signals (like human speech or percussive music) exhibit much higher instantaneous peak voltages (typically 8–14 dB higher) when the meter averages around `0 VU`.
- **v0.2 Built-in Tone Generator:** ProVu includes an internal reference 400 Hz test tone generator so you can visually prove needle calibration at `0 VU = -18 dBFS`.

### Three Steps to Set Dialogue with a VU Meter:
1. **Calibrate Reference Tone:** Set your 0 VU reference to match your delivery standard (`-20 dBFS` for US broadcast/film, `-18 dBFS` for EBU/streaming, or `-14 LUFS` for streaming voice).
2. **Adjust Mic/Clip Gain:** Speak normally and adjust input gain until typical conversational speech hovers naturally around **`0 VU`** (averaging between `-3 VU` and `+1 VU`). Avoid pinning the needle past `+2` to `+3 VU`.
3. **Check Instantaneous Peaks & Loudness:** Watch the **`-1.0 dBTP` Peak LED** (to catch plosives and laughs) and the **Short-Term LUFS bar** below the needle to ensure your session hits delivery specs without clipping.

### LUFS vs. LKFS (The Technical Truth):
- **Identical Measurement Scale:** **LUFS** (Loudness Units relative to Full Scale, EBU R128) and **LKFS** (Loudness, K-weighted, relative to Full Scale, ITU-R BS.1770 / ATSC A/85) measure the exact same physical property. On both meters, **1 unit = 1 dB**.
- **Equivalence:** A reading of `-14 LUFS` is mathematically identical to `-14 LKFS`.
- Both apply standardized K-weighting curves to approximate human ear sensitivity and use smart gating so conversational pauses do not artificially drag down your integrated loudness reading.

---

## Creator Background & Pedigree

Created by **Derek Casari (@Voltarr / Voltarr Labs)**, veteran broadcast systems engineer with 20 years at **20th Century Fox** and 30+ years in broadcast, recording, TV, and motion picture audio production.

---

## Target Audience & Commercial Model

- **Target Audience:** Screencasters, video course creators, podcasters, YouTube developers, and audio engineers.
- **Pricing:** $19.00 – $29.00 One-Time Purchase (Mac App Store / Gumroad / Stripe).
- **License:** Commercial Proprietary (Voltarr Labs).

---

## The Engineering: Why Streaming is 6 dB to 10 dB Hotter

| Platform / Standard | Target Loudness | Reference Level | Typical Headroom | Primary Playback Environment |
| :--- | :--- | :--- | :--- | :--- |
| **Streaming / Web** (YouTube, Spotify, Apple Podcasts) | **-14 LUFS** | 0 VU = -14 dBFS RMS | 1 dB true-peak margin | Mobile earbuds, laptops, noisy ambient environments |
| **Broadcast / TV** (US CALM Act ATSC A/85, EBU R128) | **-24 LUFS** | 0 VU = -20 dBFS RMS | 10 dB to 14 dB | Living room television, home surround sound |
| **Theatrical Film** (SMPTE RP155 / Film Sound) | **-20 to -24 LUFS** | 0 VU = -20 dBFS RMS | 20 dB dynamic headroom | Sound-treated cinemas, mastering dub stages |

### Why Modern Podcasts Need -14 LUFS
Traditional post-production engineers are accustomed to -24 LUFS television mixing. However, over 70% of podcasts and mobile video are consumed on **smartphones, laptops, and AirPods in noisy environments** (subways, streets, gyms). 

Small mobile micro-speakers have limited dynamic range. If dialogue is mixed at -24 LUFS, listeners crank their phone volume to 100% and still struggle with speech intelligibility. Normalizing speech to **-14 LUFS** ensures crisp, effortless vocal presence above the ambient noise floor while preserving essential dynamic punch.

ProVu's dual-mode switch lets you toggle between traditional cinematic/broadcast dynamics (-24) and streaming vocal reality (-14) with a single click.
