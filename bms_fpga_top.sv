
`timescale 1ns / 1ps

module bms_fpga_demo #(
    parameter integer CLK_HZ = 100_000_000
)(
    input  logic clk,
    input  logic sw_pause,
    output logic [7:0] led,

    // Basys 3 seven-segment display
    output logic [6:0] seg,
    output logic [3:0] an,
    output logic dp
);

    // =========================================
    // TIMER PARAMETERS
    // =========================================

    localparam integer SCENARIO_CYCLES = CLK_HZ * 9;
    localparam integer PAGE_CYCLES = CLK_HZ;
    localparam integer SCAN_CYCLES = 100_000;

    logic [31:0] scenario_count = 0;
    logic [31:0] page_count = 0;
    logic [16:0] scan_count = 0;

    logic [2:0] scenario_index = 0;
    logic [3:0] page_index = 0;

    // =========================================
    // INTERNAL RESET
    // =========================================

    logic [1:0] reset_pipe = 2'b00;

    always_ff @(posedge clk) begin
        reset_pipe <= {reset_pipe[0], 1'b1};
    end

    wire rst_n = reset_pipe[1];

    // =========================================
    // BMS SIGNALS
    // =========================================

    logic fault_clear;

    logic [15:0] cell_voltage [0:3];
    logic [7:0] cell_temp [0:3];
    logic [15:0] current_ma;

    logic [3:0] ov_fault, uv_fault, temp_fault;
    logic oc_fault;

    logic over_voltage, under_voltage;
    logic over_temperature, over_current;
    logic any_fault;

    logic [3:0] balance_en;
    logic balance_needed;

    logic balance_enable;
    logic fault_mode;
    logic system_ready;

    logic charge_enable;
    logic discharge_enable;

    integer i;

    // =========================================
    // AUTOMATIC SCENARIO AND DISPLAY TIMERS
    // =========================================

    always_ff @(posedge clk) begin

        if (!rst_n) begin
            scenario_count <= 0;
            page_count <= 0;
            scenario_index <= 0;
            page_index <= 0;
        end

        else if (!sw_pause) begin

            // Scenario timer: 9 seconds
            if (scenario_count >= SCENARIO_CYCLES - 1) begin
                scenario_count <= 0;

                if (scenario_index == 5)
                    scenario_index <= 0;
                else
                    scenario_index <= scenario_index + 1'b1;
            end
            else begin
                scenario_count <= scenario_count + 1'b1;
            end

            // Display page timer: 1 second
            if (page_count >= PAGE_CYCLES - 1) begin
                page_count <= 0;

                if (page_index == 8)
                    page_index <= 0;
                else
                    page_index <= page_index + 1'b1;
            end
            else begin
                page_count <= page_count + 1'b1;
            end

        end
    end

    // =========================================
    // SIMULATED BATTERY PARAMETERS
    // =========================================

    always_comb begin

        for (i = 0; i < 4; i = i + 1) begin
            cell_voltage[i] = 16'd3700;
            cell_temp[i] = 8'd30;
        end

        current_ma = 16'd5000;

        case (scenario_index)

            // Scenario 0: Normal
            0: begin
                cell_voltage[0] = 3700;
                cell_voltage[1] = 3720;
                cell_voltage[2] = 3690;
                cell_voltage[3] = 3710;
                current_ma = 5000;
            end

            // Scenario 1: Overvoltage
            1: begin
                cell_voltage[0] = 4300;
            end

            // Scenario 2: Undervoltage
            2: begin
                cell_voltage[1] = 2800;
            end

            // Scenario 3: Overtemperature
            3: begin
                cell_temp[2] = 70;
            end

            // Scenario 4: Overcurrent
            4: begin
                current_ma = 12000;
            end

            // Scenario 5: Cell balancing
            5: begin
                cell_voltage[0] = 4150;
                cell_voltage[1] = 4000;
                cell_voltage[2] = 4050;
                cell_voltage[3] = 3900;
            end

            default: begin
            end

        endcase
    end

    // Clear a latched fault when normal scenario returns
    assign fault_clear = (scenario_index == 0 || scenario_index == 5);

    // =========================================
    // BMS CONTROLLER
    // =========================================

    bms_top #(
        .CELL_COUNT(4)
    ) BMS_INST (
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

    // =========================================
    // EIGHT ONBOARD LED INDICATORS
    // =========================================

    always_comb begin
        led[0] = system_ready;
        led[1] = over_voltage;
        led[2] = under_voltage;
        led[3] = over_temperature;
        led[4] = over_current;
        led[5] = balance_needed;
        led[6] = charge_enable;
        led[7] = discharge_enable;
    end

    // =========================================
    // SELECT ONE OF NINE DISPLAY VALUES
    // =========================================

    logic [15:0] display_value;

    always_comb begin

        case (page_index)

            0: display_value = cell_voltage[0];
            1: display_value = cell_voltage[1];
            2: display_value = cell_voltage[2];
            3: display_value = cell_voltage[3];

            4: display_value = {8'd0, cell_temp[0]};
            5: display_value = {8'd0, cell_temp[1]};
            6: display_value = {8'd0, cell_temp[2]};
            7: display_value = {8'd0, cell_temp[3]};

            8: display_value = current_ma / 10;

            default: display_value = 0;

        endcase
    end

    // =========================================
    // SEVEN-SEGMENT DISPLAY MULTIPLEXING
    // =========================================

    logic [3:0] digit_value;
    logic [1:0] digit_select;

    logic [3:0] thousands;
    logic [3:0] hundreds;
    logic [3:0] tens;
    logic [3:0] ones;

    assign thousands = (display_value / 1000) % 10;
    assign hundreds  = (display_value / 100) % 10;
    assign tens      = (display_value / 10) % 10;
    assign ones      = display_value % 10;

    always_ff @(posedge clk) begin
        if (!rst_n) begin
            scan_count <= 0;
            digit_select <= 0;
        end
        else begin
            if (scan_count >= SCAN_CYCLES - 1) begin
                scan_count <= 0;
                digit_select <= digit_select + 1'b1;
            end
            else begin
                scan_count <= scan_count + 1'b1;
            end
        end
    end

    always_comb begin

        an = 4'b1111;
        digit_value = 4'd0;

        case (digit_select)

            2'd0: begin
                an = 4'b1110;
                digit_value = ones;
            end

            2'd1: begin
                an = 4'b1101;
                digit_value = tens;
            end

            2'd2: begin
                an = 4'b1011;
                digit_value = hundreds;
            end

            2'd3: begin
                an = 4'b0111;
                digit_value = thousands;
            end

        endcase
    end

    // Active-low seven-segment decoder
    always_comb begin

        case (digit_value)

            4'd0: seg = 7'b1000000;
            4'd1: seg = 7'b1111001;
            4'd2: seg = 7'b0100100;
            4'd3: seg = 7'b0110000;
            4'd4: seg = 7'b0011001;
            4'd5: seg = 7'b0010010;
            4'd6: seg = 7'b0000010;
            4'd7: seg = 7'b1111000;
            4'd8: seg = 7'b0000000;
            4'd9: seg = 7'b0010000;

            default: seg = 7'b1111111;

        endcase
    end

    assign dp = 1'b1;

endmodule
