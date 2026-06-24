/*****************************************************************************\
| File: dm_cache.v
| Specs: 16-bit | 2-Way Set Associativity
| Address Structure: TAG=10-bit | GROUP=2-bit | WORD=4-bit
| Author: Nick Klaiber
| Written: 9 May 2026
\*****************************************************************************/
`timescale 1ps / 1ps

module dm_cache#(
  parameter DECAY_THRESHOLD = 5'd10,  // Amount of accesses before invalidation
  parameter INIT_FILE = "../etc/dm_init.mif"  // Main memory initialization file
)(
  input rst,             // Synchronous reset
  input clk,             // Clock
  input wr,              // Write-Enable
  input [15:0] addr,     // Address
  input [15:0] data_in,  // Data to write
  output [15:0] data,    // Data at address
  output ready,          // Whether data is valid
  output reg fetching    // Whether fetching data from main memory
);

integer i, j;

/*===========================================================================*\
| State Machine Encoding
\*===========================================================================*/
localparam FSM_IDLE  = 2'b00;
localparam FSM_FETCH = 2'b01;
localparam FSM_WRITE = 2'b10;
localparam FSM_PREFETCH = 2'b11;

localparam FSM_SUB_INIT = 2'b00;
localparam FSM_SUB_WAIT = 2'b01;
localparam FSM_SUB_FILL = 2'b11;
localparam FSM_SUB_DONE = 2'b10;

/*===========================================================================*\
| Address Breakdown
\*===========================================================================*/
wire [9:0] tag;
wire [1:0] group;
wire [1:0] pf_group;
wire [3:0] word;

assign {tag, group, word} = addr;
assign pf_group = group + 2'b1;

/*===========================================================================*\
| TAG Storage
\*===========================================================================*/
reg [9:0] tag_mem[0:1][0:3];
reg [4:0] decay[0:1][0:3];
reg       valid[0:1][0:3];
reg       dirty[0:1][0:3];
reg       lru_way[0:3];

reg cam_hit;
reg way_hit;
wire pf_way;
wire evict_way;
wire [9:0] evict_tag;

assign pf_way = !lru_way[pf_group];
assign evict_way = lru_way[group];
assign evict_tag = tag_mem[evict_way][group];

/*===========================================================================*\
| Controller Registers
\*===========================================================================*/
reg done;
reg writeback;
reg [1:0] state;
reg [1:0] sub_state;
reg [3:0] mm_word_offset;
reg [3:0] cm_word_offset;

assign ready = cam_hit & done;

/*===========================================================================*\
| Main Memory
\*===========================================================================*/
wire [15:0] mm_addr;
wire [15:0] mm_data;

ram16#(.init_file (INIT_FILE)) MM(
  .address (mm_addr),
  .clock   (clk),
  .wren    (writeback),
  .data    (data),
  .q       (mm_data)
);

assign mm_addr = (state == FSM_PREFETCH) ? {tag, pf_group, mm_word_offset} :
                 (fetching)              ? {tag, group, mm_word_offset}    :
                                           {evict_tag, group, mm_word_offset};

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
assign cm_addr = (state == FSM_PREFETCH) ? {pf_way, pf_group, cm_word_offset} :
                 (!fetching & cam_hit)   ? {way_hit, group, word}             :
                                           {evict_way, group, cm_word_offset};

/*===========================================================================*\
| Behavioral CAM
\*===========================================================================*/
always @(*) begin: CAM
  if(valid[0][group] && (tag_mem[0][group] == tag)) begin
    cam_hit = 1'b1;
    way_hit = 1'b0;
  end else if(valid[1][group] && (tag_mem[1][group] == tag)) begin
    cam_hit = 1'b1;
    way_hit = 1'b1;
  end else begin
    cam_hit = 1'b0;
    way_hit = 1'b0;
  end
end

/*===========================================================================*\
| Controller FSM
\*===========================================================================*/
always @(posedge clk) begin: Cache_Ctrl
  /*=========================================================================*\
  | Synchronous Reset
  \*=========================================================================*/
  if(rst) begin
    state <= FSM_IDLE;
    sub_state <= FSM_SUB_INIT;

    done <= 1'b0;
    fetching <= 1'b0;
    writeback <= 1'b0;

    mm_word_offset <= 4'b0;
    cm_word_offset <= 4'b0;

    for(i = 0; i < 4; i = i+1) begin
      lru_way[i] <= 1'b0;
      for(j = 0; j < 2; j = j+1) begin
        tag_mem[j][i] <= 10'b0;
        decay[j][i] <= 5'b0;
        valid[j][i] <= 1'b0;
        dirty[j][i] <= 1'b0;
      end
    end
  end  // Reset

  /*=========================================================================*\
  | Normal Operation
  \*=========================================================================*/
  else begin
    case(state)
      /*---------------------------------------------------------------------*\
      | Idle State: Decision logic for hits and misses
      \*---------------------------------------------------------------------*/
      FSM_IDLE: begin
        fetching <= 1'b0;
        writeback <= 1'b0;
        mm_word_offset <= 4'b0;
        cm_word_offset <= 4'b0;

        // TAG stored in CAM -> Hit
        if(cam_hit) begin
          done <= 1'b1;
          lru_way[group] <= !way_hit;
          if(wr) begin
            dirty[way_hit][group] <= 1'b1;
          end

          // Decay logic
          for(i = 0; i < 2; i = i+1) begin
            for(j = 0; j < 4; j = j+1) begin
              if((i == way_hit) && (j == group)) begin
                decay[i][j] <= 5'b0;  // Reset counter on access
              end else if(valid[i][j]) begin
                if(decay[i][j] >= DECAY_THRESHOLD) begin
                  if(!dirty[i][j]) begin
                    valid[i][j] <= 1'b0;  // Invalidate only if clean
                    decay[i][j] <= 5'b0;
                  end
                end else begin
                  decay[i][j] <= decay[i][j] + 5'b1;  // Increment counter
                end
              end
            end
          end
        end

        // TAG not stored in CAM -> Miss
        else begin
          done <= 1'b0;
          mm_word_offset <= word;
          cm_word_offset <= word;
          // Writeback first if block is dirty
          state <= (dirty[evict_way][group]) ? FSM_WRITE : FSM_FETCH;
        end
      end  // IDLE

      /*---------------------------------------------------------------------*\
      | Fetch State: Pull data from main memory
      \*---------------------------------------------------------------------*/
      FSM_FETCH: begin
        case(sub_state)
          FSM_SUB_INIT: begin
            fetching <= 1'b1;
            tag_mem[evict_way][group] <= tag;
            valid[evict_way][group] <= 1'b1;
            dirty[evict_way][group] <= 1'b0;
            sub_state <= FSM_SUB_WAIT;
          end

          FSM_SUB_WAIT: begin
            mm_word_offset <= mm_word_offset + 4'b1;
            sub_state <= FSM_SUB_FILL;
          end

          FSM_SUB_FILL: begin
            done <= !wr;
            mm_word_offset <= mm_word_offset + 4'b1;
            cm_word_offset <= cm_word_offset + 4'b1;
            // Transition to next state once the word count wraps around
            if((mm_word_offset + 4'b1) == word) begin
              sub_state <= FSM_SUB_DONE;
            end
          end

          FSM_SUB_DONE: begin
            sub_state <= FSM_SUB_INIT;
            // Toggle replacement way for the next miss
            lru_way[group] <= !evict_way;

            // If available, prefetch next block
            if(!valid[pf_way][pf_group]) begin
              mm_word_offset <= 4'b0;
              cm_word_offset <= 4'b0;
              state <= FSM_PREFETCH;
            end
            else begin
              fetching <= 1'b0;
              state <= FSM_IDLE;
            end
          end
        endcase  // sub_state
      end  // FETCH

      /*---------------------------------------------------------------------*\
      | Writeback State: Push dirty data to main memory
      \*---------------------------------------------------------------------*/
      FSM_WRITE: begin
        case(sub_state)
          FSM_SUB_INIT: begin
            writeback <= 1'b1;
            sub_state <= FSM_SUB_WAIT;
          end

          FSM_SUB_WAIT: begin
            cm_word_offset <= cm_word_offset + 4'b1;
            sub_state <= FSM_SUB_FILL;
          end

          FSM_SUB_FILL: begin
            mm_word_offset <= mm_word_offset + 4'b1;
            cm_word_offset <= cm_word_offset + 4'b1;
            if((cm_word_offset + 4'b1) == word) begin
              sub_state <= FSM_SUB_DONE;
            end
          end

          FSM_SUB_DONE: begin
            mm_word_offset = mm_word_offset + 4'b1;
            writeback <= 1'b0;
            state <= FSM_FETCH;
            sub_state <= FSM_SUB_INIT;
          end
        endcase  // sub_state
      end  // WRITEBACK

      /*---------------------------------------------------------------------*\
      | Hardware Prefetch State: Proactively fetch next block from main memory
      \*---------------------------------------------------------------------*/
      FSM_PREFETCH: begin
        case(sub_state)
          FSM_SUB_INIT: begin
            fetching <= 1'b1;
            tag_mem[pf_way][pf_group] <= tag;
            valid[pf_way][pf_group] <= 1'b1;
            dirty[pf_way][pf_group] <= 1'b0;
            sub_state <= FSM_SUB_WAIT;
          end

          FSM_SUB_WAIT: begin
            mm_word_offset <= mm_word_offset + 4'b1;
            sub_state <= FSM_SUB_FILL;
          end

          FSM_SUB_FILL: begin
            mm_word_offset <= mm_word_offset + 4'b1;
            cm_word_offset <= cm_word_offset + 4'b1;
            if(~|(mm_word_offset + 4'b1)) begin
              sub_state <= FSM_SUB_DONE;
            end
          end

          FSM_SUB_DONE: begin
            fetching <= 1'b0;
            state <= FSM_IDLE;
            sub_state <= FSM_SUB_INIT;
          end
        endcase  // sub_state
      end  // PREFETCH
    endcase  // state
  end  // Normal Operation
end  // Controller

endmodule
