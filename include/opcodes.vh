//=====================================================
// OpCode Definitions
//=====================================================

`define OPCODES

// Register <-> Memory Transfer
`define OP_LD   6'b000000  // Load
`define OP_ST   6'b000001  // Store

// Register <-> Register Transfer
`define OP_CPY  6'b000010  // Copy
`define OP_SWAP 6'b000011  // Swap

// Flow Control
`define OP_JMP  6'b000100  // Jump
`define OP_CALL 6'b000101  // Call
`define OP_RET  6'b000111  // Return

// Logic Manipulation
`define OP_NOT  6'b001000  // Bitwise Invert
`define OP_AND  6'b001001  // Bitwise AND
`define OP_OR   6'b001010  // Bitwise OR
`define OP_XOR  6'b001011  // Bitwise XOR

// Shift/Rotate
`define OP_SHRA 6'b001100  // Shift Right Arithmetic
`define OP_SHRL 6'b001101  // Shift Right Logic
`define OP_ROTR 6'b001110  // Rotate Right
`define OP_ROTL 6'b001111  // Rotate Left
`define OP_RRC  6'b010000  // Rotate Right through Carry
`define OP_RLC  6'b010001  // Rotate Left through Carry
`define OP_RRN  6'b010010  // Rotate Right through Negative
`define OP_RLN  6'b010011  // Rotate Left through Negative
`define OP_RRV  6'b010100  // Rotate Right through Overflow
`define OP_RLV  6'b010101  // Rotate Left through Overflow
`define OP_RRZ  6'b010110  // Rotate Right through Zero
`define OP_RLZ  6'b010111  // Rotate Left through Zero

// Arithmetic Manipulation
`define OP_ADD  6'b011000  // Addition
`define OP_SUB  6'b011001  // Subtraction
`define OP_MUL  6'b011010  // Multiplication
`define OP_DIV  6'b011011  // Division
`define OP_ADDC 6'b011100  // Addition with Constant
`define OP_SUBC 6'b011101  // Subtration with Constant
`define OP_ADDV 6'b011110  // SIMD Vector Addition
`define OP_SUBV 6'b011111  // SIMD Vector Subtraction

// Extra
`define OP_CMP  6'b100000  // Compare
`define OP_CMPC 6'b100001  // Compare with Constant
`define OP_SPI  6'b100010  // Increment Stack Pointer
`define OP_SPD  6'b100011  // Decrement Stack Pointer
`define OP_SPJ  6'b100100  // Jump Stack Pointer
`define OP_PUSH 6'b100101  // Push to Stack
`define OP_POP  6'b100110  // Pop from Stack
`define OP_NOP  6'b111111  // No Operation
