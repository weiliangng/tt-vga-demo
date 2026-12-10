/*
 * "Drop" ASIC audio/visual demo. No CPU, no GPU, no RAM!
 * Racing the beam, straight to VGA 640x480@60Hz.
 * 3456 logic gates, 160 x 220 microns silicon area.
 * Entry to Tiny Tapeout Demoscene 2024 competition:
 *   https://tinytapeout.com/competitions/demoscene/
 *
 * Full version: https://github.com/rejunity/tt08-vga-drop
 * VGA video recording: https://youtu.be/jJBU0J2ceMM
 * Live recording from FPGA: https://youtu.be/rCupc2soGqo
 *
 * Copyright (c) 2024 Renaldas Zioma, Erik Hemming and Matthias Kampa
 * Code is based on the VGA examples by Uri Shaked
 * Inspired by "Memories" 256b demo by Desire
 * SPDX-License-Identifier: Apache-2.0
 *
 * MODIFIED: added a pseudo-random "glitcher" that corrupts hardcoded
 * values in short pulses roughly once per second (see GLITCHER below).
 *
 * Tiny Tapeout integration: top module renamed from tt_um_vga_example
 * to tt_um_weiliangng_vga_demo to match info.yaml and test/tb.v.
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

  // TinyVGA PMOD https://github.com/mole99/tiny-vga
  assign uo_out = {hsync, B[0], G[0], R[0], vsync, B[1], G[1], R[1]};

  // Unused outputs assigned to 0.
  assign uio_out = 0;
  assign uio_oe  = 0;

  // Suppress unused signals warning
  wire _unused_ok = &{ena, ui_in, uio_in};

  // Generate VGA signal, x and y coordinates
  wire [9:0] x;
  wire [9:0] y;
  wire video_active;  
  hvsync_generator hvsync_gen(
    .clk(clk),
    .reset(~rst_n),
    .hsync(hsync),
    .vsync(vsync),
    .display_on(video_active),
    .hpos(x),
    .vpos(y)
  );

  // Music synthesis is not included, check the full version: https://github.com/rejunity/tt08-vga-drop
  // Only small part of music code that provides parameters for visuals is here
  wire [12:0] timer = {frame_counter, frame_counter_frac};
  wire beats_1_3 = timer[5:4] == 2'b10;
  wire [4:0] envelopeB = 5'd31 - timer[3:0]*2;

  wire signed [9:0] frame = frame_counter[6:0];

  // ------------------------------------------------------------------
  // GLITCHER
  //
  // A 16-bit LFSR (advanced once per scanline) drives a frame timer
  // that alternates between:
  //   - a glitch pulse: 6..21 frames  (~100..350 ms at 60 fps)
  //   - a quiet period: 35..66 frames (so a full cycle averages ~1 s)
  //
  // At the START of each glitch pulse, the LFSR latches a random
  // "mutation set" (g_* registers). The pulse then corrupts the demo
  // coherently, and every pulse corrupts it differently:
  //   1. scene pacing (g_step): the frame counter freezes, fast-forwards
  //      or plays BACKWARDS
  //   2. radius (g_zoom): XOR bias on the zoom factor changes the
  //      drop/ring size, and the contraction rate inside the multiply
  //   3. width (g_wid): biases the zoom window shift, thinning or
  //      fattening the rings and tunnel
  //   4. colors (g_color): swap R/G channels, invert the image, or the
  //      classic XOR palette scramble (only 1-in-4 pulses)
  //   5. warp (g_wamp): per-scanline displacement of the image center,
  //      amplitude 0 / ±4 / ±8 / ±16 pixels
  //   6. scene flash (g_scene): random scene override, only in ~half
  //      of the pulses
  // ------------------------------------------------------------------
  reg  [15:0] glitch_rnd;
  reg         glitch_active;
  reg  [5:0]  glitch_timer;
  reg         glitch_d;

  // Per-pulse "mutation set": latched from the LFSR when a glitch pulse
  // starts, so each pulse corrupts the scene in a different *coherent*
  // way instead of always applying the same noise overlay.
  reg [1:0] g_step;    // frame counter step: 0=freeze, 1=+2, 2=+3, 3=rewind
  reg [1:0] g_color;   // 0=none, 1=swap R/G, 2=invert, 3=XOR scramble
  reg [1:0] g_wamp;    // scanline warp amplitude: 0=off, 1=±4, 2=±8, 3=±16 px
  reg [1:0] g_wid;     // ring/tunnel width shift bias (0..3)
  reg [5:0] g_zoom;    // zoom XOR bias -> mutates drop/ring radius
  reg       g_scene;   // allow random scene override during this pulse

  wire glitch_tick_frame = (x == 0) && (y == 0);
  wire glitch_tick_line  = (x == 0) && video_active;
  wire glitch_start      = glitch_active & ~glitch_d;

  always @(posedge clk) begin
    if (~rst_n) begin
      glitch_rnd    <= 16'hBEEF;
      glitch_active <= 1'b0;
      glitch_timer  <= 6'd60;
      glitch_d      <= 1'b0;
      g_step        <= 2'd1;
      g_color       <= 2'd0;
      g_wamp        <= 2'd0;
      g_wid         <= 2'd0;
      g_zoom        <= 6'd0;
      g_scene       <= 1'b0;
    end else begin
      glitch_d <= glitch_active;

      // new entropy once per scanline
      if (glitch_tick_line || glitch_tick_frame)
        glitch_rnd <= {glitch_rnd[14:0],
                       glitch_rnd[15]^glitch_rnd[13]^glitch_rnd[12]^glitch_rnd[10]};

      // glitch state machine ticks once per frame (~60 fps)
      if (glitch_tick_frame) begin
        if (glitch_timer == 6'd0) begin
          glitch_active <= ~glitch_active;
          glitch_timer  <= glitch_active ? 6'd35 + {1'b0, glitch_rnd[4:0]}  // quiet: ~0.6..1.1 s
                                         : 6'd6  + {1'b0, glitch_rnd[3:0]}; // glitch: ~100..350 ms
        end else
          glitch_timer <= glitch_timer - 6'd1;
      end

      // latch a fresh mutation set at the start of each glitch pulse
      if (glitch_start) begin
        g_step  <= glitch_rnd[1:0];
        g_color <= glitch_rnd[3:2];
        g_wamp  <= glitch_rnd[5:4];
        g_wid   <= glitch_rnd[7:6];
        g_zoom  <= glitch_rnd[15:10];
        g_scene <= glitch_rnd[8];
      end
    end
  end

  wire glitch = glitch_active;

  // scene pacing mutation: normal +1, else freeze / fast-forward / rewind
  reg [2:0] frame_step;
  always @* begin
    case (g_step)
      2'd0:    frame_step = 3'd0;  // freeze the demo
      2'd1:    frame_step = 3'd2;  // fast forward
      2'd2:    frame_step = 3'd3;  // faster
      default: frame_step = 3'd7;  // -1: play backwards
    endcase
  end
  wire [2:0] fc_step = glitch ? frame_step : 3'd1;

  // scanline warp with LFSR-selected amplitude
  wire        warp_on = glitch & (g_wamp != 2'd0);
  wire [1:0]  wsh     = 2'd3 - g_wamp;   // 1->>>2 (±4), 2->>>1 (±8), 3->>>0 (±16)
  wire signed [9:0] warp_x = $signed({{5{glitch_rnd[4]}},  glitch_rnd[3:0]}) >>> wsh;
  wire signed [9:0] warp_y = $signed({{5{glitch_rnd[10]}}, glitch_rnd[9:6]}) >>> wsh;

  wire signed [9:0] offset_x = frame/2 + (warp_on ? warp_x : 10'sd0);
  wire signed [9:0] offset_y = frame   + (warp_on ? warp_y : 10'sd0);

  wire signed [9:0] center_x = 320+offset_x;
  wire signed [9:0] center_y = 240+offset_y;
  wire signed [9:0] p_x = x - center_x;
  wire signed [9:0] p_y = y - center_y + (beats_1_3 & part==6)*(envelopeB>>1)
                                       + (beats_1_3 & part==1)*(16-envelopeB>>1);

  reg signed [17:0] r1;
  reg signed [18:0] r2;
  wire signed [19:0] r = 2*(r1 - center_y*2) + r2 - center_x*2 + 2;

  reg signed [13:0] title_r;
  reg [5:0] title_r_pixels_in_scanline;

  always @(posedge clk) begin
    if (~rst_n) begin
      r1 <= 0;
      r2 <= 0;
      title_r <= 0;
      title_r_pixels_in_scanline <= 0;
    end else begin
      if (vsync) begin
        r1 <= 0;
        r2 <= 0;
      end

      // no square/mul optimisation for iteratively calculating r = p_x^2+p_y^2
      if (video_active & y == 0) begin
        if (x < center_y)
          r1 <= r1 + center_y;
      end else if (x == 640) begin
        // need to calculate (320+offset)^2
        //  (320+offset) * (320+offset) = 320*320 + 2*320*offset + offset*offset
        r2 <= 320*320; // remainder is calculated in the next block
      end else if (x > 640) begin
        // remainder of (320+offset)^2 from the above ^^^
        if (x-640 <= offset_x)
          r2 <= r2 + 2*320 + offset_x;
      end else if (video_active & x == 0) begin
        r1 <= r1 + 2*p_y + 1;
      end else if (video_active) begin
        r2 <= r2 + 2*p_x + 1;
      end

      // 60 pixels circle for the title text "Drop"
      // calculate the number of pixels in the circle per scanline, store in the register
      // to reuse it for all 4 symbols 'D', 'r', 'o', 'p'
      if (!video_active & y[6:0] == 0) begin
        title_r <= 64*64+64*64;
      end else if (x == 640) begin
        title_r <= title_r + 2*(y[6:0]-64)+1 - 64*2;
        title_r_pixels_in_scanline <= 0;
      end else if (x > 640 && x < 640+128) begin
        title_r <= title_r + 2*(x[6:0]-64)+1;
        if (x > 640+64 & title_r < 60*60)
          title_r_pixels_in_scanline <= title_r_pixels_in_scanline + 1; // count pixels in circle for each scanline
      end
    end
  end

  // ------------------------------------------------------------------
  // PIPELINED ZOOM / COLOR MATH (timing closure at 25.175 MHz)
  //
  // The original design computed dot = (r * (128-frame)) >> shift and
  // dot2 = (dot[7:0]^2 * frame) >> shift2 combinationally in a single
  // clock cycle - a chain of two large multipliers that cannot meet
  // timing on gf180mcuD. The math is now split into pipeline stages,
  // one multiplier per stage:
  //
  //   stage A: (r >>> shift)[14:0] * zoom          -> dot_r    (reg)
  //   stage B: dot_r * dot_r                       -> dot_sq_r (reg)
  //   stage C: (dot_sq_r >>> shift2)[13:0] * frame -> dot2_r   (reg)
  //   stage D: out / palette (combinational)
  //
  // The multiplier inputs are "windowed" down to the bits that can
  // influence the final 8-bit results (20x8 -> 15x8, 16x7 -> 14x7).
  // Windowing introduces at most ±2 LSB error in dot/dot2, which is
  // invisible in the rendered image.
  //
  // Everything the palette consumes is delayed by 3 cycles to match
  // the pipeline, shifting the picture 3 pixels to the right (the
  // hsync/vsync outputs are NOT delayed, so the VGA signal stays
  // valid).
  // ------------------------------------------------------------------
  reg  [7:0]  dot_r;
  reg  [15:0] dot_sq_r;
  reg  [7:0]  dot2_r;
  reg  [7:0]  dot_d1, dot_d2;
  reg  [7:0]  stripes_d1, stripes_d2, stripes_d3;
  reg  [7:0]  fterm_d1, fterm_d2, fterm_d3;
  reg         title_d1, title_d2, title_d3;
  reg  [2:0]  part_d1, part_d2, part_d3;
  reg         va_d1, va_d2, va_d3;
  reg         fc96_d1, fc96_d2, fc96_d3;

  wire [7:0]  zoom_raw  = 8'd128 - frame[6:0];                              // 1..128
  // glitch mutates the zoom factor -> changes the drop/ring radius
  wire [7:0]  zoom      = glitch ? (zoom_raw ^ {2'b00, g_zoom}) : zoom_raw;
  wire [3:0]  dot_shift = 4'd9 + (({1'b0, frame[6:4]} + 4'd1) >> 1);        // 9..13
  wire signed [19:0] r_shifted = r >>> (dot_shift - 4'd7);                  // shift 2..6
  wire [14:0] r_win     = r_shifted[14:0];
  wire [22:0] dot_prod  = r_win * zoom;                                     // == original dot[7:0]

  wire [15:0] dot_sq    = dot_r * dot_r;
  wire        zoom_mode = part_d1 == 5 | part_d1 == 6;
  // glitch biases the window shift -> thins/fattens rings & tunnel
  wire [3:0]  s2        = (zoom_mode ? 4'd9 : 4'd7) + {2'b00, g_wid};
  wire [13:0] dsq_win   = dot_sq >> s2;
  // glitch mutates the contraction rate (frame) inside the multiply
  wire [6:0]  frame_eff = glitch ? (frame[6:0] ^ {3'b000, g_zoom[3:0]}) : frame[6:0];
  wire [20:0] dot2_prod = dsq_win * frame_eff;                             // == original dot2[7:0]

  // mode A/B select different angle and zoom factor for the stripes
  // if neither mode A nor B is chosen, then it's a tunnel effect
  wire mode_a = part == 0 | part == 1 | part == 2 | part == 5;
  wire mode_b = part == 0 | part == 4; // circles are closer
  wire [7:0] stripes =   p_y*mode_a - p_x/2*mode_a +
                            p_y*(frame[7:5]+1'd1)*mode_b - p_x*(frame[6:5]+1'd1)*mode_b;

  // fractal term: low 8 bits of -(y & 0x7f & p_x) + (r>>11)
  wire [7:0] fterm = -(y & 8'h7f & p_x) + (r>>11);

  wire        fractal_mode_d3 = part_d3 == 1 | part_d3 == 6;
  wire [7:0]  out = fractal_mode_d3 ? fterm_d3 : dot2_r + stripes_d3;

  always @(posedge clk) begin
    if (~rst_n) begin
      dot_r <= 0; dot_sq_r <= 0; dot2_r <= 0;
      dot_d1 <= 0; dot_d2 <= 0;
      stripes_d1 <= 0; stripes_d2 <= 0; stripes_d3 <= 0;
      fterm_d1 <= 0; fterm_d2 <= 0; fterm_d3 <= 0;
      title_d1 <= 0; title_d2 <= 0; title_d3 <= 0;
      part_d1 <= 0; part_d2 <= 0; part_d3 <= 0;
      va_d1 <= 0; va_d2 <= 0; va_d3 <= 0;
      fc96_d1 <= 0; fc96_d2 <= 0; fc96_d3 <= 0;
    end else begin
      dot_r      <= dot_prod[14:7];
      dot_sq_r   <= dot_sq;
      dot2_r     <= dot2_prod[13:6];
      dot_d1     <= dot_r;
      dot_d2     <= dot_d1;
      stripes_d1 <= stripes;      stripes_d2 <= stripes_d1;  stripes_d3 <= stripes_d2;
      fterm_d1   <= fterm;        fterm_d2   <= fterm_d1;    fterm_d3   <= fterm_d2;
      title_d1   <= title;        title_d2   <= title_d1;    title_d3   <= title_d2;
      part_d1    <= part;         part_d2    <= part_d1;     part_d3    <= part_d2;
      va_d1      <= video_active; va_d2      <= va_d1;       va_d3      <= va_d2;
      fc96_d1    <= (frame_counter[6:0] >= 7'd96); fc96_d2 <= fc96_d1; fc96_d3 <= fc96_d2;
    end
  end

  // generate title pixels
  wire ringR = y[9:7] == 3'b010 & |x[9:7] & (x[6:0] < title_r_pixels_in_scanline) &
      ~(y[6] & (x[9:7] == 2));
  wire ringL = y[9:7] == 3'b010 & x[9:7] == 3'b010 & (~x[6:0] < title_r_pixels_in_scanline);
  // column on every odd 64 pixel sections except 0, 5 and 8th:
  //    .DDRR.OPP.
  //    012345678 
  wire columns = x[6] & x[8:6] != 5 & ~x[9] & (y[9:7] == 2 | y[9:7] == 3) & y[7:0] > 4 & (y[7:0] < 124 | x[8]);
  wire title = ringR | ringL | columns;
  
  // 0: title + wakes
  // 1: red/golden Sierpinsky fractal
  // 2: drop zoom 1
  // 3: tunnel
  // 4: red wakes
  // 5: drop zoom 2
  // 6: multi-color Sierpinsky fractal
  // 7: title + tunnel

wire [2:0] part_org = frame_counter[9-:3];
// during a glitch pulse, randomly override the scene selection - but only
// in pulses whose mutation set allows it (about half)
wire [2:0] part = (glitch & g_scene & glitch_rnd[15]) ? glitch_rnd[7-:3] : part_org;

// Palette consumes the pipeline-delayed versions of part/out/title/dot,
// so every term describes the same pixel (3 cycles ago).
wire [5:0] rgb_org =
  (~va_d3) ? 6'b00_00_00 :
  (part_d3 == 0) ? { &out[5:3] | title_d3 ? 6'b11_11_11 : 6'b00_00_00 } :           // title + wakes
  (part_d3 == 1) ? { &out[5:2] * out[1-:2], &out[6:0] * out[1-:2], 2'b00 } :     // red/golden Sierpinsky
  (part_d3 == 3) ? { |out[7:6] ? {4'b11_00, dot_d2[6:5]} : out[5:4] } :             // tunnel
  (part_d3 == 4) ? { &out[6:4] * 6'b11_00_00 | &out[6:3]*dot_d2[7]*6'b00_00_10 } :  // red wakes
  (part_d3 == 6) ? { out[7-:2], out[6-:2], out[5-:2] } :                         // multi-color Sierpinsky
  (part_d3 == 7) ? { |out[7:6] ? {4'b11_00, dot_d2[6:5]} : out[5:4] } |
                { 6{title_d3 & fc96_d3 }  } :                 // title + tunnel, the title is delayed by 1.5 beat
                { out[7-:2], out[7-:2], out[7-:2] } | {4'b0,~dot_d2[6-:2]};

// glitch color effects, selected per pulse by the mutation set:
//   0: geometry-only (no color change)  1: swap R/G channels
//   2: invert (visible area only)       3: XOR palette scramble (the old static)
wire [5:0] glitch_palette = {glitch_rnd[13:12], glitch_rnd[11:10], glitch_rnd[9:8]};
wire [1:0] cmode   = glitch ? g_color : 2'd0;
wire [5:0] rgb_swap  = {rgb_org[3:2], rgb_org[5:4], rgb_org[1:0]};
wire [5:0] rgb_invt  = rgb_org ^ {6{va_d3}};
wire [5:0] rgb_scram = rgb_org ^ (glitch_palette & {6{va_d3}});
assign {R,G,B} = (cmode == 2'd1) ? rgb_swap  :
                 (cmode == 2'd2) ? rgb_invt :
                 (cmode == 2'd3) ? rgb_scram :
                 rgb_org;

  reg [11:0] frame_counter;
  reg frame_counter_frac;
  always @(posedge clk) begin
    if (~rst_n) begin
      frame_counter <= 0;
      frame_counter_frac <= 0;

    end else begin
      
      if (x == 0 && y == 0) begin
        // step is normally +1; during a glitch pulse the mutation set can
        // freeze, fast-forward or rewind the demo timeline
        frame_counter <= frame_counter + fc_step;
      end
    end
  end

endmodule
