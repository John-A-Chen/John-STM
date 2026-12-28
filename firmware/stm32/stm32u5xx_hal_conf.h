/* Which parts of ST's library this program uses. */
#ifndef STM32U5xx_HAL_CONF_H
#define STM32U5xx_HAL_CONF_H

#define HAL_MODULE_ENABLED
#define HAL_CORTEX_MODULE_ENABLED
#define HAL_DMA_MODULE_ENABLED
#define HAL_EXTI_MODULE_ENABLED
#define HAL_FLASH_MODULE_ENABLED
#define HAL_GPIO_MODULE_ENABLED
#define HAL_I2C_MODULE_ENABLED
#define HAL_ICACHE_MODULE_ENABLED
#define HAL_OSPI_MODULE_ENABLED
#define HAL_PWR_MODULE_ENABLED
#define HAL_RCC_MODULE_ENABLED
#define HAL_TIM_MODULE_ENABLED

/* Clock speeds. The board has no crystals, so HSE and LSE are never started. */
#define MSI_VALUE 4000000UL
#define HSI_VALUE 16000000UL
#define HSI48_VALUE 48000000UL
#define HSE_VALUE 16000000UL
#define HSE_STARTUP_TIMEOUT 100UL
#define LSI_VALUE 32000UL
#define LSE_VALUE 32768UL
#define LSE_STARTUP_TIMEOUT 5000UL
#define EXTERNAL_SAI1_CLOCK_VALUE 48000UL

#define VDD_VALUE 3300UL
#define TICK_INT_PRIORITY 15UL
#define USE_RTOS 0U
#define PREFETCH_ENABLE 1U

#include "stm32u5xx_hal_rcc.h"
#include "stm32u5xx_hal_gpio.h"
#include "stm32u5xx_hal_icache.h"
#include "stm32u5xx_hal_dma.h"
#include "stm32u5xx_hal_cortex.h"
#include "stm32u5xx_hal_exti.h"
#include "stm32u5xx_hal_flash.h"
#include "stm32u5xx_hal_i2c.h"
#include "stm32u5xx_hal_ospi.h"
#include "stm32u5xx_hal_pwr.h"
#include "stm32u5xx_hal_tim.h"

#define assert_param(expr) ((void)0U)

#endif
