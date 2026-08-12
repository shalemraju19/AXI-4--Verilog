`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Design Name: AXI4-Compliant Memory Controller (All-In-One Structural Template)
// Description: Implements 5 independent channels, Burst (FIXED/INCR/WRAP) logic,
//              Exclusive Access monitoring, and structural ID tracking for OOO.
//////////////////////////////////////////////////////////////////////////////////

// ===============================================================================
// 1. BURST ADDRESS GENERATOR
// ===============================================================================
module axi_burst_calc #(
    parameter ADDR_WIDTH = 32
)(
    input  wire                  clk,
    input  wire                  resetn,
    input  wire                  calc_en,
    input  wire [ADDR_WIDTH-1:0] start_addr,
    input  wire [7:0]            burst_len,
    input  wire [2:0]            burst_size,
    input  wire [1:0]            burst_type, // 00: FIXED, 01: INCR, 10: WRAP
    
    output reg  [ADDR_WIDTH-1:0] next_addr,
    output reg                   wrap_boundary
);
    
    wire [ADDR_WIDTH-1:0] wrap_size;
    assign wrap_size = (1 << burst_size) * (burst_len + 1);
    
    always @(posedge clk) begin
        if (!resetn) begin
            next_addr <= 0;
            wrap_boundary <= 0;
        end else if (calc_en) begin
            case (burst_type)
                2'b00: // FIXED
                    next_addr <= start_addr;
                2'b01: // INCR
                    next_addr <= start_addr + (1 << burst_size);
                2'b10: // WRAP
                    begin
                        if ((start_addr + (1 << burst_size)) % wrap_size == 0) begin
                            next_addr <= start_addr - wrap_size + (1 << burst_size);
                            wrap_boundary <= 1;
                        end else begin
                            next_addr <= start_addr + (1 << burst_size);
                            wrap_boundary <= 0;
                        end
                    end
                default: 
                    next_addr <= start_addr;
            endcase
        end
    end
endmodule

// ===============================================================================
// 2. EXCLUSIVE ACCESS MONITOR
// ===============================================================================
module axi_exclusive_monitor #(
    parameter ADDR_WIDTH = 32,
    parameter ID_WIDTH   = 4
)(
    input  wire                  clk,
    input  wire                  resetn,
    
    // AR Channel Monitor
    input  wire                  arvalid,
    input  wire                  arready,
    input  wire                  arlock,
    input  wire [ID_WIDTH-1:0]   arid,
    input  wire [ADDR_WIDTH-1:0] araddr,
    
    // AW Channel Monitor (Validation)
    input  wire                  awvalid,
    input  wire                  awready,
    input  wire                  awlock,
    input  wire [ID_WIDTH-1:0]   awid,
    input  wire [ADDR_WIDTH-1:0] awaddr,
    
    output reg                   excl_success
);

    reg [ADDR_WIDTH-1:0] locked_addr;
    reg [ID_WIDTH-1:0]   locked_id;
    reg                  lock_active;

    always @(posedge clk) begin
        if (!resetn) begin
            locked_addr  <= 0;
            locked_id    <= 0;
            lock_active  <= 0;
            excl_success <= 0;
        end else begin
            // Register Lock on AR Phase
            if (arvalid && arready && arlock) begin
                locked_addr <= araddr;
                locked_id   <= arid;
                lock_active <= 1;
            end
            
            // Validate Lock on AW Phase
            if (awvalid && awready && awlock) begin
                if (lock_active && (awid == locked_id) && (awaddr == locked_addr)) begin
                    excl_success <= 1'b1; // EXOKAY
                    lock_active  <= 1'b0; // Clear lock after successful write
                end else begin
                    excl_success <= 1'b0; // OKAY (Lock failed or mismatch)
                end
            end else begin
                excl_success <= 1'b0;
            end
        end
    end
endmodule

// ===============================================================================
// 3. OUT-OF-ORDER ID TRACKER (QUEUE)
// ===============================================================================
module axi_ooo_tracker #(
    parameter ID_WIDTH = 4
)(
    input  wire clk,
    input  wire resetn,
    
    // Registration Phase (AW/AR)
    input  wire register_valid,
    input  wire [ID_WIDTH-1:0] req_id,
    
    // Completion Phase (B/R)
    input  wire complete_valid,
    input  wire [ID_WIDTH-1:0] comp_id,
    
    output wire allow_transaction // Prevents WAW/RAW hazards on same ID
);

    // Simple scoreboard to track active IDs (1 = Active, 0 = Free)
    reg [(1<<ID_WIDTH)-1:0] active_id_scoreboard;
    
    assign allow_transaction = ~active_id_scoreboard[req_id];

    always @(posedge clk) begin
        if (!resetn) begin
            active_id_scoreboard <= 0;
        end else begin
            if (register_valid && allow_transaction) begin
                active_id_scoreboard[req_id] <= 1'b1;
            end
            if (complete_valid) begin
                active_id_scoreboard[comp_id] <= 1'b0;
            end
        end
    end
endmodule

// ===============================================================================
// 4. TOP-LEVEL AXI4 WRAPPER
// ===============================================================================
module axi_top #(
    parameter AXI_ID_WIDTH   = 4,
    parameter AXI_ADDR_WIDTH = 32,
    parameter AXI_DATA_WIDTH = 64
)(
    input  wire aclk,
    input  wire aresetn,

    // 1. Write Address Channel (AW)
    input  wire [AXI_ID_WIDTH-1:0]   awid,
    input  wire [AXI_ADDR_WIDTH-1:0] awaddr,
    input  wire [7:0]                awlen,
    input  wire [2:0]                awsize,
    input  wire [1:0]                awburst,
    input  wire                      awlock,
    input  wire [3:0]                awcache,
    input  wire [2:0]                awprot,
    input  wire                      awvalid,
    output reg                       awready,

    // 2. Write Data Channel (W)
    input  wire [AXI_DATA_WIDTH-1:0]   wdata,
    input  wire [(AXI_DATA_WIDTH/8)-1:0] wstrb,
    input  wire                        wlast,
    input  wire                        wvalid,
    output reg                         wready,

    // 3. Write Response Channel (B)
    output reg  [AXI_ID_WIDTH-1:0]   bid,
    output reg  [1:0]                bresp,
    output reg                       bvalid,
    input  wire                      bready,

    // 4. Read Address Channel (AR)
    input  wire [AXI_ID_WIDTH-1:0]   arid,
    input  wire [AXI_ADDR_WIDTH-1:0] araddr,
    input  wire [7:0]                arlen,
    input  wire [2:0]                arsize,
    input  wire [1:0]                arburst,
    input  wire                      arlock,
    input  wire [3:0]                arcache,
    input  wire [2:0]                arprot,
    input  wire                      arvalid,
    output reg                       arready,

    // 5. Read Data Channel (R)
    output reg  [AXI_ID_WIDTH-1:0]   rid,
    output reg  [AXI_DATA_WIDTH-1:0] rdata,
    output reg  [1:0]                rresp,
    output reg                       rlast,
    output reg                       rvalid,
    input  wire                      rready
);

    // Internal Wires for Sub-modules
    wire [AXI_ADDR_WIDTH-1:0] next_aw_addr, next_ar_addr;
    wire aw_wrap_bound, ar_wrap_bound;
    wire excl_success_flag;
    wire allow_aw_trans, allow_ar_trans;

    // Instantiate Write Burst Calculator
    axi_burst_calc #( .ADDR_WIDTH(AXI_ADDR_WIDTH) ) AW_BURST_CALC (
        .clk(aclk),
        .resetn(aresetn),
        .calc_en(awvalid && awready),
        .start_addr(awaddr),
        .burst_len(awlen),
        .burst_size(awsize),
        .burst_type(awburst),
        .next_addr(next_aw_addr),
        .wrap_boundary(aw_wrap_bound)
    );

    // Instantiate Read Burst Calculator
    axi_burst_calc #( .ADDR_WIDTH(AXI_ADDR_WIDTH) ) AR_BURST_CALC (
        .clk(aclk),
        .resetn(aresetn),
        .calc_en(arvalid && arready),
        .start_addr(araddr),
        .burst_len(arlen),
        .burst_size(arsize),
        .burst_type(arburst),
        .next_addr(next_ar_addr),
        .wrap_boundary(ar_wrap_bound)
    );

    // Instantiate Exclusive Access Monitor
    axi_exclusive_monitor #( 
        .ADDR_WIDTH(AXI_ADDR_WIDTH), 
        .ID_WIDTH(AXI_ID_WIDTH) 
    ) EXCL_MONITOR (
        .clk(aclk),
        .resetn(aresetn),
        .arvalid(arvalid), .arready(arready), .arlock(arlock), .arid(arid), .araddr(araddr),
        .awvalid(awvalid), .awready(awready), .awlock(awlock), .awid(awid), .awaddr(awaddr),
        .excl_success(excl_success_flag)
    );

    // Instantiate OOO Tracker for Writes
    axi_ooo_tracker #( .ID_WIDTH(AXI_ID_WIDTH) ) AW_TRACKER (
        .clk(aclk),
        .resetn(aresetn),
        .register_valid(awvalid && awready),
        .req_id(awid),
        .complete_valid(bvalid && bready),
        .comp_id(bid),
        .allow_transaction(allow_aw_trans)
    );

    // Instantiate OOO Tracker for Reads
    axi_ooo_tracker #( .ID_WIDTH(AXI_ID_WIDTH) ) AR_TRACKER (
        .clk(aclk),
        .resetn(aresetn),
        .register_valid(arvalid && arready),
        .req_id(arid),
        .complete_valid(rvalid && rready && rlast),
        .comp_id(rid),
        .allow_transaction(allow_ar_trans)
    );

    // =========================================================
    // Dummy State Logic for Channel Handshakes (Skeleton)
    // =========================================================
    
    // AW Handshake
    always @(posedge aclk) begin
        if (!aresetn) awready <= 0;
        else if (awvalid && !awready && allow_aw_trans) awready <= 1;
        else awready <= 0;
    end

    // W Handshake (Assumes in-order data phase for the accepted AWID)
    always @(posedge aclk) begin
        if (!aresetn) wready <= 0;
        else if (wvalid && !wready) wready <= 1;
        else wready <= 0;
    end

    // B Handshake (Response phase)
    always @(posedge aclk) begin
        if (!aresetn) begin
            bvalid <= 0;
            bid <= 0;
            bresp <= 0;
        end else if (wvalid && wready && wlast) begin
            bvalid <= 1;
            bid <= awid; // Inherit ID from AW phase
            bresp <= excl_success_flag ? 2'b01 : 2'b00; // EXOKAY or OKAY
        end else if (bvalid && bready) begin
            bvalid <= 0;
        end
    end

    // AR Handshake
    always @(posedge aclk) begin
        if (!aresetn) arready <= 0;
        else if (arvalid && !arready && allow_ar_trans) arready <= 1;
        else arready <= 0;
    end

    // R Handshake (Data output phase)
    always @(posedge aclk) begin
        if (!aresetn) begin
            rvalid <= 0;
            rid <= 0;
            rlast <= 0;
            rresp <= 0;
        end else if (arvalid && arready) begin
            rvalid <= 1;
            rid <= arid;
            rlast <= 1; // Simplified: Assumes 1-beat read for skeleton
            rresp <= 2'b00; // OKAY
        end else if (rvalid && rready) begin
            rvalid <= 0;
            rlast <= 0;
        end
    end

endmodule