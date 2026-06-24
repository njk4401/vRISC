/*****************************************************************************\
| File: pm_cache.v
| Specs: 16-bit | 2-Way Set Associativity
| Address Structure: TAG=10-bit | GROUP=2-bit | WORD=4-bit
| Author: Nick Klaiber
| Written: 6 May 2026
\*****************************************************************************/
`timescale 1ps / 1ps

module pm_cache#(
  parameter INIT_FILE = "../etc/pm_init.mif"
)(
  input rst,           // Synchronous reset
  input clk,           // Clock
  input  [15:0] addr,  // Address
  output [15:0] data,  // Data at address
  output ready         // Whether data is valid
);

integer i, j, k;

/*===========================================================================*\
| State Machine Encoding
\*===========================================================================*/
localparam FSM_IDLE  = 1'b0;
localparam FSM_FETCH = 1'b1;

localparam FSM_FETCH_TAG  = 2'b00;
localparam FSM_FETCH_WAIT = 2'b01;
localparam FSM_FETCH_FILL = 2'b11;
localparam FSM_FETCH_DONE = 2'b10;

/*===========================================================================*\
| Address Breakdown
\*===========================================================================*/
wire [9:0] tag;
wire [1:0] group;
wire [3:0] word;

assign {tag, group, word} = addr;

/*===========================================================================*\
| TAG Storage
\*===========================================================================*/
reg [9:0] tag_mem[0:1][0:3];
reg       valid[0:1][0:3];

reg cam_hit;
reg way_hit;
reg replace_way[0:3];
wire selected_way;
wire [9:0] evict_tag;

assign selected_way = replace_way[group];
assign evict_tag = tag_mem[selected_way][group];

/*===========================================================================*\
| Controller Registers
\*===========================================================================*/
reg done;
reg fetching;
reg state;
reg [1:0] fetch_state;

reg [3:0] mm_word_offset;
reg [3:0] cm_word_offset;

assign ready = cam_hit & done;

/*===========================================================================*\
| Main Memory
\*===========================================================================*/
wire [15:0] mm_addr;
wire [15:0] mm_data;

rom16#(.init_file (INIT_FILE)) MM(
  .address (mm_addr),
  .clock   (clk),
  .q       (mm_data)
);

assign mm_addr = fetching
               ? {tag, group, mm_word_offset}
               : {evict_tag, group, mm_word_offset};

/*===========================================================================*\
| Cache Memory
\*===========================================================================*/
wire cm_wr;
wire [6:0] cm_addr;

ram7 CM(
  .address (cm_addr),
  .clock   (clk),
  .wren    (cm_wr),
  .data    (mm_data),
  .q       (data)
);

assign cm_wr = (!fetching & cam_hit) ? 1'b0 : 1'b1;
assign cm_addr = (!fetching & cam_hit)
               ? {way_hit, group, word}
               : {selected_way, group, cm_word_offset};

/*===========================================================================*\
| Behavioral CAM
\*===========================================================================*/
always @(*) begin: CAM
  cam_hit = 1'b0;
  way_hit = 1'b0;

  // Compare TAGs
  for(k = 0; k < 2; k = k+1) begin
    if(valid[k][group] && (tag_mem[k][group] == tag)) begin
      cam_hit = 1'b1;
      way_hit = k[0];
    end
  end
end  // CAM

/*===========================================================================*\
| Controller FSM
\*===========================================================================*/
always @(posedge clk) begin: Cache_Ctrl
  /*=========================================================================*\
  | Synchronous Reset
  \*=========================================================================*/
  if(rst) begin
    state <= FSM_IDLE;
    fetch_state <= FSM_FETCH_TAG;

    done <= 1'b0;
    fetching <= 1'b0;

    mm_word_offset <= 4'b0;
    cm_word_offset <= 4'b0;

    for(i = 0; i < 4; i = i+1) begin
      replace_way[i] <= 1'b0;
    end

    for(i = 0; i < 2; i = i+1) begin
      for(j = 0; j < 4; j = j+1) begin
        tag_mem[i][j] <= 10'b0;
        valid[i][j] <= 1'b0;
      end
    end
  end  // Reset

  /*=========================================================================*\
  | Normal Operation
  \*=========================================================================*/
  else begin
    case(state)
      /*---------------------------------------------------------------------*\
      | Idle State:
      |   - Wait until the CAM hits or misses then decides what to do
      |   - HIT: Send data to CPU
      |   - MISS: Fetch new block from MM
      \*---------------------------------------------------------------------*/
      FSM_IDLE: begin
        fetching <= 1'b0;
        mm_word_offset <= 4'b0;
        cm_word_offset <= 4'b0;

        // TAG stored in CAM -> Hit
        if(cam_hit) begin
          done <= 1'b1;
        end

        // TAG not stored in CAM -> Miss
        else begin
          done <= 1'b0;
          state <= FSM_FETCH;
        end
      end  // IDLE

      /*---------------------------------------------------------------------*\
      | Fetch State:
      |   - Move blocks from MM to CM
      |   - Memory instances evaluate inputs on posedge of clock,
      |     meaning addresses need to be sourced a clock cycle ahead
      \*---------------------------------------------------------------------*/
      FSM_FETCH: begin
        case(fetch_state)
          FSM_FETCH_TAG: begin
            tag_mem[selected_way][group] <= tag;
            valid[selected_way][group] <= 1'b1;
            fetch_state <= FSM_FETCH_WAIT;
          end  // Fetch TAG

          FSM_FETCH_WAIT: begin
            fetching <= 1'b1;
            mm_word_offset <= mm_word_offset + 4'b1;
            fetch_state <= FSM_FETCH_FILL;
          end  // Fetch Wait

          FSM_FETCH_FILL: begin
            mm_word_offset <= mm_word_offset + 4'b1;
            cm_word_offset <= cm_word_offset + 4'b1;
            // Transition to next state once the word count overflows
            if(~|(mm_word_offset + 4'b1)) begin
              fetch_state <= FSM_FETCH_DONE;
            end
          end  // Fetch Fill

          FSM_FETCH_DONE: begin
            fetching <= 1'b0;
            state <= FSM_IDLE;
            fetch_state <= FSM_FETCH_TAG;
            // Toggle replacement way for the next miss
            replace_way[group] <= !replace_way[group];
          end  // Fetch Done
        endcase  // fetch_state
      end  // FETCH
    endcase  // state
  end  // Normal Operation
end  // Controller

endmodule
