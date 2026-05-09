/*****************************************************************************\
| File: pm_cache_test.v
| Description: Testbench for the PM cache module.
| Written: 7 May 2026
\*****************************************************************************/
`timescale 1ps / 1ps

module pm_cache_test;

/*===========================================================================*\
| DUT Signals
\*===========================================================================*/
reg        clk;
reg        rst;
reg [15:0] addr;

wire [15:0] data;
wire        ready;

/*===========================================================================*\
| Internal Variables
\*===========================================================================*/
integer i;
integer err;
reg [9:0] tag_a, tag_b;
reg [1:0] target_group;
reg [3:0] target_word;
reg [15:0] addr_a, addr_b;

/*===========================================================================*\
| DUT Instance
\*===========================================================================*/
pm_cache#(.INIT_FILE ("C:/Users/nickj/Desktop/school/riscs/vRISC/etc/pm_test.mif")) DUT(
  .clk   (clk),
  .rst   (rst),
  .addr  (addr),
  .data  (data),
  .ready (ready)
);

/*===========================================================================*\
| Clock Generation
\*===========================================================================*/
always #20000 clk = ~clk;

/*===========================================================================*\
| Test Sequence
\*===========================================================================*/
initial begin
  $timeformat(-9, 2, "ns", 16);

  $display("=========================================");
  $display(" Starting Program Memory Cache Testbench");
  $display("=========================================");

  // Initialize inputs
  clk = 1'b0;
  rst = 1'b1;
  addr = 16'h0000;
  err = 0;
  // Hold reset
  repeat(5) @(posedge clk);
  rst = 1'b0;
  @(posedge clk);

  for(i = 1; i <= 3; i = i+1) begin
    $display("\n--- Iteration %0d ---", i);

    // Generate random addresses belonging to the same group
    target_group = $random % 2**2;
    target_word = $random % 2**4;
    tag_a = $random % 2**10;
    tag_b = (tag_a + 10'b1) % 2**10;

    addr_a = {tag_a, target_group, target_word};
    addr_b = {tag_b, target_group, target_word};

    /*-----------------------------------------------------------------------*\
    | Access #1
    | Expected: Cache miss, fetch from main memory
    \*-----------------------------------------------------------------------*/
    cache_read(addr_a);

    /*-----------------------------------------------------------------------*\
    | Access #2
    | Expected: Cache hit
    \*-----------------------------------------------------------------------*/
    cache_read(addr_a);

    /*-----------------------------------------------------------------------*\
    | Access #3
    | Expected: Cache miss, fetch from main memory, filling opposite way
    \*-----------------------------------------------------------------------*/
    cache_read(addr_b);

    /*-----------------------------------------------------------------------*\
    | Access #4
    | Expected: Cache hit
    \*-----------------------------------------------------------------------*/
    cache_read(addr_a);
  end

  // Finish
  repeat(10) @(posedge clk);
  $display("\n=========================================");
  $display(" Program Memory Cache Testbench Complete");
  if(err > 0) begin
    $display(" Result: FAIL");
  end
  else begin
    $display(" Result: PASS");
  end
  $display("=========================================");
  $stop;
end

/*===========================================================================*\
| Cache Read Task
\*===========================================================================*/
task cache_read;
  input [15:0] addr_i;

  begin
    @(posedge clk);
    addr <= addr_i;
    @(posedge clk);
    $display("\n%t READ   Addr = 0x%04h", $time, addr_i);

    // Wait for cache transaction complete
    wait(ready);

    @(posedge clk);
    $display("%t READY  Data = 0x%04h", $time, data);

    if(data != addr) begin
      err = err + 1;
      $display("%t ERROR  Expected = 0x%04h", $time, addr_i);
    end
  end
endtask

endmodule
