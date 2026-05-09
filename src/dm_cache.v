/*****************************************************************************\
| File: dm_cache.v
| Specs: 16-bit | 2-Way Set Associativity
| Address Structure: TAG=10-bit | GROUP=2-bit | WORD=4-bit
| Author: Nick Klaiber
| Written: 9 May 2026
\*****************************************************************************/
`timescale 1ps / 1ps

module dm_cache#(
  parameter INIT_FILE = "./etc/dm_init.mif"
)(
  input rst,             // Reset
  input clk,             // Clock
  input wr,              // Write-Enable
  input  [15:0] addr,    // Address
  input  [15:0] data_in, // Data to write
  output [15:0] data,    // Data at address
  output ready,          // Whether data is valid
  output reg fetching    // Whether fetching data from main memory
);

integer i, j, k;

/*===========================================================================*\
| State Machine Encoding
\*===========================================================================*/
localparam FSM_IDLE  = 2'b00;
localparam FSM_FETCH = 2'b01;
localparam FSM_WRITE = 2'b10;
localparam FSM_PREFETCH = 2'b11;

localparam FSM_FETCH_TAG  = 2'b00;
localparam FSM_FETCH_WAIT = 2'b01;
localparam FSM_FETCH_FILL = 2'b11;
localparam FSM_FETCH_DONE = 2'b10;

localparam FSM_WRITE_CLEAR = 2'b00;
localparam FSM_WRITE_WAIT  = 2'b01;
localparam FSM_WRITE_FILL  = 2'b11;
localparam FSM_WRITE_DONE  = 2'b10;

localparam FSM_PREFETCH_TAG  = 2'b00;
localparam FSM_PREFETCH_WAIT = 2'b01;
localparam FSM_PREFETCH_FILL = 2'b11;
localparam FSM_PREFETCH_DONE = 2'b10;

/*===========================================================================*\
| Address Breakdown
\*===========================================================================*/
wire [9:0] tag;
wire [1:0] group;
wire [1:0] prefetch_group;
wire [3:0] word;

assign {tag, group, word} = addr;
assign prefetch_group = group + 2'b1;

/*===========================================================================*\
| TAG Storage
\*===========================================================================*/
reg [9:0] tag_mem[0:1][0:3];
reg       valid[0:1][0:3];
reg       dirty[0:1][0:3];

reg cam_hit;
reg way_hit;
reg replace_way[0:3];
wire selected_way;
wire prefetch_way;
wire [9:0] evict_tag;

assign selected_way = replace_way[group];
assign prefetch_way = replace_way[prefetch_group];
assign evict_tag = tag_mem[selected_way][group];

/*===========================================================================*\
| Controller Registers
\*===========================================================================*/
reg done;
reg writeback;
reg [1:0] state;
reg [1:0] fetch_state;
reg [1:0] write_state;
reg [1:0] prefetch_state;

reg [3:0] mm_word_offset;
reg [3:0] cm_word_offset;

assign ready = cam_hit & done;

/*===========================================================================*\
| Main Memory
\*===========================================================================*/
wire [15:0] mm_addr;
wire [15:0] mm_data;

ram16 MM(
  .address (mm_addr),
  .clock   (clk),
  .wren    (writeback),
  .data    (data),
  .q       (mm_data)
);
defparam MM.init_file = INIT_FILE;

assign mm_addr = (state == FSM_PREFETCH)
               ? {tag, prefetch_group, mm_word_offset}
               : fetching
               ? {tag, group, mm_word_offset}
               : {evict_tag, group, mm_word_offset};

/*===========================================================================*\
| Cache Memory
\*===========================================================================*/
wire cm_wr;
wire [6:0] cm_addr;
wire [15:0] cm_in;

ram7 CM(
  .address (cm_addr),
  .clock   (clk),
  .wren    (cm_wr),
  .data    (cm_in),
  .q       (data)
);

assign cm_wr = (!fetching & cam_hit) ? wr : fetching;
assign cm_in = (!fetching & !writeback & cam_hit) ? data_in : mm_data;
assign cm_addr = (state == FSM_PREFETCH)
               ? {prefetch_way, prefetch_group, cm_word_offset}
               : (!fetching & cam_hit)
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
    write_state <= FSM_WRITE_CLEAR;
    prefetch_state <= FSM_PREFETCH_TAG;

    done <= 1'b0;
    fetching <= 1'b0;
    writeback <= 1'b0;

    mm_word_offset <= 4'b0;
    cm_word_offset <= 4'b0;

    for(i = 0; i < 4; i = i+1) begin
      replace_way[i] <= 1'b0;
    end

    for(i = 0; i < 2; i = i+1) begin
      for(j = 0; j < 4; j = j+1) begin
        tag_mem[i][j] <= 10'b0;
        valid[i][j] <= 1'b0;
        dirty[i][j] <= 1'b0;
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
      |   - MISS: Fetch new block from MM, writeback if necessary
      \*---------------------------------------------------------------------*/
      FSM_IDLE: begin
        fetching <= 1'b0;
        writeback <= 1'b0;
        mm_word_offset <= 4'b0;
        cm_word_offset <= 4'b0;

        // TAG stored in CAM -> Hit
        if(cam_hit) begin
          done <= 1'b1;
          if(wr) begin
            dirty[way_hit][group] <= 1'b1;
          end
        end

        // TAG not stored in CAM -> Miss
        else begin
          done <= 1'b0;
          mm_word_offset <= word;
          cm_word_offset <= word;

          if(dirty[selected_way][group]) begin
            state <= FSM_WRITE;
          end
          else begin
            state <= FSM_FETCH;
          end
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
            fetching <= 1'b1;
            tag_mem[selected_way][group] <= tag;
            valid[selected_way][group] <= 1'b1;
            fetch_state <= FSM_FETCH_WAIT;
          end  // Fetch TAG

          FSM_FETCH_WAIT: begin
            mm_word_offset <= mm_word_offset + 4'b1;
            fetch_state <= FSM_FETCH_FILL;
          end  // Fetch Wait

          FSM_FETCH_FILL: begin
            done <= !wr;
            mm_word_offset <= mm_word_offset + 4'b1;
            cm_word_offset <= cm_word_offset + 4'b1;
            // Transition to next state once the word count wraps around
            if((mm_word_offset + 4'b1) == word) begin
              fetch_state <= FSM_FETCH_DONE;
            end
          end  // Fetch Fill

          FSM_FETCH_DONE: begin
            fetch_state <= FSM_FETCH_TAG;
            // Toggle replacement way for the next miss
            replace_way[group] <= !replace_way[group];

            // If available, prefetch next block
            if(!valid[prefetch_way][prefetch_group]) begin
              fetching <= 1'b1;
              mm_word_offset <= 4'b0;
              cm_word_offset <= 4'b0;
              state <= FSM_PREFETCH;
            end
            else begin
              fetching <= 1'b0;
              state <= FSM_IDLE;
            end
          end  // Fetch Done
        endcase  // fetch_state
      end  // FETCH

      /*---------------------------------------------------------------------*\
      | Writeback State:
      |   - Move blocks from CM to MM one word at a time
      |   - RAM instances evaluate inputs on posedge of clock,
      |     meaning we need to source addresses a clock cycle ahead
      \*---------------------------------------------------------------------*/
      FSM_WRITE: begin
        case(write_state)
          FSM_WRITE_CLEAR: begin
            writeback <= 1'b1;
            write_state <= FSM_WRITE_WAIT;
          end  // Writeback Clear

          FSM_WRITE_WAIT: begin
            cm_word_offset <= cm_word_offset + 4'b1;
            write_state <= FSM_WRITE_FILL;
          end  // Writeback Wait

          FSM_WRITE_FILL: begin
            mm_word_offset <= mm_word_offset + 4'b1;
            cm_word_offset <= cm_word_offset + 4'b1;
            if((cm_word_offset + 4'b1) == word) begin
              write_state <= FSM_WRITE_DONE;
            end
          end  // Writeback Fill

          FSM_WRITE_DONE: begin
            mm_word_offset = mm_word_offset + 4'b1;
            writeback <= 1'b0;
            tag_mem[selected_way][group] <= 10'b0;
            valid[selected_way][group] <= 1'b0;
            dirty[selected_way][group] <= 1'b0;
            state <= FSM_FETCH;
            write_state <= FSM_WRITE_CLEAR;
          end  // Writeback Done
        endcase  // write_state
      end  // WRITEBACK

      /*---------------------------------------------------------------------*\
      | Hardware Prefetch State:
      |   - Prefetch next block from main memory and fill opposite set
      \*---------------------------------------------------------------------*/
      FSM_PREFETCH: begin
        case(prefetch_state)
          FSM_PREFETCH_TAG: begin
            tag_mem[prefetch_way][prefetch_group] <= tag;
            valid[prefetch_way][prefetch_group] <= 1'b1;
            prefetch_state <= FSM_PREFETCH_WAIT;
          end  // Prefetch TAG

          FSM_PREFETCH_WAIT: begin
            fetching <= 1'b1;
            mm_word_offset <= mm_word_offset + 4'b1;
            prefetch_state <= FSM_PREFETCH_FILL;
          end  // Prefetch Wait

          FSM_PREFETCH_FILL: begin
            mm_word_offset <= mm_word_offset + 4'b1;
            cm_word_offset <= cm_word_offset + 4'b1;

            if(~|(mm_word_offset + 4'b1)) begin
              prefetch_state <= FSM_PREFETCH_DONE;
            end
          end  // Prefetch Fill

          FSM_PREFETCH_DONE: begin
            fetching <= 1'b0;
            prefetch_state <= FSM_PREFETCH_TAG;
            replace_way[prefetch_group] <= !replace_way[prefetch_group];
            state <= FSM_IDLE;
            prefetch_state <= FSM_PREFETCH_TAG;
          end
        endcase  // prefetch_state
      end  // PREFETCH
    endcase  // state
  end  // Normal Operation
end  // Controller

endmodule
