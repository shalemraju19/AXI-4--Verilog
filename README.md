# AXI-4--Verilog
# Advanced AXI4-Compliant Memory Controller

## Description
This repository contains a Verilog RTL structural template for a high-performance AXI4-compliant IP block. The design is engineered to support advanced AMBA AXI4 protocol features, including Burst handling, Exclusive Access monitoring, and ID-based tracking for Out-of-Order completion, making it suitable for high-throughput SoC environments.

## Core Features
*   **Five Independent Channels:** Full implementation of Read Address (AR), Read Data (R), Write Address (AW), Write Data (W), and Write Response (B) channels with standard `VALID`/`READY` handshakes.
*   **Transaction Tracking:** ID-based tracking (`AWID`, `ARID`, `RID`, `BID`) structurally set up to support out-of-order transaction completion.
*   **Advanced Burst Handling:** Dedicated burst address calculators supporting `FIXED`, `INCR`, and `WRAP` burst types.
*   **Exclusive Access Support:** Hardware-level atomic operation monitoring using `ARLOCK`/`AWLOCK` signaling.

## Module Hierarchy
*   `axi_top`: The main top-level wrapper interconnecting all sub-modules.
    *   `axi_burst_calc`: Computes the next address and wrap boundaries based on burst type and size.
    *   `axi_exclusive_monitor`: Tracks locking mechanisms and validates exclusive write phases.
    *   `axi_ooo_tracker`: ID scorecard preventing Read-After-Write (RAW) / Write-After-Write (WAW) hazards.

## Getting Started

### Prerequisites
*   A Verilog HDL simulator (e.g., Xilinx Vivado, ModelSim, or Icarus Verilog).

### Simulation Instructions
1.  Clone this repository to your local machine.
2.  Add `axi_top.v` (or the combined Verilog file) and `axi_top_tb.v` to your simulation project.
3.  Set `axi_top_tb` as the top-level module.
4.  Run the simulation. The testbench initializes the controller, executes a basic write transaction (AW, W, B phases), and follows up with a basic read transaction (AR, R phases).
5.  Observe the `$display` outputs in the console and view the waveform to track the independent channel handshakes.

---
**Author:** Shalem Raju Redapangu | RTL Design Engineer
