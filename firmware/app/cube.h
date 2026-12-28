/* What the app needs from the hardware.
 * stm32/ provides these functions on the real board, sim/ provides them on a PC. */
#ifndef CUBE_H
#define CUBE_H

#include <stdbool.h>
#include <stdint.h>

#define CUBE_SCREEN 480                 /* pixels, square */

typedef struct {
    int16_t ax, ay, az;                 /* gravity in mg: +x right, +y up, +z out of the screen */
    bool button_a, button_b;            /* true while held */
    bool power_pressed;                 /* true once for each short press */
    bool external_power;                /* on the dock or USB */
    bool charging;
    uint8_t battery_percent;
    uint16_t battery_mv;
} cube_inputs_t;

typedef struct {
    bool touch, motion, battery, vibration, clock;
} cube_parts_t;                         /* true if the part answered at start-up */

typedef struct {
    uint16_t year;
    uint8_t month, day, hour, minute, second;
} cube_time_t;

typedef enum { VIBRATE_CLICK, VIBRATE_DOUBLE, VIBRATE_ALARM } cube_vibration_t;

uint32_t cube_millis(void);
void cube_read_inputs(cube_inputs_t *in);
void cube_get_time(cube_time_t *t);
void cube_set_time(const cube_time_t *t);
void cube_set_brightness(uint8_t percent);
void cube_screen_power(bool on);
void cube_vibrate(cube_vibration_t effect);
void cube_buzzer(bool on);
void cube_power_off(void);

/* Copies pixels (RGB565) to the screen, then calls display_done() when the buffer is free. */
void cube_draw(int x, int y, int w, int h, uint16_t *pixels);
void display_done(void);

/* Returns true while a finger is down. Coordinates are the screen's own, before any turning. */
bool cube_touch(int *x, int *y);

#endif
