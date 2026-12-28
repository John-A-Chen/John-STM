/* CST9220 touch chip. The protocol follows the open SensorLib driver. */
#include "board.h"
#include "../app/cube.h"

#define ADDRESS (0x5A << 1)
#define ACK 0xAB
#define PRESSED 0x06

static volatile bool ready;

void HAL_GPIO_EXTI_Falling_Callback(uint16_t pin)
{
    if(pin == GPIO_PIN_12) ready = true;
}

bool touch_init(void)
{
    uint8_t info[4], none = 0;
    HAL_GPIO_WritePin(TP_RST, GPIO_PIN_RESET);
    HAL_Delay(10);
    HAL_GPIO_WritePin(TP_RST, GPIO_PIN_SET);
    HAL_Delay(60);
    HAL_I2C_Mem_Write(&bus_touch, ADDRESS, 0xD101, 2, &none, 0, 10);   /* information mode */
    HAL_Delay(10);
    if(HAL_I2C_Mem_Read(&bus_touch, ADDRESS, 0xD204, 2, info, 4, 10) != HAL_OK) return false;
    HAL_I2C_Mem_Write(&bus_touch, ADDRESS, 0xD109, 2, &none, 0, 10);   /* back to normal */
    return info[2] == 0x20 && info[3] == 0x92;
}

bool cube_touch(int *x, int *y)
{
    static bool down;
    static uint32_t last;
    static int last_x, last_y;
    uint8_t d[10], ack = ACK;

    if(ready) {
        ready = false;
        last = HAL_GetTick();
        if(HAL_I2C_Mem_Read(&bus_touch, ADDRESS, 0xD000, 2, d, sizeof d, 10) == HAL_OK) {
            HAL_I2C_Mem_Write(&bus_touch, ADDRESS, 0xD000, 2, &ack, 1, 10);
            down = d[6] == ACK && (d[5] & 0x7F) && (d[0] & 0x0F) == PRESSED;
            if(down) {
                last_x = d[1] << 4 | d[3] >> 4;
                last_y = d[2] << 4 | (d[3] & 0x0F);
            }
        }
    }
    else if(down && HAL_GetTick() - last > 100) down = false;   /* it reports about 100 times a second while touched */
    *x = last_x;
    *y = last_y;
    return down;
}
