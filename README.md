# ProVu — Calibrated Analog VU Meter Companion for macOS Creators

> **Studio-grade analog ballistic VU metering & broadcast loudness monitoring right on your macOS menu bar. Designed for Screen Studio, Loom, OBS, and podcast creators.**

---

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

## Creator Background & Pedigree

Created by **Derek Casari (@Voltarr / Voltarr Labs)**, veteran broadcast systems engineer with 20 years at **20th Century Fox** and 30+ years in broadcast, recording, TV, and motion picture audio production.

---

## Target Audience & Commercial Model

- **Target Audience:** Screencasters, video course creators, podcasters, YouTube developers, and audio engineers.
- **Pricing:** $19.00 – $29.00 One-Time Purchase (Mac App Store / Gumroad / Stripe).
- **License:** Commercial Proprietary (Voltarr Labs).
