`timescale 1ns/1ps
// tb_crc16_axi : standalone AXI4-Lite test, no processor needed.
// Checks the ID word, the standard check value (0x29B1) and a random packet
// sent once through DATA8 and once through DATA32 against a bitwise model.
module tb_crc16_axi;
  reg clk = 0, rstn = 0;
  always #5 clk = ~clk;
  reg  [31:0] awaddr = 0, wdata = 0, araddr = 0;
  reg  awvalid = 0, wvalid = 0, bready = 1, arvalid = 0, rready = 1;
  wire awready, wready, bvalid, arready, rvalid;
  wire [31:0] rdata;
  integer errors = 0, i, k;
  reg [7:0] pkt [0:63];
  reg [15:0] model;
  reg [31:0] rd;

  crc16_axi dut (.s_axi_aclk(clk), .s_axi_aresetn(rstn),
    .s_axi_awaddr(awaddr), .s_axi_awprot(3'b0), .s_axi_awvalid(awvalid), .s_axi_awready(awready),
    .s_axi_wdata(wdata), .s_axi_wstrb(4'hF), .s_axi_wvalid(wvalid), .s_axi_wready(wready),
    .s_axi_bresp(), .s_axi_bvalid(bvalid), .s_axi_bready(bready),
    .s_axi_araddr(araddr), .s_axi_arprot(3'b0), .s_axi_arvalid(arvalid), .s_axi_arready(arready),
    .s_axi_rdata(rdata), .s_axi_rresp(), .s_axi_rvalid(rvalid), .s_axi_rready(rready));

  task wr(input [31:0] a, input [31:0] d);
    reg aw_done, w_done, aw_hit, w_hit;
    begin
      @(negedge clk); awaddr = a; wdata = d; awvalid = 1; wvalid = 1;
      aw_done = 0; w_done = 0;
      while (!(aw_done && w_done)) begin
        aw_hit = awvalid && awready; w_hit = wvalid && wready;   // stable before posedge
        @(negedge clk);
        if (aw_hit) begin aw_done = 1; awvalid = 0; end
        if (w_hit)  begin w_done  = 1; wvalid  = 0; end
      end
      while (bvalid) @(negedge clk);
    end
  endtask

  task rdreg(input [31:0] a);
    begin
      @(negedge clk); araddr = a; arvalid = 1;
      while (!arready) @(negedge clk);
      @(negedge clk); arvalid = 0;
      while (!rvalid) @(negedge clk);
      rd = rdata; @(negedge clk);
    end
  endtask

  task check(input [255:0] name, input [31:0] exp);
    begin
      if (rd !== exp) errors = errors + 1;
      $display("%0s: got %h expected %h %s", name, rd, exp, rd === exp ? "ok" : "FAIL");
    end
  endtask

  initial begin
    if ($test$plusargs("vcd")) begin $dumpfile("crc16.vcd"); $dumpvars(0, tb_crc16_axi); end
    repeat (5) @(posedge clk); rstn = 1;
    rdreg(32'h00); check("ID", 32'h43524331);
    wr(32'h00, 1);
    for (i = 0; i < 9; i = i + 1) wr(32'h04, 32'h31 + i);          // "123456789"
    rdreg(32'h0C); check("check value", 32'h29B1);
    model = 16'hFFFF;
    for (i = 0; i < 64; i = i + 1) begin
      pkt[i] = $random;
      model = model ^ {pkt[i], 8'h00};
      for (k = 0; k < 8; k = k + 1) model = model[15] ? (model << 1) ^ 16'h1021 : model << 1;
    end
    wr(32'h00, 1);
    for (i = 0; i < 64; i = i + 1) wr(32'h04, pkt[i]);
    rdreg(32'h0C); check("random DATA8", model);
    wr(32'h00, 1);
    for (i = 0; i < 64; i = i + 4) wr(32'h08, {pkt[i+3], pkt[i+2], pkt[i+1], pkt[i]});
    rdreg(32'h0C); check("random DATA32", model);
    if (errors != 0) $display("FAILED"); else $display("ALL TESTS PASSED");
    $finish;
  end
  initial begin #1000000; $display("TIMEOUT"); $finish; end
endmodule
