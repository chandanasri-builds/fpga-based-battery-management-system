# FPGA-Based Battery Management System (BMS)

An FPGA-based digital Battery Management System prototype developed using **SystemVerilog**, **Xilinx Vivado**, and the **Digilent Basys 3 FPGA board**.

## Project Overview

This project implements a modular digital BMS architecture for monitoring four simulated battery cells, detecting abnormal operating conditions, making cell-balancing decisions, and controlling charge/discharge permissions.

Battery voltage, temperature, and current values are internally generated in RTL to demonstrate and verify the BMS functionality on the FPGA.

## Key Features

- Four-cell voltage monitoring
- Overvoltage (OV) detection
- Undervoltage (UV) detection
- Overtemperature (OT) detection
- Overcurrent (OC) detection
- Cell-balancing decision logic
- FSM-based BMS control
- Charge and discharge permission logic
- LED-based status indication
- Four-digit seven-segment display
- Automatic operating-scenario demonstration

## Hardware and Tools

| Component | Platform |
|---|---|
| FPGA Board | Digilent Basys 3 |
| FPGA Device | Xilinx Artix-7 |
| HDL | SystemVerilog |
| Design Tool | Xilinx Vivado 2026.1 |
| Simulation | Vivado XSim |

## Project Files

- `bms_fpga_top.sv` – FPGA top-level integration and display/LED interface
- `bms_top.sv` – BMS monitoring, fault detection, balancing, FSM and protection logic
- `tb_bms_fpga.sv` – FPGA top-level testbench
- `tb_bms_top.sv` – BMS core testbench
- `bms_project.xdc` – Basys 3 pin constraints

## Operating Scenarios

1. Normal operation
2. Overvoltage condition
3. Undervoltage condition
4. Overtemperature condition
5. Overcurrent condition
6. Cell-balancing condition

## FPGA Demonstration

The Basys 3 board uses its LEDs to indicate BMS status and fault conditions. Its four-digit seven-segment display shows cell voltage, cell temperature, and current values.

The demonstration uses internally generated test values. It does not use a physical battery pack or external voltage, temperature, or current sensors.

## Repository Images

FPGA board photographs, Vivado design screenshots, and simulation results are available in the [`images`](images/) folder.

## Future Enhancements

- Interface external voltage and temperature sensors
- Integrate ADC or battery-monitoring IC interfaces
- Test with a safe low-voltage battery setup
- Extend the design with communication interfaces and additional protection features

## Acknowledgment

Developed as a collaborative academic project as part of the B.Tech Electronics and Communication Engineering program.

## Author

**Chandana Sri Sunkara**

GitHub: [chandanasri-builds](https://github.com/chandanasri-builds)
