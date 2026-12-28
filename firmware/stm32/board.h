/* Pins and buses of board 3. Names match the nets in Altium. */
#ifndef BOARD_H
#define BOARD_H

#include "../app/cube.h"
#include "stm32u5xx_hal.h"
#include <stdbool.h>

#define TP_RST GPIOA, GPIO_PIN_1
#define SCR_RST GPIOA, GPIO_PIN_2
#define SCR_TE GPIOA, GPIO_PIN_3
#define BTN_1 GPIOA, GPIO_PIN_8
#define BTN_2 GPIOA, GPIO_PIN_9
#define PMU_IRQ GPIOA, GPIO_PIN_10
#define SPK_EN GPIOB, GPIO_PIN_2
#define TP_INT GPIOB, GPIO_PIN_12
#define LED_EN GPIOB, GPIO_PIN_15
#define HAPTIC_EN GPIOB, GPIO_PIN_9
#define VCI_EN GPIOH, GPIO_PIN_0
#define SCR_PWR_EN GPIOH, GPIO_PIN_1

extern I2C_HandleTypeDef bus_main;      /* charger, motion sensor, vibration chip and clock */
extern I2C_HandleTypeDef bus_touch;     /* touch chip, alone because it shares address 0x5A with the vibration chip */

void board_init(void);
void board_buzzer(bool on);
void board_stop(void);                  /* something is badly wrong: blink the LED */

bool bus_read(I2C_HandleTypeDef *bus, uint8_t address, uint8_t reg, uint8_t *data, int count);
bool bus_write(I2C_HandleTypeDef *bus, uint8_t address, uint8_t reg, uint8_t value);

/* screen.c */
void screen_init(void);

/* touch.c */
bool touch_init(void);

/* sensors.c */
bool charger_init(void);
void charger_read(uint8_t *percent, uint16_t *mv, bool *external, bool *charging);
bool charger_button(void);              /* true once after a short press of the power button */
void charger_power_off(void);
bool motion_init(void);
bool motion_read(int16_t *x, int16_t *y, int16_t *z);
bool vibration_init(void);
void vibration_play(uint8_t effect);
bool clock_init(void);
bool clock_read(cube_time_t *t);        /* false if the clock has lost its power since it was last set */
void clock_write(const cube_time_t *t);

#endif
