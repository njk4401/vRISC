/*****************************************************************************\
| File: risc.v
| Specs: 16-bit | Harvard Architecture | Memory Mapped I/O-P
| Author: Nick Klaiber
| Written: 3 May 2026
\*****************************************************************************/
`timescale 1ps / 1ps

module risc#(
  parameter IO_WIDTH = 6,                   // Number of bits to allocate to IO
  parameter PM_INIT = "./etc/pm_init.mif",  // PM initialization file
  parameter DM_INIT = "./etc/dm_init.mif"   // DM initialization file
)(
  input nRST,  // Synchronous active-low reset
  input CLK,   // Clock
  input      [((2**IO_WIDTH)*16)-1:0] IN_BUS,  // Input peripherals bus
  output reg [((2**IO_WIDTH)*16)-1:0] OUT_BUS  // Output peripherals bus
);

// Include definitions
`ifndef OPCODES
`include "./include/opcodes.vh"
`endif
`ifndef JMPCONDS
`include "./include/jmpconds.vh"
`endif
`ifndef ADDRMODES
`include "./include/addrmodes.vh"
`endif

// Don't Care State
localparam DNC = 16'hFFFF;
// Address for the top of stack
localparam TOS = 16'hFFFF - (16'b1 << IO_WIDTH);
// Looping Variable
integer i;

/*===========================================================================*\
| Internal Signals
\*===========================================================================*/
reg [15:0] RF[31:0];         // Register File
reg [15:0] Shadow_RF[31:0];  // Shadow Register File
reg  [7:0] SR;               // Status Register
reg  [7:0] Shadow_SR;        // Shadow Status Register
reg [15:0] PC;               // Program Counter
reg [15:0] Shadow_PC;        // Shadow Program Counter
reg [15:0] SP;               // Stack Pointer
reg [15:0] Shadow_SP;        // Shadow Stack Pointer

reg [15:0] MA_Base;    // Memory Address Base
reg [15:0] MA_Offset;  // Memory Address Offset
reg [15:0] MA_Eff;     // Effective Memory Address

reg [15:0] ALU_InA;    // ALU Input A
reg [15:0] ALU_InB;    // ALU Input B
reg [15:0] ALU_TempH;  // ALU Temporary Output High
reg [15:0] ALU_TempL;  // ALU Temporary Output Low
reg [16:0] ALU_Out;    // ALU Output with Carry

reg         DM_Wr;     // Data Memory Write Enable
reg  [15:0] DM_In;     // Data Memory Input
reg  [15:0] DM_Addr;   // Data Memory Address
wire        DM_Fetch;  // Data Memory Fetching Status
wire        DM_Done;   // Data Memory Miss Resolved
wire [15:0] DM_Out;    // Data Memory Output
wire [15:0] PM_Out;    // Program Memory Output
wire        PM_Done;   // Program Memory Miss Resolved

wire [31:0] MUL_Res;   // Multiplier Result
wire [31:0] DIV_Res;   // Divider Result

reg        stall0;  // Stall Machine Cycle 0
reg        stall1;  // Stall Machine Cycle 1
reg        stall2;  // Stall Machine Cycle 2
reg        stall3;  // Stall Machine Cycle 3
reg  [4:0] Ri1;     // Register Source i for current MC1
reg  [4:0] Ri2;     // Register Source i for current MC2
reg  [4:0] Ri3;     // Register Source i for current MC3
reg  [4:0] Rj1;     // Register Source j for current MC1
reg  [4:0] Rj2;     // Register Source j for current MC2
reg  [4:0] Rj3;     // Register Source j for current MC3
reg [15:0] IR1;     // Instruction Register for current MC1
reg [15:0] IR2;     // Instruction Register for current MC2
reg [15:0] IR3;     // Instruction Register for current MC3

wire nCLK;

/*===========================================================================*\
| Structural Descriptions
\*===========================================================================*/
// Clock Inverter
not clock_inv(nCLK, CLK);

