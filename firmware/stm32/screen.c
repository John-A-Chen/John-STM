/* 2.16 inch AMOLED with a CO5300 driver chip, on four data lines (QSPI).
 *
 * The seller's sheet says "TBD" for the start-up sequence. This one follows the open Arduino_GFX driver
 * for the same chip, so check it against the seller's sequence before trusting it. */
#include "board.h"
#include "../app/cube.h"
#include "lvgl.h"

#define SEND_COMMAND 0x02               /* command and data on one line */
#define SEND_PIXELS 0x32                /* command on one line, pixels on four */

enum {
    SLEEP_IN = 0x10, SLEEP_OUT = 0x11, DISPLAY_OFF = 0x28, DISPLAY_ON = 0x29, COLUMNS = 0x2A, ROWS = 0x2B, WRITE_PIXELS = 0x2C,
    TEARING_ON = 0x35, PIXEL_FORMAT = 0x3A, BRIGHTNESS = 0x51, BRIGHTNESS_CONTROL = 0x53, HIGH_BRIGHTNESS = 0x63, SPI_MODE = 0xC4, PAGE = 0xFE,
};

static OSPI_HandleTypeDef ospi;
static DMA_HandleTypeDef dma;
static volatile bool sending, refreshed;
static uint32_t last_sent;

static void start(uint8_t how, uint8_t command, int count)
{
    OSPI_RegularCmdTypeDef c = {
        .OperationType = HAL_OSPI_OPTYPE_COMMON_CFG, .FlashId = HAL_OSPI_FLASH_ID_1,
        .Instruction = how, .InstructionMode = HAL_OSPI_INSTRUCTION_1_LINE, .InstructionSize = HAL_OSPI_INSTRUCTION_8_BITS,
        .Address = (uint32_t)command << 8, .AddressMode = HAL_OSPI_ADDRESS_1_LINE, .AddressSize = HAL_OSPI_ADDRESS_24_BITS,
        .DataMode = count == 0 ? HAL_OSPI_DATA_NONE : how == SEND_PIXELS ? HAL_OSPI_DATA_4_LINES : HAL_OSPI_DATA_1_LINE,
        .NbData = count, .DQSMode = HAL_OSPI_DQS_DISABLE, .SIOOMode = HAL_OSPI_SIOO_INST_EVERY_CMD,
    };
    if(HAL_OSPI_Command(&ospi, &c, 100) != HAL_OK) board_stop();
}

static void send(uint8_t command, const uint8_t *data, int count)
{
    while(sending) __WFI();
    start(SEND_COMMAND, command, count);
    if(count && HAL_OSPI_Transmit(&ospi, (uint8_t *)data, 100) != HAL_OK) board_stop();
}

static void send1(uint8_t command, uint8_t value) { send(command, &value, 1); }

static void window(uint8_t command, int from, int to)
{
    uint8_t d[] = {from >> 8, from, to >> 8, to};
    send(command, d, 4);
}

