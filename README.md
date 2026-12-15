# Shrike Lite Asynchronous FIFO Project

Board:
- Vicharak Shrike Lite
- RP2040 MCU
- Renesas SLG47910 ForgeFPGA

FIFO:
- 8-bit data
- 8 entries
- Gray-coded read/write pointers
- Two-stage pointer synchronizers

## Directory layout

rtl/       FPGA Verilog
tb/        Simulation testbench
fpga/      Place Go Configure project exports here
zephyr/    RP2040 Zephyr application
docs/      Protocol and bring-up notes
backup_existing/  Previous project copy, if found

## SPI wiring

RP2040 GPIO2 -> FPGA GPIO3 : SCLK
RP2040 GPIO1 -> FPGA GPIO4 : SS
RP2040 GPIO3 -> FPGA GPIO5 : MOSI
RP2040 GPIO0 -> FPGA GPIO6 : MISO

Check the actual Go Configure I/O Planner pad and output-enable
assignments. MISO data and MISO output-enable must control the
same physical FPGA GPIO pad.

## SPI protocol

SPI Mode 0, MSB first.

Each byte is transferred in its own chip-select transaction.

WRITE:
  Transaction 1: 0x01
  Transaction 2: data byte

READ:
  Transaction 1: 0x02 (request FIFO read)
  Wait for CDC handshake
  Transaction 2: 0x00 (receive data byte)

STATUS:
  Transaction 1: 0x03
  Transaction 2: 0x00 (receive status byte)

Status response:
  bit 1 = FULL
  bit 0 = EMPTY

## FPGA build

1. Open Go Configure Software Hub.
2. Select SLG47910 (BB).
3. Add rtl/main.v, rtl/spi_slave.v, rtl/async_fifo.v.
4. Set main as top module.
5. Map the top-level signals in I/O Planner.
6. Check oscillator, LED, MISO data and MISO output-enable mapping.
7. Run Lint, Synthesis and PNR.
8. Generate the MCU bitstream.
9. Initially flash using the known Shrike MicroPython method.

Do not assume a successful LED heartbeat proves SPI or FIFO correctness.

## Zephyr build

From the zephyr directory, use the board target supported by your
installed Zephyr tree. Check the exact board target with:

  west boards | grep -i shrike

Example build command (verify the board target first):

  west build -b vicharak_shrike_lite .

The SPI0 pinctrl configuration in the overlay may need to be adapted
to the installed Shrike Lite board DTS.

## PuTTY

Connect to the Zephyr USB serial console using the correct COM port.
Start with 115200 baud, 8 data bits, no parity, 1 stop bit.

Commands:

  HELP
  WRITE 55
  WRITE AA
  STATUS
  READ

## Important implementation status

This is a source-code starting workspace, not a certified bitstream.

Before hardware use:
- Simulate the FIFO and SPI bridge.
- Check reset release and CDC behavior.
- Confirm FPGA I/O assignments and output enables.
- Confirm RP2040 SPI0 pinctrl and GPIO chip-select setup.
- Verify the first-bit MISO timing with a logic analyzer or scope.
- Verify FIFO full/empty behavior at independent clock rates.

The current status response exposes FULL and EMPTY. Occupancy is
not yet exported by the SPI status register.

The FPGA bitstream loader is not included in the Zephyr application.
Keep using the known vendor flashing workflow until the board-specific
configuration sequence has been ported and tested in Zephyr.
