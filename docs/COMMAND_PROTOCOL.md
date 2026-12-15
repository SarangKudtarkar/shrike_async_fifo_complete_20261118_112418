# SPI Command Protocol

Mode 0, MSB first. One byte per CS-low transaction.

| Command | Following transaction | Action |
|---|---|---|
| 0x01 | Data byte | Write one byte |
| 0x02 | Dummy byte after CDC wait | Read one byte |
| 0x03 | Dummy byte | Return FULL/EMPTY |

Status byte:
- bit 1: FULL
- bit 0: EMPTY

The FIFO write side runs in the SPI SCLK domain.
The FIFO read side runs in the FPGA oscillator domain.
The read request and response use a toggle-based handshake.

The protocol and CDC must be verified in simulation and on hardware
before relying on it for data integrity.