void screen_init(void)
{
    __HAL_RCC_GPDMA1_CLK_ENABLE();
    dma.Instance = GPDMA1_Channel0;
    dma.Init = (DMA_InitTypeDef){
        .Request = GPDMA1_REQUEST_OCTOSPI1, .BlkHWRequest = DMA_BREQ_SINGLE_BURST, .Direction = DMA_MEMORY_TO_PERIPH,
        .SrcInc = DMA_SINC_INCREMENTED, .DestInc = DMA_DINC_FIXED,
        .SrcDataWidth = DMA_SRC_DATAWIDTH_WORD, .DestDataWidth = DMA_DEST_DATAWIDTH_WORD,
        .Priority = DMA_LOW_PRIORITY_HIGH_WEIGHT, .SrcBurstLength = 4, .DestBurstLength = 4,
        .TransferAllocatedPort = DMA_SRC_ALLOCATED_PORT1 | DMA_DEST_ALLOCATED_PORT0,
        .TransferEventMode = DMA_TCEM_BLOCK_TRANSFER, .Mode = DMA_NORMAL,
    };
    if(HAL_DMA_Init(&dma) != HAL_OK) board_stop();
    HAL_DMA_ConfigChannelAttributes(&dma, DMA_CHANNEL_NPRIV);
    __HAL_LINKDMA(&ospi, hdma, dma);
    HAL_NVIC_SetPriority(GPDMA1_Channel0_IRQn, 5, 0);
    HAL_NVIC_EnableIRQ(GPDMA1_Channel0_IRQn);
    HAL_NVIC_SetPriority(OCTOSPI1_IRQn, 5, 0);
    HAL_NVIC_EnableIRQ(OCTOSPI1_IRQn);

    ospi.Instance = OCTOSPI1;
    ospi.Init = (OSPI_InitTypeDef){
        .FifoThreshold = 16, .DualQuad = HAL_OSPI_DUALQUAD_DISABLE, .MemoryType = HAL_OSPI_MEMTYPE_MICRON, .DeviceSize = 32,
        .ChipSelectHighTime = 2, .FreeRunningClock = HAL_OSPI_FREERUNCLK_DISABLE, .ClockMode = HAL_OSPI_CLOCK_MODE_0,
        .WrapSize = HAL_OSPI_WRAP_NOT_SUPPORTED, .ClockPrescaler = 4, /* 40 MHz. Try faster once the real screen works. */
        .SampleShifting = HAL_OSPI_SAMPLE_SHIFTING_NONE, .DelayHoldQuarterCycle = HAL_OSPI_DHQC_DISABLE,
        .DelayBlockBypass = HAL_OSPI_DELAY_BLOCK_BYPASSED,
    };
    if(HAL_OSPI_Init(&ospi) != HAL_OK) board_stop();

    /* Supply first, then let go of reset. */
    HAL_GPIO_WritePin(SCR_PWR_EN, GPIO_PIN_SET);
    HAL_Delay(5);
    HAL_GPIO_WritePin(VCI_EN, GPIO_PIN_SET);
    HAL_Delay(10);
    HAL_GPIO_WritePin(SCR_RST, GPIO_PIN_SET);
    HAL_Delay(120);

    send(SLEEP_OUT, NULL, 0);
    HAL_Delay(120);
    send1(PAGE, 0x00);
    send1(SPI_MODE, 0x80);
    send1(PIXEL_FORMAT, 0x55);          /* 16 bits per pixel */
    send1(TEARING_ON, 0x00);
    send1(BRIGHTNESS_CONTROL, 0x20);
    send1(HIGH_BRIGHTNESS, 0xFF);
    send1(BRIGHTNESS, 0x00);
}

/* A new frame starts when the screen has been left alone for a while. Waiting for the screen's own
 * refresh signal then stops the picture tearing. The processor sleeps while it waits. */
static void wait_for_refresh(void)
{
    uint32_t t = HAL_GetTick();
    if(t - last_sent < 4) return;
    refreshed = false;
    while(!refreshed && HAL_GetTick() - t < 20) __WFI();
}

void HAL_GPIO_EXTI_Rising_Callback(uint16_t pin)
{
    if(pin == GPIO_PIN_3) refreshed = true;
}

void cube_draw(int x, int y, int w, int h, uint16_t *pixels)
{
    while(sending) __WFI();
    lv_draw_sw_rgb565_swap(pixels, w * h);      /* the screen wants the high byte first */
    wait_for_refresh();
    window(COLUMNS, x, x + w - 1);
    window(ROWS, y, y + h - 1);
    start(SEND_PIXELS, WRITE_PIXELS, w * h * 2);
    sending = true;
    if(HAL_OSPI_Transmit_DMA(&ospi, (uint8_t *)pixels) != HAL_OK) board_stop();
}

void HAL_OSPI_TxCpltCallback(OSPI_HandleTypeDef *h)
{
    (void)h;
    sending = false;
    last_sent = HAL_GetTick();
    display_done();
}

void HAL_OSPI_ErrorCallback(OSPI_HandleTypeDef *h)
{
    (void)h;
    board_stop();
}

void GPDMA1_Channel0_IRQHandler(void) { HAL_DMA_IRQHandler(&dma); }
void OCTOSPI1_IRQHandler(void) { HAL_OSPI_IRQHandler(&ospi); }

void cube_set_brightness(uint8_t percent)
{
    send1(BRIGHTNESS, percent * 255 / 100);
}

void cube_screen_power(bool on)
{
    static bool lit, first = true;
    if(on == lit) return;
    lit = on;
    if(on) {
        if(!first) {
            send(SLEEP_OUT, NULL, 0);
            HAL_Delay(120);
        }
        first = false;
        send(DISPLAY_ON, NULL, 0);
    }
    else {
        send(DISPLAY_OFF, NULL, 0);
        send(SLEEP_IN, NULL, 0);
        HAL_Delay(5);
    }
}
