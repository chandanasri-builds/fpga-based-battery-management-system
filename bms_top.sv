
`timescale 1ns / 1ps

// =====================================================
// 1. VOLTAGE MONITOR
// =====================================================

module voltage_monitor #(
    parameter CELL_COUNT = 4,
    parameter CELL_OV = 4200,
    parameter CELL_UV = 3000
)(
    input wire [15:0] cell_voltage [0:CELL_COUNT-1],
    output reg [CELL_COUNT-1:0] ov_fault,
    output reg [CELL_COUNT-1:0] uv_fault
);

integer i;

always @(*) begin
    ov_fault = {CELL_COUNT{1'b0}};
    uv_fault = {CELL_COUNT{1'b0}};

    for (i = 0; i < CELL_COUNT; i = i + 1) begin
        if (cell_voltage[i] >= CELL_OV)
            ov_fault[i] = 1'b1;

        if (cell_voltage[i] <= CELL_UV)
            uv_fault[i] = 1'b1;
    end
end

endmodule


// =====================================================
// 2. TEMPERATURE MONITOR
// =====================================================

module temperature_monitor #(
    parameter CELL_COUNT = 4,
    parameter TEMP_LIMIT = 60
)(
    input wire [7:0] cell_temp [0:CELL_COUNT-1],
    output reg [CELL_COUNT-1:0] temp_fault
);

integer i;

always @(*) begin
    temp_fault = {CELL_COUNT{1'b0}};

    for (i = 0; i < CELL_COUNT; i = i + 1) begin
        if (cell_temp[i] >= TEMP_LIMIT)
            temp_fault[i] = 1'b1;
    end
end

endmodule


// =====================================================
// 3. CURRENT MONITOR
// =====================================================

module current_monitor #(
    parameter CURRENT_LIMIT_MA = 10000
)(
    input wire [15:0] current_ma,
    output wire oc_fault
);

assign oc_fault = (current_ma >= CURRENT_LIMIT_MA);

endmodule


// =====================================================
// 4. FAULT DETECTOR
// =====================================================

module fault_detector #(
    parameter CELL_COUNT = 4
)(
    input wire [CELL_COUNT-1:0] ov_fault,
    input wire [CELL_COUNT-1:0] uv_fault,
    input wire [CELL_COUNT-1:0] temp_fault,
    input wire oc_fault,

    output wire over_voltage,
    output wire under_voltage,
    output wire over_temperature,
    output wire over_current,
    output wire any_fault
);

assign over_voltage     = |ov_fault;
assign under_voltage    = |uv_fault;
assign over_temperature = |temp_fault;
assign over_current     = oc_fault;

assign any_fault = over_voltage |
                   under_voltage |
                   over_temperature |
                   over_current;

endmodule


// =====================================================
// 5. CELL BALANCING
// =====================================================

module cell_balancing #(
    parameter CELL_COUNT = 4,
    parameter CELL_OV_MV = 4200,
    parameter CELL_UV_MV = 3000,
    parameter BALANCE_DELTA_MV = 50,
    parameter BALANCE_START_MV = 4000
)(
    input wire [15:0] cell_voltage [0:CELL_COUNT-1],
    input wire [CELL_COUNT-1:0] temp_fault,
    input wire [CELL_COUNT-1:0] ov_fault,
    input wire [CELL_COUNT-1:0] uv_fault,
    input wire any_fault,
    input wire enable,

    output reg balance_needed,
    output reg [CELL_COUNT-1:0] balance_en
);

integer i;

reg [15:0] max_mv;
reg [15:0] min_mv;

always @(*) begin

    max_mv = cell_voltage[0];
    min_mv = cell_voltage[0];

    // Find maximum and minimum cell voltages
    for (i = 1; i < CELL_COUNT; i = i + 1) begin

        if (cell_voltage[i] > max_mv)
            max_mv = cell_voltage[i];

        if (cell_voltage[i] < min_mv)
            min_mv = cell_voltage[i];

    end

    balance_needed = 1'b0;
    balance_en = {CELL_COUNT{1'b0}};

    // Check balancing conditions
    if ((max_mv >= BALANCE_START_MV) &&
        ((max_mv - min_mv) >= BALANCE_DELTA_MV) &&
        (max_mv < CELL_OV_MV) &&
        (min_mv > CELL_UV_MV) &&
        (temp_fault == {CELL_COUNT{1'b0}}) &&
        (ov_fault == {CELL_COUNT{1'b0}}) &&
        (uv_fault == {CELL_COUNT{1'b0}}) &&
        (!any_fault)) begin

        balance_needed = 1'b1;

        // Enable balancing only when FSM permits it
        if (enable) begin
            for (i = 0; i < CELL_COUNT; i = i + 1) begin
                if (cell_voltage[i] == max_mv)
                    balance_en[i] = 1'b1;
            end
        end
    end

end

endmodule


// =====================================================
// 6. BMS FINITE STATE MACHINE
// =====================================================

module bms_fsm (
    input wire clk,
    input wire rst_n,
    input wire any_fault,
    input wire balance_needed,
    input wire fault_clear,

    output reg balance_enable,
    output reg fault_mode,
    output reg system_ready
);

localparam IDLE    = 2'b00;
localparam MONITOR = 2'b01;
localparam BALANCE = 2'b10;
localparam FAULT   = 2'b11;

reg [1:0] current_state;
reg [1:0] next_state;

// State register
always @(posedge clk or negedge rst_n) begin

    if (!rst_n)
        current_state <= IDLE;
    else
        current_state <= next_state;

end

// Next-state logic
always @(*) begin

    next_state = current_state;

    case (current_state)

        IDLE: begin
            next_state = MONITOR;
        end

        MONITOR: begin
            if (any_fault)
                next_state = FAULT;
            else if (balance_needed)
                next_state = BALANCE;
            else
                next_state = MONITOR;
        end

        BALANCE: begin
            if (any_fault)
                next_state = FAULT;
            else if (!balance_needed)
                next_state = MONITOR;
            else
                next_state = BALANCE;
        end

        FAULT: begin
            if (fault_clear && !any_fault)
                next_state = MONITOR;
            else
                next_state = FAULT;
        end

        default: begin
            next_state = IDLE;
        end

    endcase

end

// Output logic
always @(*) begin

    balance_enable = 1'b0;
    fault_mode = 1'b0;
    system_ready = 1'b0;

    case (current_state)

        MONITOR: begin
            system_ready = 1'b1;
        end

        BALANCE: begin
            balance_enable = 1'b1;
            system_ready = 1'b1;
        end

        FAULT: begin
            fault_mode = 1'b1;
        end

        default: begin
        end

    endcase

end

endmodule


// =====================================================
// 7. PROTECTION CONTROLLER
// =====================================================

module protection_controller (
    input wire ov_any,
    input wire uv_any,
    input wire ot_any,
    input wire oc_fault,
    input wire system_ready,
    input wire fault_mode,

    output wire charge_enable,
    output wire discharge_enable
);

assign charge_enable =
    system_ready && !fault_mode &&
    !(ov_any || ot_any || oc_fault);

assign discharge_enable =
    system_ready && !fault_mode &&
    !(uv_any || ot_any || oc_fault);

endmodule


// =====================================================
// 8. TOP MODULE
// =====================================================

module bms_top #(
    parameter CELL_COUNT = 4,
    parameter CELL_OV = 4200,
    parameter CELL_UV = 3000,
    parameter TEMP_LIMIT = 60,
    parameter CURRENT_LIMIT_MA = 10000,
    parameter BALANCE_DELTA_MV = 50,
    parameter BALANCE_START_MV = 4000
)(
    input wire clk,
    input wire rst_n,
    input wire fault_clear,

    input wire [15:0] cell_voltage [0:CELL_COUNT-1],
    input wire [7:0] cell_temp [0:CELL_COUNT-1],
    input wire [15:0] current_ma,

    output wire [CELL_COUNT-1:0] ov_fault,
    output wire [CELL_COUNT-1:0] uv_fault,
    output wire [CELL_COUNT-1:0] temp_fault,
    output wire oc_fault,

    output wire over_voltage,
    output wire under_voltage,
    output wire over_temperature,
    output wire over_current,
    output wire any_fault,

    output wire [CELL_COUNT-1:0] balance_en,
    output wire balance_needed,

    output wire balance_enable,
    output wire fault_mode,
    output wire system_ready,

    output wire charge_enable,
    output wire discharge_enable
);

// 1. Voltage monitor
voltage_monitor #(
    .CELL_COUNT(CELL_COUNT),
    .CELL_OV(CELL_OV),
    .CELL_UV(CELL_UV)
) VM (
    .cell_voltage(cell_voltage),
    .ov_fault(ov_fault),
    .uv_fault(uv_fault)
);


// 2. Temperature monitor
temperature_monitor #(
    .CELL_COUNT(CELL_COUNT),
    .TEMP_LIMIT(TEMP_LIMIT)
) TM (
    .cell_temp(cell_temp),
    .temp_fault(temp_fault)
);


// 3. Current monitor
current_monitor #(
    .CURRENT_LIMIT_MA(CURRENT_LIMIT_MA)
) CM (
    .current_ma(current_ma),
    .oc_fault(oc_fault)
);


// 4. Fault detector
fault_detector #(
    .CELL_COUNT(CELL_COUNT)
) FD (
    .ov_fault(ov_fault),
    .uv_fault(uv_fault),
    .temp_fault(temp_fault),
    .oc_fault(oc_fault),

    .over_voltage(over_voltage),
    .under_voltage(under_voltage),
    .over_temperature(over_temperature),
    .over_current(over_current),
    .any_fault(any_fault)
);


// 5. Cell balancing
cell_balancing #(
    .CELL_COUNT(CELL_COUNT),
    .CELL_OV_MV(CELL_OV),
    .CELL_UV_MV(CELL_UV),
    .BALANCE_DELTA_MV(BALANCE_DELTA_MV),
    .BALANCE_START_MV(BALANCE_START_MV)
) CB (
    .cell_voltage(cell_voltage),
    .temp_fault(temp_fault),
    .ov_fault(ov_fault),
    .uv_fault(uv_fault),
    .any_fault(any_fault),
    .enable(balance_enable),

    .balance_needed(balance_needed),
    .balance_en(balance_en)
);


// 6. BMS FSM
bms_fsm FSM (
    .clk(clk),
    .rst_n(rst_n),
    .any_fault(any_fault),
    .balance_needed(balance_needed),
    .fault_clear(fault_clear),

    .balance_enable(balance_enable),
    .fault_mode(fault_mode),
    .system_ready(system_ready)
);


// 7. Protection controller
protection_controller PC (
    .ov_any(over_voltage),
    .uv_any(under_voltage),
    .ot_any(over_temperature),
    .oc_fault(over_current),
    .system_ready(system_ready),
    .fault_mode(fault_mode),

    .charge_enable(charge_enable),
    .discharge_enable(discharge_enable)
);

endmodule
