/*****************************************************************************\
| File: njk_bp.v
| Description: 2-bit branch prediction table.
| Written: 10 May 2026
\*****************************************************************************/
`timescale 1ps / 1ps

module bp#(
  parameter ENTRIES = 4  // Number of bits allocated to indexing table
)(
  input rst,                 // Synchronous reset
  input clk,                 // Clock
  input taken,               // Feedback for whether the branch was taken
  input update,              // Update prediction counter
  input [ENTRIES-1:0] addr,  // Branch table input address
  output prediction          // Jump prediction
);

integer i;
reg [1:0] bp_table[2**ENTRIES-1:0];

assign prediction = bp_table[addr][1];

always @(posedge clk) begin
  /*-------------------------------------------------------------------------*\
  | Synchronous Reset
  \*-------------------------------------------------------------------------*/
  if(rst) begin
    for(i = 0; i < 2**ENTRIES; i = i+1) begin
      bp_table[i] <= 2'b10;  // Initialize to weak taken
    end
  end  // Reset
  /*-------------------------------------------------------------------------*\
  | Normal Operation
  \*-------------------------------------------------------------------------*/
  else begin
    if(update) begin
      if(taken) begin
        // Saturated Addition (If not at the maximum, increment)
        if(&bp_table[addr]) bp_table[addr] <= bp_table[addr] + 2'b1;
      end else begin
        // Saturated Subtraction (If not at the minimum, decrement)
        if(|bp_table[addr]) bp_table[addr] <= bp_table[addr] - 2'b1;
      end
    end  // Update
  end  // Normal Operation
end

endmodule
