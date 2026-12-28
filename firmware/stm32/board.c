/* Clocks, pins, buses and the buzzer. */
#include "board.h"

I2C_HandleTypeDef bus_main, bus_touch;
static TIM_HandleTypeDef buzzer;

void board_stop(void)
{
    for(;;) {
        HAL_GPIO_TogglePin(LED_EN);
        HAL_Delay(150);
    }
}

static void check(HAL_StatusTypeDef s)
{
    if(s != HAL_OK) board_stop();
}

/* 160 MHz from the internal oscillator: 4 MHz x 80 / 2. */
static void clocks(void)
{
    RCC_OscInitTypeDef osc = {
        .OscillatorType = RCC_OSCILLATORTYPE_MSI | RCC_OSCILLATORTYPE_HSI,
        .MSIState = RCC_MSI_ON, .MSICalibrationValue = RCC_MSICALIBRATION_DEFAULT, .MSIClockRange = RCC_MSIRANGE_4,
        .HSIState = RCC_HSI_ON, .HSICalibrationValue = RCC_HSICALIBRATION_DEFAULT,
        .PLL = {.PLLState = RCC_PLL_ON, .PLLSource = RCC_PLLSOURCE_MSI, .PLLMBOOST = RCC_PLLMBOOST_DIV1, .PLLM = 1, .PLLN = 80,
                .PLLP = 2, .PLLQ = 2, .PLLR = 2, .PLLRGE = RCC_PLLVCIRANGE_0, .PLLFRACN = 0},
    };
    RCC_ClkInitTypeDef clk = {
        .ClockType = RCC_CLOCKTYPE_HCLK | RCC_CLOCKTYPE_SYSCLK | RCC_CLOCKTYPE_PCLK1 | RCC_CLOCKTYPE_PCLK2 | RCC_CLOCKTYPE_PCLK3,
        .SYSCLKSource = RCC_SYSCLKSOURCE_PLLCLK, .AHBCLKDivider = RCC_SYSCLK_DIV1,
        .APB1CLKDivider = RCC_HCLK_DIV1, .APB2CLKDivider = RCC_HCLK_DIV1, .APB3CLKDivider = RCC_HCLK_DIV1,
    };
    RCC_PeriphCLKInitTypeDef per = {
        .PeriphClockSelection = RCC_PERIPHCLK_I2C1 | RCC_PERIPHCLK_I2C2 | RCC_PERIPHCLK_OSPI,
        .I2c1ClockSelection = RCC_I2C1CLKSOURCE_HSI, .I2c2ClockSelection = RCC_I2C2CLKSOURCE_HSI,
        .OspiClockSelection = RCC_OSPICLKSOURCE_SYSCLK,
    };
    __HAL_RCC_PWR_CLK_ENABLE();
    check(HAL_PWREx_ControlVoltageScaling(PWR_REGULATOR_VOLTAGE_SCALE1));
    check(HAL_RCC_OscConfig(&osc));
    check(HAL_RCC_ClockConfig(&clk, FLASH_LATENCY_4));
    check(HAL_RCCEx_PeriphCLKConfig(&per));
    check(HAL_ICACHE_Enable());
}

static void pin(GPIO_TypeDef *port, uint32_t pins, uint32_t mode, uint32_t pull, uint32_t speed, uint32_t af)
{
    GPIO_InitTypeDef g = {.Pin = pins, .Mode = mode, .Pull = pull, .Speed = speed, .Alternate = af};
    HAL_GPIO_Init(port, &g);
}

