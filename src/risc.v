/*****************************************************************************\
| File: risc.v
| Specs: 16-bit | Harvard Architecture | Memory Mapped I/O-P
| Author: Nick Klaiber
| Written: 3 May 2026
\*****************************************************************************/
`timescale 1ps / 1ps

module risc#(
  parameter IO_WIDTH = 6,  // Number of bits to allocate to IO peripherals
  parameter MEM_DECAY = 5'd10,  // Amount of DM accesses before invalidation
  parameter BP_ENTRIES = 4,  // Number of entries in the BP table
  parameter PM_INIT = "../etc/pm_init.mif",  // PM initialization file
  parameter DM_INIT = "../etc/dm_init.mif"   // DM initialization file
)(
  input rst,  // Synchronous reset
  input clk,   // Clock
  input      [((2**IO_WIDTH)*16)-1:0] in,  // Input peripherals bus
  output reg [((2**IO_WIDTH)*16)-1:0] out  // Output peripherals bus
);

// Include definitions
`include "../include/opcodes.vh"
`include "../include/jmpconds.vh"
`include "../include/addrmodes.vh"

// Don't Care State
localparam DNC = 16'hFFFF;
// Address for the top of stack
localparam TOS = 16'hFFFF - (16'b1 << IO_WIDTH);
// Looping Variable
integer i;

/*===========================================================================*\
| Internal Signals
\*===========================================================================*/
reg [15:0] rf[0:31];         // Register File
reg [15:0] shadow_rf[0:31];  // Shadow Register File
reg  [7:0] sr;               // Status Register
reg  [7:0] shadow_sr;        // Shadow Status Register
reg [15:0] pc;               // Program Counter
reg [15:0] shadow_pc;        // Shadow Program Counter
reg [15:0] sp;               // Stack Pointer
reg [15:0] shadow_sp;        // Shadow Stack Pointer

reg [15:0] ma_base;    // Memory Address Base
reg [15:0] ma_offset;  // Memory Address Offset

reg [15:0] alu_inA;    // ALU Input A
reg [15:0] alu_inB;    // ALU Input B
reg [15:0] alu_tempH;  // ALU Temporary Output High
reg [15:0] alu_tempL;  // ALU Temporary Output Low
reg [16:0] alu_out;    // ALU Output with Carry

reg         dm_wr;     // Data Memory Write Enable
reg  [15:0] dm_in;     // Data Memory Input
reg  [15:0] dm_addr;   // Data Memory Address
wire        dm_fetch;  // Data Memory Fetching Status
wire        dm_ready;  // Data Memory Miss Resolved
wire [15:0] dm_out;    // Data Memory Output
wire [15:0] pm_out;    // Program Memory Output
wire        pm_ready;  // Program Memory Miss Resolved

wire [31:0] mul_res;   // Multiplier Result
wire [31:0] div_res;   // Divider Result

reg        stall0;  // Stall Machine Cycle 0
reg        stall1;  // Stall Machine Cycle 1
reg        stall2;  // Stall Machine Cycle 2
reg        stall3;  // Stall Machine Cycle 3
reg  [4:0] ri1;     // Register Source i for current MC1
reg  [4:0] ri2;     // Register Source i for current MC2
reg  [4:0] ri3;     // Register Source i for current MC3
reg  [4:0] rj1;     // Register Source j for current MC1
reg  [4:0] rj2;     // Register Source j for current MC2
reg  [4:0] rj3;     // Register Source j for current MC3
reg [15:0] ir1;     // Instruction Register for current MC1
reg [15:0] ir2;     // Instruction Register for current MC2
reg [15:0] ir3;     // Instruction Register for current MC3

reg  jmp_taken;
reg  jmp_prediction;
reg  bp_update;
wire bp_out;
reg [BP_ENTRIES-1:0] bp_index;
wire jmp_mispredict = (jmp_taken != jmp_prediction);

wire n_clk;

/*===========================================================================*\
| Structural Descriptions
\*===========================================================================*/
// Clock Inverter
not clock_inv(n_clk, clk);