// Program and Data Memory
pm_cache#(.init_file (PM_INIT)) PM(
  .nRST (nRST),    // Input <- Synchronous active-low reset
  .CLK  (nCLK),    // Input <- Clock
  .ADDR (PC),      // Input <- Requested address
  .DATA (PM_Out),  // Output -> Data at address
  .DONE (PM_Done)  // Output -> Data valid
);


// Multiply and Divide Units
mul16 mul_unit(
  .dataa  (ALU_InA),  // Input <- Operand A
  .datab  (ALU_InB),  // Input <- Operand B
  .result (MUL_Res)   // Output -> Result of A*B
);
div16 div_unit(
  .numer    (ALU_InA),         // Input <- Operand A
  .denom    (ALU_InB),         // Input <- Operand B
  .quotient (DIV_Res[31:16]),  // Output -> Result of A/B
  .remain   (DIV_Res[15:0])    // Output -> Result of A%B
);

/*===========================================================================*\
| Procedural Descriptions
\*===========================================================================*/
always @(posedge CLK) begin: CPU
  /*=========================================================================*\
  | Active Low Synchronous Reset
  \*=========================================================================*/
  if(!nRST) begin
    // Clear RF
    for(i = 0; i < 32; i = i+1) begin
      RF[i] <= 16'b0;
    end

    // Initialize all internal signals
    SP        <= TOS;
    PC        <= 16'b0;
    MA_Base   <= 16'b0;
    MA_Offset <= 16'b0;
    MA_Eff    <= 16'b0;
    ALU_InA   <= 16'b0;
    ALU_InB   <= 16'b0;
    ALU_TempH <= 16'b0;
    ALU_TempL <= 16'b0;
    ALU_Out   <= 17'b0;
    DM_Wr     <= 1'b0;
    DM_In     <= 16'b0;
    DM_Addr   <= 16'b0;
    SR        <= 8'b0;

    // Fill pipe with stalls
    stall0 <= 1'b1;
    stall1 <= 1'b1;
    stall2 <= 1'b1;
    stall3 <= 1'b1;
    Ri1    <= 5'b0;
    Ri2    <= 5'b0;
    Ri3    <= 5'b0;
    Rj1    <= 5'b0;
    Rj2    <= 5'b0;
    Rj3    <= 5'b0;
    IR1    <= DNC;
    IR2    <= DNC;
    IR3    <= DNC;

    // Drive all outputs low
    OUT_BUS <= {((2**IO_WIDTH)*16){1'b0}};
  end  // Reset

  /*=========================================================================*\
  | Normal Operation
  \*=========================================================================*/
  else if(DM_Done && PM_Done) begin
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
    if(!stall3 && IR3 != DNC) begin
      case(IR3[15:10])
        // Logic and Shift/Rotate
        `OP_NOT, `OP_AND, `OP_OR, `OP_XOR,
        `OP_SHRA, `OP_SHRL, `OP_ROTR, `OP_ROTL: begin
          RF[Ri3] <= ALU_Out[15:0];  // Write result to source1
          SR[6] <= ALU_Out[15];      // Sign Bit
          SR[4] <= ~|ALU_Out[15:0];  // Zero Bit
        end

        // 1-Source Arithmetic
        `OP_ADD, `OP_SUB, `OP_ADDC, `OP_SUBC: begin
          RF[Ri3] <= ALU_Out[15:0];  // Write result to source1
          SR[7] <= ALU_Out[16];      // Carry Bit
          SR[6] <= ALU_Out[15];      // Negative Bit
          SR[4] <= ~|ALU_Out[15:0];  // Zero Bit
          SR[5] <= ((ALU_InA[15] ~^ ALU_InB[15]) & ALU_InA[15]) ^
                   ((ALU_InA[15] ~^ ALU_InB[15]) & ALU_Out[15]);  // V Bit
        end

        // 2-Source Arithmetic
        `OP_MUL, `OP_DIV: begin
          RF[Ri3] <= ALU_TempH;    // Write ProductHigh/Quotient to source1
          RF[Rj3] <= ALU_TempL;    // Write ProductLow/Remainder to source2
          SR[6] <= ALU_TempH[15];  // Negative Bit
          SR[4] <= ~|(ALU_TempH & ALU_TempL);  // Zero Bit
        end

        // Vector Arithmetic
        `OP_ADDV, `OP_SUBV: begin
          RF[Ri3] <= {ALU_TempH[7:0], ALU_TempL[7:0]};
          SR[7] <= ALU_TempH[8];      // High Carry Bit
          SR[6] <= ALU_TempH[7];      // High Negative Bit
          SR[4] <= ~|ALU_TempH[7:0];  // High Zero Bit
          SR[3] <= ALU_TempL[8];      // Low Carry Bit
          SR[2] <= ALU_TempL[7];      // Low Negative Bit
          SR[0] <= ~|ALU_TempL[7:0];  // Low Zero Bit
          SR[5] <= ((ALU_InA[15] ~^ ALU_InB[15]) & ALU_InA[15]) ^
                   ((ALU_InA[15] ~^ ALU_InB[15]) & ALU_TempH[7]);  // Hi V Bit
          SR[1] <= ((ALU_InA[7]  ~^ ALU_InB[7])  & ALU_InA[7])  ^
                   ((ALU_InA[7]  ~^ ALU_InB[7])  & ALU_TempL[7]);  // Lo V Bit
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
    if(!stall2 && IR2 != DNC) begin
      case(IR2[15:10])
        // Manipulation Executions
        `OP_NOT: begin
          ALU_Out <= ~ALU_InA;
        end

        `OP_AND: begin
          ALU_Out <= ALU_InA & ALU_InB;
        end

        `OP_OR: begin
          ALU_Out <= ALU_InA | ALU_InB;
        end

        `OP_XOR: begin
          ALU_Out <= ALU_InA ^ ALU_InB;
        end

        `OP_SHRA: begin
          // Cast to signed so that >>> isn't degenerated to >>
          ALU_Out <= $signed(ALU_InA) >>> ALU_InB;
        end

        `OP_SHRL: begin
          ALU_Out <= ALU_InA >> ALU_InB;
        end

        `OP_ROTR: begin
          ALU_Out <= (ALU_InA >> ALU_InB) | (ALU_InA << (5'd16 - ALU_InB));
        end

        `OP_ROTL: begin
          ALU_Out <= (ALU_InA << ALU_InB) | (ALU_InA >> (5'd16 - ALU_InB));
        end

        `OP_RRC: begin
          ALU_Out <= ({SR[7], ALU_InA} >> ALU_InB) |
                     ({SR[7], ALU_InA} << (5'd17 - ALU_InB));
        end

        `OP_RLC: begin
          ALU_Out <= ({SR[7], ALU_InA} << ALU_InB) |
                     ({SR[7], ALU_InA} >> (5'd17 - ALU_InB));
        end

        `OP_RRN: begin
          ALU_Out <= ({SR[6], ALU_InA} >> ALU_InB) |
                     ({SR[6], ALU_InA} << (5'd17 - ALU_InB));
        end

        `OP_RLN: begin
          ALU_Out <= ({SR[6], ALU_InA} << ALU_InB) |
                     ({SR[6], ALU_InA} >> (5'd17 - ALU_InB));
        end

        `OP_RRV: begin
          ALU_Out <= ({SR[5], ALU_InA} >> ALU_InB) |
                     ({SR[5], ALU_InA} << (5'd17 - ALU_InB));
        end

        `OP_RLV: begin
          ALU_Out <= ({SR[5], ALU_InA} << ALU_InB) |
                     ({SR[5], ALU_InA} >> (5'd17 - ALU_InB));
        end

        `OP_RRZ: begin
          ALU_Out <= ({SR[4], ALU_InA} >> ALU_InB) |
                     ({SR[4], ALU_InA} << (5'd17 - ALU_InB));
        end

        `OP_RLZ: begin
          ALU_Out <= ({SR[4], ALU_InA} << ALU_InB) |
                     ({SR[4], ALU_InA} >> (5'd17 - ALU_InB));
        end

        `OP_ADD, `OP_ADDC: begin
          ALU_Out <= ALU_InA + ALU_InB;
        end

        `OP_SUB, `OP_SUBC: begin
          ALU_Out <= ALU_InA - ALU_InB;
        end

        `OP_MUL: begin
          ALU_TempH <= MUL_Res[31:16];  // Product High
          ALU_TempL <= MUL_Res[15:0];   // Product Low
        end

        `OP_DIV: begin
          ALU_TempH <= DIV_Res[31:16];  // Quotient
          ALU_TempL <= DIV_Res[15:0];   // Remainder
        end

        `OP_ADDV: begin
          ALU_TempH <= ALU_InA[15:8] + ALU_InB[15:8];
          ALU_TempL <= ALU_InA[7:0] + ALU_InB[7:0];
        end

        `OP_SUBV: begin
          ALU_TempH <= ALU_InA[15:8] - ALU_InB[15:8];
          ALU_TempL <= ALU_InA[7:0] - ALU_InB[7:0];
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
    if(!stall1 && IR1 != DNC) begin
      case(IR1[15:10])
        // 1-Register Manipulations
        `OP_CPY,
        `OP_NOT,
        `OP_SHRA, `OP_SHRL, `OP_ROTR, `OP_ROTL, `OP_RRC, `OP_RLC,
        `OP_RRN, `OP_RLN, `OP_RRV, `OP_RLV, `OP_RRZ, `OP_RLZ,
        `OP_ADDC, `OP_SUBC: begin
          ALU_InA <= resolve_forward(Ri1);
          ALU_InB <= {11'b0, Rj1};
        end

        // 2-Register Manipulations
        `OP_SWAP,
        `OP_AND, `OP_OR, `OP_XOR,
        `OP_ADD, `OP_SUB, `OP_MUL, `OP_DIV, `OP_ADDV, `OP_SUBV: begin
          ALU_InA <= resolve_forward(Ri1);
          ALU_InB <= resolve_forward(Rj2);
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
    if(!stall2 && !is_subroutine(IR3[15:10])) begin
      // Send values down pipe
      IR3 <= IR2;
      Ri3 <= Ri2;
      Rj3 <= Rj2;

      stall3 <= 1'b0;  // Clear any stall for MC3
    end else begin
      stall2 <= 1'b1;
      IR3 <= DNC;
    end  // MC3 Check

    // Check if MC2 is okay to continue
    if(!stall1 && !is_subroutine(IR2[15:10])) begin
      // Send values down pipe
      IR2 <= IR1;
      Ri2 <= Ri1;
      Rj2 <= Rj1;

      stall2 <= 1'b0;  // Clear any stall for MC2
    end else begin
      stall1 <= 1'b1;
      IR2 <= DNC;
    end  // MC2 Check

    // Check if MC1 is okay to continue
    if(!stall0 && !is_multiple_iw(IR1[15:10])) begin
      // Load and dissect instruction from program memory
      IR1  <= PM_Out;
      Ri1  <= PM_Out[9:5];
      Rj1  <= PM_Out[4:0];

      PC <= PC + 1'b1;  // Increment Program Counter
      stall1 <= 1'b0;  // Clear any stall for MC1
    end else begin
      stall0 <= 1'b1;
      IR1 <= DNC;
    end  // MC1 Check

    // Pipeline Refill Logic
    if(IR3 == DNC && !is_multiple_iw(IR2[15:10])) begin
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

function wb_both_src;
  input [5:0] opcode;
  begin
    wb_both_src = (opcode == `OP_MUL) || (opcode == `OP_DIV);
  end
endfunction

function [15:0] resolve_forward;
  input [4:0] r;
  begin
    resolve_forward = ((IR2 != DNC) && (r == Ri2))            ? ALU_TempH :
                      (wb_both_src(IR2[15:10]) && (r == Rj2)) ? ALU_TempL :
                      RF[r];
  end
endfunction

endmodule
