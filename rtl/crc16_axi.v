`timescale 1ns / 1ps
// crc16_axi : memory-mapped CRC16 CCITT FALSE accelerator (AXI4-Lite slave)
//   poly 0x1021, init 0xFFFF, no reflection, xorout 0x0000
//
// Register map (byte offsets from the base address):
//   0x00 CTRL   W : bit0 = 1 -> CRC register is reset to 0xFFFF
//               R : ID word 0x43524331 ("CRC1")
//   0x04 DATA8  W : wdata[7:0] is processed (1 byte per write)
//   0x08 DATA32 W : wdata is processed as 4 bytes in memory order
//                   (wdata[7:0] first, wdata[31:24] last)
//   0x0C RESULT R : current CRC value in bits [15:0]
//   0x10 LOG    W : simulation only, prints the written word ($display)
//                   0xD0D0D0D0 ends the simulation
//
// Every write is processed in a single clock cycle. The module lives outside
// the microBee core and is added to the block design with "Add Module".
module crc16_axi #(
    parameter integer C_S_AXI_ADDR_WIDTH = 32
) (
    input  wire                          s_axi_aclk,
    input  wire                          s_axi_aresetn,
    // write address
    input  wire [C_S_AXI_ADDR_WIDTH-1:0] s_axi_awaddr,
    input  wire [2:0]                    s_axi_awprot,
    input  wire                          s_axi_awvalid,
    output reg                           s_axi_awready,
    // write data
    input  wire [31:0]                   s_axi_wdata,
    input  wire [3:0]                    s_axi_wstrb,
    input  wire                          s_axi_wvalid,
    output reg                           s_axi_wready,
    // write response
    output wire [1:0]                    s_axi_bresp,
    output reg                           s_axi_bvalid,
    input  wire                          s_axi_bready,
    // read address
    input  wire [C_S_AXI_ADDR_WIDTH-1:0] s_axi_araddr,
    input  wire [2:0]                    s_axi_arprot,
    input  wire                          s_axi_arvalid,
    output reg                           s_axi_arready,
    // read data
    output reg  [31:0]                   s_axi_rdata,
    output wire [1:0]                    s_axi_rresp,
    output reg                           s_axi_rvalid,
    input  wire                          s_axi_rready
);
    localparam [15:0] POLY = 16'h1021;
    localparam [15:0] INIT = 16'hFFFF;

    assign s_axi_bresp = 2'b00;
    assign s_axi_rresp = 2'b00;

    // one byte of CRC16 CCITT (MSB first), unrolled over 8 bits
    function [15:0] crc8_step;
        input [15:0] c;
        input [7:0]  d;
        integer i;
        reg [15:0] x;
        begin
            x = c ^ {d, 8'h00};
            for (i = 0; i < 8; i = i + 1)
                x = x[15] ? ((x << 1) ^ POLY) : (x << 1);
            crc8_step = x;
        end
    endfunction

    function [15:0] crc32_step;
        input [15:0] c;
        input [31:0] w;
        begin
            crc32_step = crc8_step(crc8_step(crc8_step(crc8_step(
                             c, w[7:0]), w[15:8]), w[23:16]), w[31:24]);
        end
    endfunction

    reg [15:0] crc_q;

    // ---------------- write channel ----------------
    reg                          aw_hold, w_hold;
    reg [C_S_AXI_ADDR_WIDTH-1:0] aw_addr;
    reg [31:0]                   w_data;

    wire aw_fire = s_axi_awvalid && s_axi_awready;
    wire w_fire  = s_axi_wvalid  && s_axi_wready;

    // address and data may arrive in either order. The write is
    // performed in the cycle where both are available.
    wire                          have_aw = aw_hold || aw_fire;
    wire                          have_w  = w_hold  || w_fire;
    wire [C_S_AXI_ADDR_WIDTH-1:0] cur_addr = aw_hold ? aw_addr : s_axi_awaddr;
    wire [31:0]                   cur_data = w_hold  ? w_data  : s_axi_wdata;
    wire                          do_write = have_aw && have_w && !s_axi_bvalid;

    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_awready <= 1'b0;
            s_axi_wready  <= 1'b0;
            s_axi_bvalid  <= 1'b0;
            aw_hold       <= 1'b0;
            w_hold        <= 1'b0;
            aw_addr       <= {C_S_AXI_ADDR_WIDTH{1'b0}};
            w_data        <= 32'h0;
            crc_q         <= INIT;
        end else begin
            // ready while nothing is held and no response is pending
            s_axi_awready <= !aw_hold && !have_aw && !s_axi_bvalid;
            s_axi_wready  <= !w_hold  && !have_w  && !s_axi_bvalid;

            if (aw_fire && !do_write) begin aw_hold <= 1'b1; aw_addr <= s_axi_awaddr; end
            if (w_fire  && !do_write) begin w_hold  <= 1'b1; w_data  <= s_axi_wdata;  end

            if (do_write) begin
                aw_hold       <= 1'b0;
                w_hold        <= 1'b0;
                s_axi_awready <= 1'b0;
                s_axi_wready  <= 1'b0;
                s_axi_bvalid  <= 1'b1;
                case (cur_addr[4:2])
                    3'd0: if (cur_data[0]) crc_q <= INIT;
                    3'd1: crc_q <= crc8_step(crc_q, cur_data[7:0]);
                    3'd2: crc_q <= crc32_step(crc_q, cur_data);
                    default: ;
                endcase
            end else if (s_axi_bvalid && s_axi_bready) begin
                s_axi_bvalid <= 1'b0;
            end
        end
    end

    // simulation only log port
    // synthesis translate_off
    always @(posedge s_axi_aclk) begin
        if (s_axi_aresetn && do_write && cur_addr[4:2] == 3'd4) begin
            $display("CRCLOG %08h", cur_data);
            if (cur_data == 32'hD0D0D0D0) begin
                $display("CRCLOG DONE");
                $finish;
            end
        end
    end
    // synthesis translate_on

    // ---------------- read channel ----------------
    always @(posedge s_axi_aclk) begin
        if (!s_axi_aresetn) begin
            s_axi_arready <= 1'b0;
            s_axi_rvalid  <= 1'b0;
            s_axi_rdata   <= 32'h0;
        end else begin
            s_axi_arready <= !s_axi_rvalid && !s_axi_arready;
            if (s_axi_arvalid && s_axi_arready) begin
                s_axi_arready <= 1'b0;
                s_axi_rvalid  <= 1'b1;
                case (s_axi_araddr[4:2])
                    3'd0:    s_axi_rdata <= 32'h43524331;
                    3'd3:    s_axi_rdata <= {16'h0000, crc_q};
                    default: s_axi_rdata <= 32'h0;
                endcase
            end else if (s_axi_rvalid && s_axi_rready) begin
                s_axi_rvalid <= 1'b0;
            end
        end
    end
endmodule