// Program and Data Memory
pm_cache#(
  .INIT_FILE (PM_INIT)
) PM(
  .rst   (rst),      // Input <- Synchronous reset
  .clk   (n_clk),    // Input <- Clock
  .addr  (pc),       // Input <- Requested address
  .data  (pm_out),   // Output -> Data at address
  .ready (pm_ready)  // Output -> Data valid
);
dm_cache#(
  .DECAY_THRESHOLD (MEM_DECAY),
  .INIT_FILE       (DM_INIT)
) DM(
  .rst      (rst),       // Input <- Synchronous reset
  .clk      (n_clk),     // Input <- Clock
  .wr       (dm_wr),     // Input <- Write-Enable
  .addr     (dm_addr),   // Input <- Requested address
  .data_in  (dm_in),     // Input <- Data to write
  .data     (dm_out),    // Output -> Data at address
  .ready    (dm_ready),  // Output -> Data valid
  .fetching (dm_fetch)   // Output -> Cache currently fetching
);

// Multiply and Divide Units
mul16 mul_unit(
  .dataa  (alu_inA),  // Input <- Operand A
  .datab  (alu_inB),  // Input <- Operand B
  .result (mul_res)   // Output -> Result of A*B
);
div16 div_unit(
  .numer    (alu_inA),         // Input <- Operand A
  .denom    (alu_inB),         // Input <- Operand B
  .quotient (div_res[31:16]),  // Output -> Result of A/B
  .remain   (div_res[15:0])    // Output -> Result of A%B
);

// Branch Prediction Table
bp#(.ENTRIES (BP_ENTRIES)) BP(
  .rst        (rst),        // Input <- Reset
  .clk        (n_clk),      // Input <- Clock
  .taken      (jmp_taken),  // Input <- Branch resolution feedback
  .update     (bp_update),  // Input <- Update prediction counter
  .addr       (bp_index),   // Input <- Requested index
  .prediction (bp_out)      // Output -> Branch prediction
);

