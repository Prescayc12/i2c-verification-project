\# I2C Slave Verification Project



Comprehensive verification IP for an I2C slave device with memory-mapped protocol support, developed as part of ECE 745 (Advanced Digital Design Verification) at NC State University.



\## Project Overview



This project implements a fully functional I2C slave verification component that interfaces with an I2C multi-bus controller DUT. The slave supports memory-mapped read/write operations following the standard I2C memory device protocol.



\## Key Features



\- \*\*Full I2C Protocol Support\*\*: Start/Stop conditions, repeated start, ACK/NAK handling

\- \*\*Memory-Mapped Architecture\*\*: 256-byte addressable memory array

\- \*\*Real-time Monitoring\*\*: Bit-level transaction visibility for debugging

\- \*\*Dual Operating Modes\*\*: Simple slave and memory device protocols

\- \*\*Comprehensive FSM\*\*: 7-state finite state machine handling all I2C phases



\## Implementation Highlights



\### FSM States

\- `IDLE`: Wait for Start condition

\- `SLAVE\_ADDR\_CAPTURE`: Capture 7-bit device address + R/W bit

\- `MEMORY\_ADDR\_CAPTURE`: Capture internal memory address

\- `RECEIVE\_DATA`: Receive and store data bytes

\- `SEND\_DATA`: Transmit data bytes from memory

\- `SEND\_ACK`: Drive ACK/NAK based on transaction state

\- `RECEIVE\_ACK`: Monitor master's ACK/NAK response



\### Technical Challenges Solved



1\. \*\*Tri-state Bus Management\*\*: Proper handling of bidirectional SDA line with multiple drivers

2\. \*\*Timing Synchronization\*\*: Edge-triggered design for reliable SCL/SDA sampling

3\. \*\*Protocol Discovery\*\*: Reverse-engineering DUT expectations through waveform analysis

4\. \*\*Signal Inversion\*\*: Debugging and resolving unexpected bus behavior



\## Project Structure

```

i2c-verification-project/

├── project\_benches/proj\_1/    # Main verification environment

│   ├── testbench/              # Top-level testbench

│   │   └── top.sv

│   ├── rtl/                    # DUT (provided)

│   └── sim/                    # Simulation directory

└── verification\_ip/

&nbsp;   └── interface\_packages/

&nbsp;       ├── i2c\_pkg/            # I2C slave interface

&nbsp;       │   └── src/i2c\_if.sv

&nbsp;       └── wb\_pkg/             # Wishbone interface

&nbsp;           └── src/wb\_if.sv

```



\## Usage



\### Prerequisites

\- QuestaSim/ModelSim

\- SystemVerilog support



\### Running Simulations

```bash

cd project\_benches/proj\_1/sim

make       # Compile and run

make debug # Open GUI with waveforms

```



\### Key Test Scenarios



1\. \*\*Write Operation\*\*: Master writes data to slave memory

2\. \*\*Read Operation\*\*: Master reads data from specified memory address

3\. \*\*Repeated Start\*\*: Back-to-back transactions without Stop condition

4\. \*\*ACK/NAK Testing\*\*: Verification of handshake signals



\## Development Process



This project involved:

\- Implementing a complex FSM with careful state transition logic

\- Debugging timing issues through waveform analysis

\- Iterative refinement based on DUT behavior

\- Real-time monitoring system for transaction visibility



\## Attribution



\- \*\*DUT (I2C Multi-Bus Controller)\*\*: Provided by course instructor

\- \*\*Verification IP \& Testbench\*\*: Implemented by Preston Caycock

\- \*\*Course\*\*: ECE 745, NC State University, Spring 2026



\## Academic Integrity Notice



This repository is shared for \*\*portfolio and educational demonstration purposes only\*\*.



\*\*DO NOT:\*\*

\- Copy this code for coursework submissions

\- Use for academic assignments at any institution

\- Submit any portion as your own work



Students should complete their own original implementations.



\## License



See DISCLAIMER.md for usage restrictions.



\## Contact



Preston C Aycock - PCAycock@ncsu.edu

