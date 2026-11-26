
`timescale 1ns / 1ps

module tb_bms_top;

parameter CELL_COUNT = 4;

// =====================================================
// INPUTS
// =====================================================

reg clk;
reg rst_n;
reg fault_clear;

reg [15:0] cell_voltage [0:CELL_COUNT-1];
reg [7:0] cell_temp [0:CELL_COUNT-1];
reg [15:0] current_ma;

// =====================================================
// OUTPUTS
// =====================================================

wire [CELL_COUNT-1:0] ov_fault;
wire [CELL_COUNT-1:0] uv_fault;
wire [CELL_COUNT-1:0] temp_fault;
wire oc_fault;

wire over_voltage;
wire under_voltage;
wire over_temperature;
wire over_current;
wire any_fault;

wire [CELL_COUNT-1:0] balance_en;
wire balance_needed;

wire balance_enable;
wire fault_mode;
wire system_ready;

wire charge_enable;
wire discharge_enable;


// =====================================================
// DUT INSTANTIATION
// =====================================================

bms_top #(
    .CELL_COUNT(CELL_COUNT)
) DUT (
    .clk(clk),
    .rst_n(rst_n),
    .fault_clear(fault_clear),

    .cell_voltage(cell_voltage),
    .cell_temp(cell_temp),
    .current_ma(current_ma),

    .ov_fault(ov_fault),
    .uv_fault(uv_fault),
    .temp_fault(temp_fault),
    .oc_fault(oc_fault),

    .over_voltage(over_voltage),
    .under_voltage(under_voltage),
    .over_temperature(over_temperature),
    .over_current(over_current),
    .any_fault(any_fault),

    .balance_en(balance_en),
    .balance_needed(balance_needed),

    .balance_enable(balance_enable),
    .fault_mode(fault_mode),
    .system_ready(system_ready),

    .charge_enable(charge_enable),
    .discharge_enable(discharge_enable)
);


// =====================================================
// CLOCK GENERATION
// 10 ns clock period = 100 MHz
// =====================================================

initial begin
    clk = 1'b0;
    forever #5 clk = ~clk;
end


// =====================================================
// TASK: RESTORE NORMAL BATTERY CONDITIONS
// =====================================================

task set_normal_conditions;
    integer j;
    begin
        for (j = 0; j < CELL_COUNT; j = j + 1) begin
            cell_voltage[j] = 16'd3700;
            cell_temp[j] = 8'd30;
        end

        current_ma = 16'd0;
    end
endtask


// =====================================================
// TASK: CLEAR A LATCHED FAULT
// Call only after all fault inputs are normal.
// =====================================================

task clear_fault;
    begin
        fault_clear = 1'b1;
        @(posedge clk);
        #1;
        fault_clear = 1'b0;
        #1;
    end
endtask


// =====================================================
// MAIN TEST PROCEDURE
// =====================================================

initial begin

    $display("========================================");
    $display("       BMS CONTROLLER SIMULATION");
    $display("========================================");

    // Initial values
    rst_n = 1'b0;
    fault_clear = 1'b0;

    set_normal_conditions();

    // Apply reset
    #20;
    rst_n = 1'b1;

    // Allow FSM to enter MONITOR
    @(posedge clk);
    #1;

    // -------------------------------------------------
    // TEST 1: NORMAL CONDITION
    // -------------------------------------------------

    $display("\nTEST 1: NORMAL CONDITION");

    set_normal_conditions();

    #2;

    $display("Any Fault       = %b", any_fault);
    $display("System Ready    = %b", system_ready);
    $display("Charge Enable   = %b", charge_enable);
    $display("Discharge Enable= %b", discharge_enable);

    // -------------------------------------------------
    // TEST 2: CELL BALANCING
    // -------------------------------------------------

    $display("\nTEST 2: CELL BALANCING");

    cell_voltage[0] = 16'd4150;
    cell_voltage[1] = 16'd4050;
    cell_voltage[2] = 16'd4000;
    cell_voltage[3] = 16'd4000;

    #2;

    $display("Balance Needed  = %b", balance_needed);

    // Allow FSM to enter BALANCE
    @(posedge clk);
    #1;

    $display("Balance Enable  = %b", balance_enable);
    $display("Balance Cells   = %b", balance_en);

    // -------------------------------------------------
    // TEST 3: OVERVOLTAGE
    // -------------------------------------------------

    $display("\nTEST 3: OVERVOLTAGE");

    set_normal_conditions();
    cell_voltage[0] = 16'd4300;

    #2;

    $display("OV Fault        = %b", ov_fault);
    $display("Any Fault       = %b", any_fault);
    $display("Charge Enable   = %b", charge_enable);

    // Allow FSM to enter FAULT
    @(posedge clk);
    #1;

    $display("Fault Mode      = %b", fault_mode);

    // -------------------------------------------------
    // TEST 4: UNDERVOLTAGE
    // -------------------------------------------------

    $display("\nTEST 4: UNDERVOLTAGE");

    set_normal_conditions();
    cell_voltage[1] = 16'd2800;

    #2;

    $display("UV Fault        = %b", uv_fault);
    $display("Any Fault       = %b", any_fault);
    $display("Discharge Enable= %b", discharge_enable);

    @(posedge clk);
    #1;

    $display("Fault Mode      = %b", fault_mode);

    // -------------------------------------------------
    // TEST 5: OVERTEMPERATURE
    // -------------------------------------------------

    $display("\nTEST 5: OVERTEMPERATURE");

    set_normal_conditions();
    cell_temp[2] = 8'd70;

    #2;

    $display("Temperature Fault = %b", temp_fault);
    $display("Any Fault         = %b", any_fault);

    @(posedge clk);
    #1;

    $display("Fault Mode        = %b", fault_mode);

    // -------------------------------------------------
    // TEST 6: OVERCURRENT
    // -------------------------------------------------

    $display("\nTEST 6: OVERCURRENT");

    set_normal_conditions();
    current_ma = 16'd12000;

    #2;

    $display("OC Fault        = %b", oc_fault);
    $display("Any Fault       = %b", any_fault);
    $display("Charge Enable   = %b", charge_enable);
    $display("Discharge Enable= %b", discharge_enable);

    @(posedge clk);
    #1;

    $display("Fault Mode      = %b", fault_mode);

    // -------------------------------------------------
    // TEST 7: FAULT RECOVERY
    // -------------------------------------------------

    $display("\nTEST 7: FAULT RECOVERY");

    // Restore all inputs to safe values
    set_normal_conditions();

    #2;

    $display("Any Fault Before Clear = %b", any_fault);
    $display("Fault Mode Before Clear= %b", fault_mode);

    // Clear latched fault
    clear_fault();

    // Allow FSM outputs to settle
    #2;

    $display("Any Fault After Clear  = %b", any_fault);
    $display("Fault Mode After Clear = %b", fault_mode);
    $display("System Ready           = %b", system_ready);
    $display("Charge Enable          = %b", charge_enable);
    $display("Discharge Enable       = %b", discharge_enable);

    // -------------------------------------------------
    // SIMULATION COMPLETED
    // -------------------------------------------------

    #10;

    $display("\n========================================");
    $display("       BMS SIMULATION COMPLETED");
    $display("========================================");

    $finish;

end

endmodule
