#include <zephyr/kernel.h>
#include <zephyr/device.h>
#include <zephyr/drivers/gpio.h>
#include <zephyr/drivers/spi.h>
#include <zephyr/drivers/uart.h>
#include <zephyr/sys/printk.h>

#include <stdio.h>
#include <string.h>
#include <stdlib.h>

#define FPGA_CS_PIN 1

static const struct device *spi_dev =
    DEVICE_DT_GET(DT_NODELABEL(spi0));

static const struct device *gpio_dev =
    DEVICE_DT_GET(DT_NODELABEL(gpio0));

static const struct device *uart_dev =
    DEVICE_DT_GET(DT_CHOSEN(zephyr_console));

static struct spi_config spi_cfg = {
    .frequency = 100000,
    .operation = SPI_OP_MODE_MASTER |
                 SPI_TRANSFER_MSB |
                 SPI_WORD_SET(8),
    .slave = 0,
    .cs = NULL
};

static int fpga_transfer(uint8_t tx, uint8_t *rx)
{
    struct spi_buf tx_buf = {
        .buf = &tx,
        .len = 1
    };

    uint8_t received = 0;

    struct spi_buf rx_buf = {
        .buf = &received,
        .len = 1
    };

    struct spi_buf_set tx_set = {
        .buffers = &tx_buf,
        .count = 1
    };

    struct spi_buf_set rx_set = {
        .buffers = &rx_buf,
        .count = 1
    };

    gpio_pin_set(gpio_dev, FPGA_CS_PIN, 0);
    int ret = spi_transceive(spi_dev, &spi_cfg,
                             &tx_set, &rx_set);
    gpio_pin_set(gpio_dev, FPGA_CS_PIN, 1);

    if (ret == 0 && rx != NULL)
        *rx = received;

    return ret;
}

static void command_write(unsigned int value)
{
    fpga_transfer(0x01, NULL);
    fpga_transfer((uint8_t)value, NULL);

    printk("WRITE sent: 0x%02X\n", value & 0xff);
}

static void command_read(void)
{
    uint8_t data = 0;

    // Request an asynchronous FIFO read.
    fpga_transfer(0x02, NULL);

    // Allow the request to cross into the FPGA clock domain.
    k_sleep(K_MSEC(10));

    // The next SPI transaction reads the returned byte.
    fpga_transfer(0x00, &data);

    printk("READ DATA: 0x%02X\n", data);
}

static void command_status(void)
{
    uint8_t status = 0;

    fpga_transfer(0x03, NULL);
    fpga_transfer(0x00, &status);

    printk("FIFO STATUS\n");
    printk("FULL  : %u\n", (status >> 1) & 1);
    printk("EMPTY : %u\n", status & 1);
    printk("Occupancy: not yet exposed by FPGA status register\n");
}

static void print_help(void)
{
    printk("\nShrike Lite Async FIFO Console\n");
    printk("  WRITE XX  - Write hexadecimal byte\n");
    printk("  READ      - Read one FIFO byte\n");
    printk("  STATUS    - Show FULL and EMPTY\n");
    printk("  HELP      - Show commands\n\n");
}

static void process_line(char *line)
{
    unsigned int value;

    if (strncmp(line, "WRITE ", 6) == 0) {
        char *endptr;
        value = strtoul(line + 6, &endptr, 16);

        if (endptr == line + 6 || value > 255) {
            printk("Usage: WRITE 55  (hexadecimal byte)\n");
            return;
        }

        command_write(value);
    } else if (strcmp(line, "READ") == 0) {
        command_read();
    } else if (strcmp(line, "STATUS") == 0) {
        command_status();
    } else if (strcmp(line, "HELP") == 0) {
        print_help();
    } else if (line[0] != '\0') {
        printk("Unknown command. Type HELP.\n");
    }
}

int main(void)
{
    char line[64];
    size_t pos = 0;
    unsigned char ch;

    if (!device_is_ready(spi_dev) ||
        !device_is_ready(gpio_dev) ||
        !device_is_ready(uart_dev)) {
        printk("ERROR: SPI, GPIO or UART device not ready.\n");
        return 0;
    }

    gpio_pin_configure(gpio_dev, FPGA_CS_PIN, GPIO_OUTPUT_HIGH);

    printk("\nShrike Lite FPGA FIFO console ready.\n");
    print_help();

    while (1) {
        if (uart_poll_in(uart_dev, &ch) == 0) {
            if (ch == '\r' || ch == '\n') {
                if (pos > 0) {
                    line[pos] = '\0';
                    process_line(line);
                    pos = 0;
                }
            } else if ((ch == 8 || ch == 127) && pos > 0) {
                pos--;
            } else if (pos < sizeof(line) - 1) {
                line[pos++] = (char)ch;
            }
        } else {
            k_sleep(K_MSEC(2));
        }
    }

    return 0;
}
