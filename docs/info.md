<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

This project is a modified version of the **"Drop"** ASIC demoscene entry (based on [rejunity/tt08-vga-drop](https://github.com/rejunity/tt08-vga-drop), Apache-2.0). It is a pure HDL audio/visual demo: no CPU, no GPU, no RAM — it *races the beam*, computing every pixel of the 640x480@60Hz VGA signal (25.175 MHz pixel clock) on the fly as the scanline is drawn. The zoom arithmetic is pipelined so the design closes timing at 25 MHz on GF180MCU.

The `hvsync_generator` module produces the horizontal/vertical sync timing and reports the current beam position (`x`, `y`). Clever incremental arithmetic (no multipliers or framebuffers) computes the visuals per scanline: circle/stripes/tunnel effects, a Sierpinsky fractal, and the "Drop" title rings. A 12-bit frame counter drives the scene sequencing — the demo cycles through 8 "parts" (title + wakes, fractals, drop zooms, tunnel, wakes).

**The modification — a "glitcher"**: a 16-bit LFSR, advanced once per scanline, drives a frame timer that alternates between short glitch pulses (~100–350 ms) and quiet periods (~0.6–1.1 s, roughly one glitch per second). At the start of each pulse the LFSR latches a random **mutation set**, and the pulse corrupts the demo coherently — every pulse fails differently:

1. **Scene pacing** — the frame counter freezes, fast-forwards or plays *backwards*
2. **Radius** — an XOR bias on the zoom factor changes the drop/ring size, and the contraction rate inside the zoom multiplier
3. **Width** — a bias on the zoom window shift thins or fattens the rings and tunnel
4. **Colors** — swap the R/G channels, invert the image, or (in only ~1 of 4 pulses) the classic XOR palette scramble
5. **Warp** — per-scanline displacement of the image center, amplitude randomly 0 / ±4 / ±8 / ±16 pixels
6. **Scene flash** — random scene override, only in about half of the pulses

The 8 output pins map directly to the TinyVGA Pmod pinout:

| Pin | Signal |
| --- | ------ |
| uo[0] | R1 (red, MSB) |
| uo[1] | G1 (green, MSB) |
| uo[2] | B1 (blue, MSB) |
| uo[3] | VSync |
| uo[4] | R0 (red, LSB) |
| uo[5] | G0 (green, LSB) |
| uo[6] | B0 (blue, LSB) |
| uo[7] | HSync |

The 8 input pins are unused (reserved for future interactivity).

## How to test

Connect a TinyVGA Pmod (VGA output) to the Tiny Tapeout demo board output header, attach a VGA monitor, and watch the "Drop" demo — tunnel, fractal and zoom scenes cycling with the title — interrupted by a pseudo-random glitch roughly once per second.

You can also preview the design in the browser: open [VGA Playground](https://vga-playground.com/?repo=https://github.com/weiliangng/tt-vga-demo).

Original demo video (without the glitcher): https://youtu.be/jJBU0J2ceMM

## External hardware

A TinyVGA Pmod (or compatible VGA DAC) connected to the output pins, plus a VGA monitor.
