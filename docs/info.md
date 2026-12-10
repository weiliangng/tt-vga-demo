<!---

This file is used to generate your project datasheet. Please fill in the information below and delete any unused
sections.

You can also include images in this folder and reference them in the markdown. Each image must be less than
512 kb in size, and the combined size of all images must be less than 1 MB.
-->

## How it works

This project is the default **VGA Playground "Stripes" example** design, packaged as a Tiny Tapeout project. It generates a 640x480 @ 60 Hz VGA signal (25.175 MHz pixel clock) and displays an animated diagonal stripes pattern.

The `hvsync_generator` module produces the horizontal and vertical sync timing for the standard 640x480 VGA mode, and reports the current beam position as `pix_x` / `pix_y`, plus a `video_active` flag that is high only while the beam is inside the visible area.

The stripes pattern is generated purely combinationally from the beam position: the pattern is formed from selected bits of `pix_x` (shifted by a per-frame `counter`, which increments once per frame to animate the stripes scrolling) and `pix_y`. Each of the R, G, B channels is 2 bits wide, giving 64 possible colors.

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

## How to test

Connect a TinyVGA Pmod (VGA output) to the Tiny Tapeout demo board output header, attach a VGA monitor, and watch the animated stripes scroll across the screen. The design needs no inputs - the pattern animates by itself.

You can also preview the design in the browser: open [VGA Playground](https://vga-playground.com/?repo=https://github.com/weiliangng/tt-vga-demo).

## External hardware

A TinyVGA Pmod (or compatible VGA DAC) connected to the output pins, plus a VGA monitor.
