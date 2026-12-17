# Zenith Audio - Phase 6 Upgrade Proposals

This document outlines the proposed options for **Phase 6: Audio Core & DSP Expansion** to elevate the Zenith Audio application.

---

## Proposed Options

### Option B: Advanced DSP Audio Effects (Reverb & Delay)
- **C++ DSP Core Additions:**
  - **Feedback Delay Line (Echo):** A configurable ring buffer in C++ to achieve tempo-synced or millisecond-based delay, complete with FeedBack and Dry/Wet mix parameters.
  - **Schroeder Reverb (Ambient Space):** Cascade of four comb filters in parallel followed by two allpass filters in series to synthesize smooth diffuse reverberation.
- **Dart UI Additions:**
  - Glassmorphic panels containing modern rotary knobs (Rotary Knobs/Radial Sliders) for Reverb Size, Decay, Delay Time, Feedback, and Mix.

### Option C: Visualizer Modes Expansion (VU Meters & Polar Graphs)
- **New Visualization Modes:**
  - **Vintage Analog VU Meters:** Dual needles (left and right channels) with physical physics modeling (inertia, acceleration, overshoot, and decay) reacting to peak signal decibels.
  - **Circular Polar Spectrum:** A rotating ring visualizer where FFT magnitude bands expand outwards from a circular player center.
- **Dart UI Additions:**
  - A toggling toolbar on the player card to switch visualization shaders seamlessly.

### Option D: Custom Headphone EQ Profiles (Harman Target)
- **Target Curve DSP Matching:**
  - Read standard parametric equalizer headphone correction profiles (Harman Target Curve).
  - Automatically calculate compensations for popular headphones (e.g., Sennheiser HD600, Sony WH-1000XM4, Beyerdynamic DT990) to normalize their frequency response.
- **Dart UI Additions:**
  - A search and select dropdown of over 100+ headphone models to auto-configure the 10-band EQ.
