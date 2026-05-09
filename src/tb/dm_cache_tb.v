/*****************************************************************************\
| File: dm_cache_test.v
| Description: Testbench for the DM cache module.
| Written: 7 May 2026
\*****************************************************************************/
`timescale 1ps / 1ps

// End the simulation immediately upon encountering an error
// `define ERR_END_SIM

module dm_cache_test;

/*===========================================================================*\
| DUT Signals
\*===========================================================================*/
reg        clk;
reg        rst;
reg        wr;
reg [15:0] addr;
reg [15:0] data_in;

wire [15:0] data;
wire        ready;
wire        fetching;

/*===========================================================================*\
| Internal Variables
\*===========================================================================*/
integer i, err;
reg [9:0] tag_a, tag_b, tag_c;
reg [1:0] group;
reg [3:0] word;
reg [15:0] addr_a, addr_b, addr_c, addr_d;
wire [255:0] state_msg;
reg [2047:0] wave_msg;  // Only completely accurate for first iteration

assign state_msg = (DUT.state == 2'b01) ? "FETCHING"  :
                   (DUT.state == 2'b10) ? "WRITEBACK" :
                   (DUT.state == 2'b11) ? "PREFETCH"  :
                   "IDLE";

/*===========================================================================*\
| DUT Instance
\*===========================================================================*/
dm_cache#(
  .INIT_FILE ("../../etc/pm_test.mif")
) DUT(
  .clk      (clk),
  .rst      (rst),
  .wr       (wr),
  .addr     (addr),
  .data_in  (data_in),
  .data     (data),
  .ready    (ready),
  .fetching (fetching)
);

/*===========================================================================*\
| Clock Generation
\*===========================================================================*/
always #20000 clk = ~clk;

/*===========================================================================*\
| Test Sequence
\*===========================================================================*/
always @(negedge fetching) $display("%t FETCH Complete", $time);

initial begin
  $timeformat(-9, 2, "ns", 16);

  $display("======================================");
  $display(" Starting Data Memory Cache Testbench");
  $display("======================================");

  // Initialize inputs
  clk = 1'b0;
  wr = 1'b0;
  addr = 16'h0000;
  data_in = 16'h0000;
  err = 0;

  // Hold reset
  rst = 1'b1;
  repeat(5) @(posedge clk);
  rst = 1'b0;

  for(i = 1; i <= 5; i = i+1) begin
    $display("\n--- Iteration %0d ---", i);

    // Generate random addresses
    group = $random % 2**2;
    word = $random % 2**4;
    tag_a = $random % 2**10;
    tag_b = (tag_a + 10'b1) % 2**10;
    tag_c = (tag_b + 10'b1) % 2**10;

    addr_a = {tag_a, group, word};
    addr_b = {tag_a, group + 2'b1, word};  // Next group
    addr_c = {tag_b, group, word};  // Same group, different tag
    addr_d = {tag_c, group, word};  // Same group, different tag

    /*---------------------------------------------------------------------*\
    | Access #1
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache miss, fetch & prefetch";
    $display("\nExpected: Cache miss, fetch and prefetch from main memory");
    cache_read(addr_a, addr_a);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #2
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache hit";
    $display("\nExpected: Cache hit");
    cache_read(addr_a, addr_a);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #3
    \*---------------------------------------------------------------------*/
    wave_msg = "Write hit";
    $display("\nExpected: Write and readback value");
    cache_write(addr_a, 16'hFACE);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #4
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache hit";
    $display("\nExpected: Cache hit of modified data");
    cache_read(addr_a, 16'hFACE);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #5
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache hit";
    $display("\nExpected: Cache hit, thanks to hardware prefetch");
    cache_read(addr_b, addr_b);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #6
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache hit";
    $display("\nExpected: Retained cache hit of modified data");
    cache_read(addr_a, 16'hFACE);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #7
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache miss, fetch & prefetch";
    $display("\nExpected: Miss, fetch and prefetch");
    cache_read(addr_c, addr_c);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #8
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache miss, writeback, no prefetch";
    $display("\nExpected: Miss, writeback, no prefetch");
    cache_write(addr_d, 16'hBEEF);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #9
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache hit";
    $display("\nExpected: Retained cache hit");
    cache_read(addr_b, addr_b);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #9
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache hit";
    $display("\nExpected: Retained cache hit");
    cache_read(addr_c, addr_c);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #10
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache miss, read modified data";
    $display("\nExpected: Cache miss, read of previously modified data");
    cache_read(addr_a, 16'hFACE);
    wait(!fetching);

    /*---------------------------------------------------------------------*\
    | Access #11
    \*---------------------------------------------------------------------*/
    wave_msg = "Cache hit";
    $display("\nExpected: Cache hit of modified data");
    cache_read(addr_d, 16'hBEEF);
    wait(!fetching);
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
  input [15:0] expected_i;

  begin
    wr <= 1'b0;
    addr <= addr_i;
    @(posedge clk);
    $display("%t READ   Addr = 0x%04h", $time, addr_i);

    // Wait for cache transaction complete
    wait(ready);

    @(posedge clk);
    $display("%t READY  Data = 0x%04h", $time, data);

    if(data != expected_i) begin
      err = err + 1;
      $display("%t ERROR  Expected = 0x%04h", $time, expected_i);
`ifdef ERR_END_SIM
      $stop;
`endif
    end
  end
endtask

/*===========================================================================*\
| Cache Read Task
\*===========================================================================*/
task cache_write;
  input [15:0] addr_i;
  input [15:0] data_i;

  begin
    wr <= 1'b1;
    addr <= addr_i;
    data_in <= data_i;
    @(posedge clk);

    $display("%t WRITE  Addr = 0x%04h, Data = 0x%04h", $time, addr_i, data_i);

    // Wait for cache transaction complete
    wait(ready);

    @(posedge clk);
    $display("%t READY  Data = 0x%04h", $time, data);

    if(data_i != data) begin
      err = err + 1;
      $display("%t ERROR  Expected = 0x%04h", $time, data_i);
`ifdef ERR_END_SIM
      $stop;
`endif
    end
  end
endtask

endmodule
