
`timescale 1ns / 1ps

module tb_bms_fpga_demo;

    logic clk;
    logic sw_pause;

    wire [7:0] led;
    wire [6:0] seg;
    wire [3:0] an;
    wire dp;

    // Use a small clock parameter for fast simulation
    bms_fpga_demo #(
        .CLK_HZ(10)
    ) DUT (
        .clk(clk),
        .sw_pause(sw_pause),
        .led(led),
        .seg(seg),
        .an(an),
        .dp(dp)
    );

    // 10 ns clock period
    initial begin
        clk = 0;
        forever #5 clk = ~clk;
    end

    // Simulation
    integer s;
    integer p;

    initial begin

        sw_pause = 0;

        $display("================================");
        $display(" BMS FPGA DEMO TESTBENCH");
        $display("================================");

        // Allow internal reset to complete
        repeat (3) @(posedge clk);
        #1;

        // Test all six scenarios
        for (s = 0; s < 6; s = s + 1) begin

            // Test all nine display pages
            for (p = 0; p < 9; p = p + 1) begin

                // Wait for one display page
                repeat (10) @(posedge clk);
                #1;

                $display(
                    "Scenario=%0d Page=%0d Value=%0d LEDs=%b",
                    DUT.scenario_index,
                    DUT.page_index,
                    DUT.display_value,
                    led
                );

            end
        end

        // Test pause
        $display("Testing pause...");

        sw_pause = 1;
        repeat (20) @(posedge clk);

        $display(
            "Paused Scenario=%0d Page=%0d",
            DUT.scenario_index,
            DUT.page_index
        );

        // Resume
        sw_pause = 0;
        repeat (20) @(posedge clk);

        $display("Pause/resume test completed.");

        $display("BMS DEMO SIMULATION COMPLETED");

        $finish;

    end

endmodule
