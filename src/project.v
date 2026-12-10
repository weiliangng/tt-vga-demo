/*
 * Tiny Tapeout VGA project - default example (stripes pattern)
 * Based on the VGA Playground "Stripes" preset
 * (https://github.com/TinyTapeout/vga-playground, SPDX Apache-2.0, (c) Uri Shaked)
 *
 * ┌──────────────────────────────────────────────────────────────────────────┐
 * │ HOW TO ADD YOUR OWN DESIGN LATER:                                        │
 * │                                                                          │
 * │ 1. Develop & preview your design at https://vga-playground.com           │
 * │ 2. In the playground, rename your top module from `tt_um_vga_example`    │
 * │    to `tt_um_weiliangng_vga_demo` (must match `top_module` in            │
 * │    info.yaml and the instantiation in test/tb.v).                        │
 * │ 3. Either paste your logic into the "YOUR DESIGN" section below, or      │
 * │    add new files to src/ and list them in info.yaml (`source_files`)     │
 * │    AND in test/Makefile (`PROJECT_SOURCES`).                             │
 * │ 4. Push - the GDS action rebuilds automatically.                         │
 * └──────────────────────────────────────────────────────────────────────────┘
 */

`default_nettype none

module tt_um_weiliangng_vga_demo(
  input  wire [7:0] ui_in,    // Dedicated inputs
  output wire [7:0] uo_out,   // Dedicated outputs
  input  wire [7:0] uio_in,   // IOs: Input path
  output wire [7:0] uio_out,  // IOs: Output path
  output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
  input  wire       ena,      // always 1 when the design is powered, so you can ignore it
  input  wire       clk,      // clock
  input  wire       rst_n     // reset_n - low to reset
);

  // VGA signals
  wire hsync;
  wire vsync;
  wire [1:0] R;
  wire [1:0] G;
  wire [1:0] B;
  wire video_active;
  wire [9:0] pix_x;
  wire [9:0] pix_y;

  // TinyVGA PMOD pin mapping (uo_out drives the VGA Pmod):
  // uo_out = {hsync, B[0], G[0], R[0], vsync, B[1], G[1], R[1]}
  assign uo_out = {hsync, B[0], G[0], R[0], vsync, B[1], G[1], R[1]};

  // Unused outputs assigned to 0.
  assign uio_out = 0;
  assign uio_oe  = 0;

  // Suppress unused signals warning
  wire _unused_ok = &{ena, ui_in, uio_in};

  // The hvsync_generator produces the 640x480@60Hz VGA timing and
  // reports the current pixel position (pix_x, pix_y) and whether the
  // beam is in the visible area (video_active). Keep this instance -
  // your design just consumes pix_x / pix_y / video_active.
  hvsync_generator hvsync_gen(
    .clk(clk),
    .reset(~rst_n),
    .hsync(hsync),
    .vsync(vsync),
    .display_on(video_active),
    .hpos(pix_x),
    .vpos(pix_y)
  );

  // ════════════════════════════════════════════════════════════════════
  //  YOUR DESIGN STARTS HERE
  //  (Below is the default "stripes" example - replace freely)
  // ════════════════════════════════════════════════════════════════════

  reg [9:0] counter;

  wire [9:0] moving_x = pix_x + counter;

  assign R = video_active ? {moving_x[5], pix_y[2]} : 2'b00;
  assign G = video_active ? {moving_x[6], pix_y[2]} : 2'b00;
  assign B = video_active ? {moving_x[7], pix_y[5]} : 2'b00;

  always @(posedge vsync, negedge rst_n) begin
    if (~rst_n) begin
      counter <= 0;
    end else begin
      counter <= counter + 1;
    end
  end

  // ════════════════════════════════════════════════════════════════════
  //  YOUR DESIGN ENDS HERE
  // ════════════════════════════════════════════════════════════════════

  // Suppress unused signals warning
  wire _unused_ok_ = &{moving_x, pix_y};

endmodule
