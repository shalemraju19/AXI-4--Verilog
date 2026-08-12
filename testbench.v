`timescale 1ns / 1ps

module axi_top_tb;

    // Parameters
    parameter AXI_ID_WIDTH   = 4;
    parameter AXI_ADDR_WIDTH = 32;
    parameter AXI_DATA_WIDTH = 64;

    // Clock and Reset
    reg aclk;
    reg aresetn;

    // Write Address Channel (AW)
    reg [AXI_ID_WIDTH-1:0]   awid;
    reg [AXI_ADDR_WIDTH-1:0] awaddr;
    reg [7:0]                awlen;
    reg [2:0]                awsize;
    reg [1:0]                awburst;
    reg                      awlock;
    reg [3:0]                awcache;
    reg [2:0]                awprot;
    reg                      awvalid;
    wire                     awready;

    // Write Data Channel (W)
    reg [AXI_DATA_WIDTH-1:0]   wdata;
    reg [(AXI_DATA_WIDTH/8)-1:0] wstrb;
    reg                        wlast;
    reg                        wvalid;
    wire                       wready;

    // Write Response Channel (B)
    wire [AXI_ID_WIDTH-1:0]  bid;
    wire [1:0]               bresp;
    wire                     bvalid;
    reg                      bready;

    // Read Address Channel (AR)
    reg [AXI_ID_WIDTH-1:0]   arid;
    reg [AXI_ADDR_WIDTH-1:0] araddr;
    reg [7:0]                arlen;
    reg [2:0]                arsize;
    reg [1:0]                arburst;
    reg                      arlock;
    reg [3:0]                arcache;
    reg [2:0]                arprot;
    reg                      arvalid;
    wire                     arready;

    // Read Data Channel (R)
    wire [AXI_ID_WIDTH-1:0]   rid;
    wire [AXI_DATA_WIDTH-1:0] rdata;
    wire [1:0]                rresp;
    wire                      rlast;
    wire                      rvalid;
    reg                       rready;

    // Instantiate the Device Under Test (DUT)
    axi_top #(
        .AXI_ID_WIDTH(AXI_ID_WIDTH),
        .AXI_ADDR_WIDTH(AXI_ADDR_WIDTH),
        .AXI_DATA_WIDTH(AXI_DATA_WIDTH)
    ) DUT (
        .aclk(aclk),
        .aresetn(aresetn),

        // AW Channel
        .awid(awid), .awaddr(awaddr), .awlen(awlen), .awsize(awsize), 
        .awburst(awburst), .awlock(awlock), .awcache(awcache), .awprot(awprot), 
        .awvalid(awvalid), .awready(awready),

        // W Channel
        .wdata(wdata), .wstrb(wstrb), .wlast(wlast), .wvalid(wvalid), .wready(wready),

        // B Channel
        .bid(bid), .bresp(bresp), .bvalid(bvalid), .bready(bready),

        // AR Channel
        .arid(arid), .araddr(araddr), .arlen(arlen), .arsize(arsize), 
        .arburst(arburst), .arlock(arlock), .arcache(arcache), .arprot(arprot), 
        .arvalid(arvalid), .arready(arready),

        // R Channel
        .rid(rid), .rdata(rdata), .rresp(rresp), .rlast(rlast), .rvalid(rvalid), .rready(rready)
    );

    // Clock Generation (100 MHz)
    initial begin
        aclk = 0;
        forever #5 aclk = ~aclk;
    end

    // Test Sequence
    initial begin
        // Initialize Inputs
        aresetn = 0;
        
        awvalid = 0; awid = 0; awaddr = 0; awlen = 0; awsize = 3'b011; awburst = 2'b01; awlock = 0; awcache = 0; awprot = 0;
        wvalid = 0; wdata = 0; wstrb = 8'hFF; wlast = 0;
        bready = 0;
        
        arvalid = 0; arid = 0; araddr = 0; arlen = 0; arsize = 3'b011; arburst = 2'b01; arlock = 0; arcache = 0; arprot = 0;
        rready = 0;

        // Apply Reset
        #20;
        aresetn = 1;
        #20;

        $display("--- Starting AXI4 Write Transaction ---");
        
        // 1. Drive Write Address (AW)
        @(posedge aclk);
        awvalid = 1;
        awid    = 4'h1;
        awaddr  = 32'h0000_1000;
        wait(awready);
        @(posedge aclk);
        awvalid = 0;
        $display("[%0t] AW Phase Complete. AWID: %h, AWADDR: %h", $time, awid, awaddr);

        // 2. Drive Write Data (W)
        wvalid = 1;
        wdata  = 64'hDEADBEEF_CAFEBABE;
        wlast  = 1; // Single beat burst for simplicity
        wait(wready);
        @(posedge aclk);
        wvalid = 0;
        wlast  = 0;
        $display("[%0t] W Phase Complete. WDATA: %h", $time, wdata);

        // 3. Wait for Write Response (B)
        bready = 1;
        wait(bvalid);
        $display("[%0t] B Phase Complete. BID: %h, BRESP: %b", $time, bid, bresp);
        @(posedge aclk);
        bready = 0;

        #40;

        $display("--- Starting AXI4 Read Transaction ---");

        // 4. Drive Read Address (AR)
        @(posedge aclk);
        arvalid = 1;
        arid    = 4'h2;
        araddr  = 32'h0000_2000;
        wait(arready);
        @(posedge aclk);
        arvalid = 0;
        $display("[%0t] AR Phase Complete. ARID: %h, ARADDR: %h", $time, arid, araddr);

        // 5. Wait for Read Data (R)
        rready = 1;
        wait(rvalid && rlast);
        $display("[%0t] R Phase Complete. RID: %h, RLAST: %b", $time, rid, rlast);
        @(posedge aclk);
        rready = 0;

        #50;
        $display("--- Simulation Complete ---");
        $finish;
    end

endmodule