/*===========================================================================*\
| Procedural Descriptions
\*===========================================================================*/
always @(posedge clk) begin: CPU
  /*=========================================================================*\
  | Synchronous Reset
  \*=========================================================================*/
  if(rst) begin
    // Clear rf
    for(i = 0; i < 32; i = i+1) begin
      rf[i] <= 16'b0;
      shadow_rf[i] <= 16'b0;
    end

    // Initialize all internal signals
    sp        <= TOS;
    shadow_sp <= TOS;
    pc        <= 16'b0;
    shadow_pc <= 16'b0;
    ma_base   <= 16'b0;
    ma_offset <= 16'b0;
    alu_inA   <= 16'b0;
    alu_inB   <= 16'b0;
    alu_tempH <= 16'b0;
    alu_tempL <= 16'b0;
    alu_out   <= 17'b0;
    dm_wr     <= 1'b0;
    dm_in     <= 16'b0;
    dm_addr   <= 16'b0;
    sr        <= 8'b0;
    shadow_sr <= 8'b0;

    jmp_taken      <= 1'b0;
    jmp_prediction <= 1'b0;
    bp_update      <= 1'b0;
    bp_index       <= {((2**BP_ENTRIES)){1'b0}};

    // Fill pipe with stalls
    stall0 <= 1'b1;
    stall1 <= 1'b1;
    stall2 <= 1'b1;
    stall3 <= 1'b1;
    ri1    <= 5'b0;
    ri2    <= 5'b0;
    ri3    <= 5'b0;
    rj1    <= 5'b0;
    rj2    <= 5'b0;
    rj3    <= 5'b0;
    ir1    <= DNC;
    ir2    <= DNC;
    ir3    <= DNC;

    // Drive all outputs low
    out <= {((2**IO_WIDTH)*16){1'b0}};
  end  // Reset

  /*=========================================================================*\
  | Normal Operation
  \*=========================================================================*/
  else if(pm_ready & dm_ready) begin
    /*-----------------------------------------------------------------------*\
    | Machine Cycle 3:
    |   - Manipulation: Writeback result of operation, Update SR
    |   - Data Transfer:
    |       - REG-REG: Write data values
    |       - REG-MEM: Write/Read from DM
    |   - Flow Control:
    |       - JUMP: Evaluate jump condition
    |       - CALL/RETURN: Load program counter
    \*-----------------------------------------------------------------------*/
    if(!stall3 && (ir3 != DNC)) begin
      case(ir3[15:10])
        // Logic and Shift/Rotate
        `OP_NOT, `OP_AND, `OP_OR, `OP_XOR,
        `OP_SHRA, `OP_SHRL, `OP_ROTR, `OP_ROTL: begin
          rf[ri3] <= alu_out[15:0];  // Write result to source1
          sr[6] <= alu_out[15];      // Sign Bit
          sr[4] <= ~|alu_out[15:0];  // Zero Bit
        end

        // 1-Source Arithmetic
        `OP_ADD, `OP_SUB, `OP_ADDC, `OP_SUBC: begin
          rf[ri3] <= alu_out[15:0];  // Write result to source1
          sr[7] <= alu_out[16];      // Carry Bit
          sr[6] <= alu_out[15];      // Negative Bit
          sr[4] <= ~|alu_out[15:0];  // Zero Bit
          sr[5] <= ((alu_inA[15] ~^ alu_inB[15]) & alu_inA[15]) ^
                   ((alu_inA[15] ~^ alu_inB[15]) & alu_out[15]);  // V Bit
        end

        // 2-Source Arithmetic
        `OP_MUL, `OP_DIV: begin
          rf[ri3] <= alu_tempH;    // Write ProductHigh/Quotient to source1
          rf[rj3] <= alu_tempL;    // Write ProductLow/Remainder to source2
          sr[6] <= alu_tempH[15];  // Negative Bit
          sr[4] <= ~|(alu_tempH & alu_tempL);  // Zero Bit
        end

        // Vector Arithmetic
        `OP_ADDV, `OP_SUBV: begin
          rf[ri3] <= {alu_tempH[7:0], alu_tempL[7:0]};
          sr[7] <= alu_tempH[8];      // High Carry Bit
          sr[6] <= alu_tempH[7];      // High Negative Bit
          sr[4] <= ~|alu_tempH[7:0];  // High Zero Bit
          sr[3] <= alu_tempL[8];      // Low Carry Bit
          sr[2] <= alu_tempL[7];      // Low Negative Bit
          sr[0] <= ~|alu_tempL[7:0];  // Low Zero Bit
          sr[5] <= ((alu_inA[15] ~^ alu_inB[15]) & alu_inA[15]) ^
                   ((alu_inA[15] ~^ alu_inB[15]) & alu_tempH[7]);  // Hi V Bit
          sr[1] <= ((alu_inA[7]  ~^ alu_inB[7])  & alu_inA[7])  ^
                   ((alu_inA[7]  ~^ alu_inB[7])  & alu_tempL[7]);  // Lo V Bit
        end

        // Flow Control Decision
        `OP_JMP: begin
          case(rj3)
            `JMP_U:  jmp_taken <= 1'b1;    // Unconditional
            `JMP_C1: jmp_taken <= sr[7];   // If Carry
            `JMP_N1: jmp_taken <= sr[6];   // If Negative
            `JMP_V1: jmp_taken <= sr[5];   // If Overflow
            `JMP_Z1: jmp_taken <= sr[4];   // If Zero
            `JMP_C0: jmp_taken <= !sr[7];  // If !Carry
            `JMP_N0: jmp_taken <= !sr[6];  // If !Negative
            `JMP_V0: jmp_taken <= !sr[5];  // If !Overflow
            `JMP_Z0: jmp_taken <= !sr[4];  // If !Zero
            default: jmp_taken <= 1'b0;
          endcase
          bp_update <= 1'b1;
        end

        `OP_NOP: begin
        end
      endcase  // OpCode
    end  // MC3

    /*-----------------------------------------------------------------------*\
    | Machine Cycle 2:
    |   - Manipulation: Execute operation
    |   - Data Transfer:
    |       - REG-REG: Propagate values through ALU
    |       - REG-MEM: Calculate effective address
    |   - Flow Control:
    |       - JUMP/CALL: Calculate effective address
    |       - CALL/RET: Save/Restore status register
    \*-----------------------------------------------------------------------*/
    if(!stall2 && ir2 != DNC) begin
      case(ir2[15:10])
        `OP_NOT: alu_out <= ~alu_inA;

        `OP_AND: alu_out <= alu_inA & alu_inB;

        `OP_OR: alu_out <= alu_inA | alu_inB;

        `OP_XOR: alu_out <= alu_inA ^ alu_inB;

        // Cast to signed so that >>> isn't degenerated to >>
        `OP_SHRA: alu_out <= $signed(alu_inA) >>> alu_inB;

        `OP_SHRL: alu_out <= alu_inA >> alu_inB;

        `OP_ROTR: alu_out <= (alu_inA >> alu_inB) |
                             (alu_inA << (5'd16 - alu_inB));

        `OP_ROTL: alu_out <= (alu_inA << alu_inB) |
                             (alu_inA >> (5'd16 - alu_inB));

        `OP_RRC: alu_out <= ({sr[7], alu_inA} >> alu_inB) |
                            ({sr[7], alu_inA} << (5'd17 - alu_inB));

        `OP_RLC: alu_out <= ({sr[7], alu_inA} << alu_inB) |
                            ({sr[7], alu_inA} >> (5'd17 - alu_inB));

        `OP_RRN: alu_out <= ({sr[6], alu_inA} >> alu_inB) |
                            ({sr[6], alu_inA} << (5'd17 - alu_inB));

        `OP_RLN: alu_out <= ({sr[6], alu_inA} << alu_inB) |
                            ({sr[6], alu_inA} >> (5'd17 - alu_inB));

        `OP_RRV: alu_out <= ({sr[5], alu_inA} >> alu_inB) |
                            ({sr[5], alu_inA} << (5'd17 - alu_inB));

        `OP_RLV: alu_out <= ({sr[5], alu_inA} << alu_inB) |
                            ({sr[5], alu_inA} >> (5'd17 - alu_inB));

        `OP_RRZ: alu_out <= ({sr[4], alu_inA} >> alu_inB) |
                            ({sr[4], alu_inA} << (5'd17 - alu_inB));

        `OP_RLZ: alu_out <= ({sr[4], alu_inA} << alu_inB) |
                            ({sr[4], alu_inA} >> (5'd17 - alu_inB));

        `OP_ADD, `OP_ADDC: alu_out <= alu_inA + alu_inB;

        `OP_SUB, `OP_SUBC: alu_out <= alu_inA - alu_inB;

        `OP_MUL: begin
          alu_tempH <= mul_res[31:16];  // Product High
          alu_tempL <= mul_res[15:0];   // Product Low
        end

        `OP_DIV: begin
          alu_tempH <= div_res[31:16];  // Quotient
          alu_tempL <= div_res[15:0];   // Remainder
        end

        `OP_ADDV: begin
          alu_tempH <= alu_inA[15:8] + alu_inB[15:8];
          alu_tempL <= alu_inA[7:0] + alu_inB[7:0];
        end

        `OP_SUBV: begin
          alu_tempH <= alu_inA[15:8] - alu_inB[15:8];
          alu_tempL <= alu_inA[7:0] - alu_inB[7:0];
        end

        `OP_JMP: begin
          shadow_sr <= sr;
          shadow_sp <= sp;
          shadow_pc <= pc;
          for(i = 0; i < 32; i = i+1) shadow_rf[i] <= rf[i];

          if(jmp_prediction) pc <= ma_base + ma_offset;
          else shadow_pc <= ma_base + ma_offset;
        end

        `OP_NOP: begin
        end
      endcase  // OpCode
    end  // MC2

    /*-----------------------------------------------------------------------*\
    | Machine Cycle 1:
    |   - Manipulation: Operand fetch
    |   - Data Transfer:
    |       - REG-REG: Source fetch
    |       - REG-MEM: Address fetch
    |   - Flow Control:
    |       - JUMP/CALL: Address fetch
    |       - CALL/RET: Configure SP
    \*-----------------------------------------------------------------------*/
    if(!stall1 && ir1 != DNC) begin
      case(ir1[15:10])
        // 1-Register Manipulations
        `OP_CPY,
        `OP_NOT,
        `OP_SHRA, `OP_SHRL, `OP_ROTR, `OP_ROTL, `OP_RRC, `OP_RLC,
        `OP_RRN, `OP_RLN, `OP_RRV, `OP_RLV, `OP_RRZ, `OP_RLZ,
        `OP_ADDC, `OP_SUBC: begin
          alu_inA <= resolve_forward(ri1);
          alu_inB <= {11'b0, rj1};
        end

        // 2-Register Manipulations
        `OP_SWAP,
        `OP_AND, `OP_OR, `OP_XOR,
        `OP_ADD, `OP_SUB, `OP_MUL, `OP_DIV, `OP_ADDV, `OP_SUBV: begin
          alu_inA <= resolve_forward(ri1);
          alu_inB <= resolve_forward(rj1);
        end

        // Flow Control Address Fetching
        `OP_JMP: begin
          jmp_taken <= 1'b0;
          jmp_prediction <= bp_out;
          ma_base <= pm_out;
          case(ri1)
            `AM_DIRECT: ma_offset <= 16'b0;
            `AM_PCREL:  ma_offset <= pc;
            `AM_SPREL:  ma_offset <= sp;
            default:    ma_offset <= resolve_forward(ri1);
          endcase
        end

        `OP_NOP: begin
        end
      endcase  // OpCode
    end  // MC1

    /*-----------------------------------------------------------------------*\
    | Machine Cycle 0:
    |   - Fetch IW0 from program memory
    |   - Decode addresses
    |   - Stall control
    \*-----------------------------------------------------------------------*/
    // Check if MC3 is okay to continue
    if(!stall2 && !is_subroutine(ir3[15:10])) begin
      // Send values down pipe
      ir3 <= ir2;
      ri3 <= ri2;
      rj3 <= rj2;

      stall3 <= 1'b0;  // Clear any stall for MC3
    end else begin
      stall2 <= 1'b1;
      ir3 <= DNC;
    end  // MC3 Check

    // Check if MC2 is okay to continue
    if(!stall1 && !is_subroutine(ir2[15:10])) begin
      // Send values down pipe
      ir2 <= ir1;
      ri2 <= ri1;
      rj2 <= rj1;

      stall2 <= 1'b0;  // Clear any stall for MC2
    end else begin
      stall1 <= 1'b1;
      ir2 <= DNC;
    end  // MC2 Check

    // Check if MC1 is okay to continue
    if(!stall0 && !is_multiple_iw(ir1[15:10])) begin
      // Load and dissect instruction from program memory
      ir1  <= pm_out;
      ri1  <= pm_out[9:5];
      rj1  <= pm_out[4:0];

      if(pm_out[15:10] == `OP_JMP) begin
        bp_index <= pc[BP_ENTRIES-1:0];
        bp_update <= 1'b0;
      end

      pc <= pc + 16'b1;  // Increment Program Counter
      stall1 <= 1'b0;  // Clear any stall for MC1
    end else begin
      stall0 <= 1'b1;
      ir1 <= DNC;
    end  // MC1 Check

    // Pipeline Refill Logic
    if(ir3 == DNC && !is_multiple_iw(ir2[15:10])) begin
      stall0 <= 1'b0;
    end  // Pipeline Refill

  end  // Normal Operation
end  // CPU

function is_multiple_iw;
  input [5:0] opcode;
  begin
    is_multiple_iw = (opcode == `OP_LD)   ||
                     (opcode == `OP_ST)   ||
                     (opcode == `OP_JMP)  ||
                     (opcode == `OP_CALL) ||
                     (opcode == `OP_RET);
  end
endfunction

function is_subroutine;
  input [5:0] opcode;
  begin
    is_subroutine = (opcode == `OP_CALL) || (opcode == `OP_RET);
  end
endfunction

function is_simd;
  input [5:0] opcode;
  begin
    is_simd = (opcode == `OP_ADDV) || (opcode == `OP_SUBV);
  end
endfunction

function wb_ri_from_alu;
  input [5:0] opcode;
  begin
    wb_ri_from_alu = (opcode == `OP_NOT)  || (opcode == `OP_AND)  ||
                     (opcode == `OP_OR)   || (opcode == `OP_XOR)  ||
                     (opcode == `OP_SHRA) || (opcode == `OP_SHRL) ||
                     (opcode == `OP_ROTR) || (opcode == `OP_ROTL) ||
                     (opcode == `OP_ADD)  || (opcode == `OP_SUB)  ||
                     (opcode == `OP_ADDC) || (opcode == `OP_SUBC);
  end
endfunction

function wb_ri_rj_from_alu;
  input [5:0] opcode;
  begin
    wb_ri_rj_from_alu = (opcode == `OP_MUL) || (opcode == `OP_DIV);
  end
endfunction

function [15:0] resolve_forward;
  input [4:0] r;
  begin
    if(stall3) begin
      resolve_forward = rf[r];
    end

    else if(wb_ri_rj_from_alu(ir3[15:10])) begin
      resolve_forward = (r == ri3) ? alu_tempH :
                        (r == rj3) ? alu_tempL :
                        rf[r];
    end

    else if(is_simd(ir3[15:10])) begin
      resolve_forward = (r == ri3) ? {alu_tempH[7:0], alu_tempL[7:0]} : rf[r];
    end

    else if(wb_ri_from_alu(ir3[15:10])) begin
      resolve_forward = (r == ri3) ? alu_out[15:0] : rf[r];
    end
  end
endfunction

endmodule