static void pins(void)
{
    __HAL_RCC_GPIOA_CLK_ENABLE();
    __HAL_RCC_GPIOB_CLK_ENABLE();
    __HAL_RCC_GPIOH_CLK_ENABLE();

    /* Outputs. All start low: screen supply, amplifier, vibration chip and LED off, screen and touch held in reset. */
    pin(GPIOA, GPIO_PIN_1 | GPIO_PIN_2, GPIO_MODE_OUTPUT_PP, GPIO_NOPULL, GPIO_SPEED_FREQ_LOW, 0);
    pin(GPIOB, GPIO_PIN_2 | GPIO_PIN_9 | GPIO_PIN_15, GPIO_MODE_OUTPUT_PP, GPIO_NOPULL, GPIO_SPEED_FREQ_LOW, 0);
    pin(GPIOH, GPIO_PIN_0 | GPIO_PIN_1, GPIO_MODE_OUTPUT_PP, GPIO_NOPULL, GPIO_SPEED_FREQ_LOW, 0);

    /* Inputs. The buttons connect to 3.3 V when pressed. */
    pin(BTN_1, GPIO_MODE_INPUT, GPIO_PULLDOWN, 0, 0);
    pin(BTN_2, GPIO_MODE_INPUT, GPIO_PULLDOWN, 0, 0);
    pin(PMU_IRQ, GPIO_MODE_INPUT, GPIO_PULLUP, 0, 0);
    pin(SCR_TE, GPIO_MODE_IT_RISING, GPIO_PULLDOWN, 0, 0);
    pin(TP_INT, GPIO_MODE_IT_FALLING, GPIO_PULLUP, 0, 0);
    HAL_NVIC_SetPriority(EXTI12_IRQn, 6, 0);
    HAL_NVIC_EnableIRQ(EXTI12_IRQn);
    HAL_NVIC_SetPriority(EXTI3_IRQn, 6, 0);
    HAL_NVIC_EnableIRQ(EXTI3_IRQn);

    /* Screen bus: PA4 select, PB10 clock, PB1 PB0 PA7 PA6 data 0 to 3 */
    __HAL_RCC_OSPIM_CLK_ENABLE();
    __HAL_RCC_OSPI1_CLK_ENABLE();
    pin(GPIOA, GPIO_PIN_4, GPIO_MODE_AF_PP, GPIO_PULLUP, GPIO_SPEED_FREQ_VERY_HIGH, GPIO_AF3_OCTOSPI1);
    pin(GPIOA, GPIO_PIN_6 | GPIO_PIN_7, GPIO_MODE_AF_PP, GPIO_NOPULL, GPIO_SPEED_FREQ_VERY_HIGH, GPIO_AF10_OCTOSPI1);
    pin(GPIOB, GPIO_PIN_0 | GPIO_PIN_1 | GPIO_PIN_10, GPIO_MODE_AF_PP, GPIO_NOPULL, GPIO_SPEED_FREQ_VERY_HIGH, GPIO_AF10_OCTOSPI1);

    /* I2C. The pull-up resistors are on the board. */
    __HAL_RCC_I2C1_CLK_ENABLE();
    __HAL_RCC_I2C2_CLK_ENABLE();
    pin(GPIOB, GPIO_PIN_6 | GPIO_PIN_7, GPIO_MODE_AF_OD, GPIO_NOPULL, GPIO_SPEED_FREQ_LOW, GPIO_AF4_I2C1);
    pin(GPIOB, GPIO_PIN_13 | GPIO_PIN_14, GPIO_MODE_AF_OD, GPIO_NOPULL, GPIO_SPEED_FREQ_LOW, GPIO_AF4_I2C2);

    /* Buzzer */
    __HAL_RCC_TIM4_CLK_ENABLE();
    pin(GPIOB, GPIO_PIN_8, GPIO_MODE_AF_PP, GPIO_PULLDOWN, GPIO_SPEED_FREQ_LOW, GPIO_AF2_TIM4);
}

static void bus(I2C_HandleTypeDef *h, I2C_TypeDef *i)
{
    h->Instance = i;
    h->Init = (I2C_InitTypeDef){.Timing = 0x10320309, /* 400 kHz from the 16 MHz HSI, from ST's table */
                                .AddressingMode = I2C_ADDRESSINGMODE_7BIT, .DualAddressMode = I2C_DUALADDRESS_DISABLE,
                                .GeneralCallMode = I2C_GENERALCALL_DISABLE, .NoStretchMode = I2C_NOSTRETCH_DISABLE};
    check(HAL_I2C_Init(h));
}

bool bus_read(I2C_HandleTypeDef *b, uint8_t address, uint8_t reg, uint8_t *data, int count)
{
    return HAL_I2C_Mem_Read(b, address << 1, reg, 1, data, count, 10) == HAL_OK;
}

bool bus_write(I2C_HandleTypeDef *b, uint8_t address, uint8_t reg, uint8_t value)
{
    return HAL_I2C_Mem_Write(b, address << 1, reg, 1, &value, 1, 10) == HAL_OK;
}

void board_buzzer(bool on)
{
    static bool playing;
    if(on == playing) return;
    playing = on;
    if(on) HAL_TIM_PWM_Start(&buzzer, TIM_CHANNEL_3);
    else HAL_TIM_PWM_Stop(&buzzer, TIM_CHANNEL_3);
}

void board_init(void)
{
    HAL_Init();
    clocks();
    pins();
    bus(&bus_main, I2C1);
    bus(&bus_touch, I2C2);

    /* 2.7 kHz: 160 MHz / 160 = 1 MHz, then / 370 */
    buzzer.Instance = TIM4;
    buzzer.Init = (TIM_Base_InitTypeDef){.Prescaler = 159, .CounterMode = TIM_COUNTERMODE_UP, .Period = 369};
    check(HAL_TIM_PWM_Init(&buzzer));
    TIM_OC_InitTypeDef c = {.OCMode = TIM_OCMODE_PWM1, .Pulse = 185, .OCPolarity = TIM_OCPOLARITY_HIGH};
    check(HAL_TIM_PWM_ConfigChannel(&buzzer, &c, TIM_CHANNEL_3));
}

void SysTick_Handler(void) { HAL_IncTick(); }
void EXTI3_IRQHandler(void) { HAL_GPIO_EXTI_IRQHandler(GPIO_PIN_3); }
void EXTI12_IRQHandler(void) { HAL_GPIO_EXTI_IRQHandler(GPIO_PIN_12); }
void HardFault_Handler(void) { for(;;) {} }
