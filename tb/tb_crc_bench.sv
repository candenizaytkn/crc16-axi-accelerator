`timescale 1ns/1ps
// tb_crc_bench : Vivado behavioral testbench for EHB326E Homework 2
//   Drives clock and reset of design_1_wrapper and lets the CRC benchmark run.
//   All results are printed by the LOG register of crc16_axi (CRCLOG lines).
//   crc16_axi ends the simulation when the program writes the end marker.
module tb_crc_bench;
  reg clk_100MHz  = 1'b0;
  reg reset_rtl_0 = 1'b1;          // active high, like the Homework 1 testbench
  wire uart_txd;

  always #5 clk_100MHz = ~clk_100MHz;   // 100 MHz

  design_1_wrapper dut (
    .clk_100MHz     (clk_100MHz),
    .reset_rtl_0    (reset_rtl_0),
    .uart_rtl_0_rxd (1'b1),
    .uart_rtl_0_txd (uart_txd)
  );

  initial begin
    $display("TB: CRC benchmark start");
    repeat (20000) @(posedge clk_100MHz);   // 200 us reset, as in Homework 1
    reset_rtl_0 = 1'b0;
    $display("TB: reset released");
    #100ms;
    $display("TB: TIMEOUT, end marker not seen");
    $finish;
  end
endmodule
