/* What the cube is doing. The screens in ui/ read this and call the functions below. */
#ifndef APP_H
#define APP_H

#include "cube.h"

typedef enum { FACE_UPRIGHT, FACE_LEFT, FACE_RIGHT, FACE_UP, FACE_DOWN, FACE_UNKNOWN } face_t;
typedef enum { TIMER_READY, TIMER_RUNNING, TIMER_PAUSED, TIMER_FINISHED } timer_state_t;

typedef struct {
    cube_inputs_t in;
    cube_parts_t parts;
    cube_time_t now;
    face_t face;                        /* settled position, ignoring in-between angles */
    bool asleep;

    uint8_t brightness;                 /* percent */
    bool sound, vibration, clock_24h;

    timer_state_t timer;
    uint32_t timer_length;              /* ms */
    uint32_t timer_left;                /* ms */
} app_t;

extern app_t app;

void app_init(const cube_parts_t *parts);
void app_step(void);                    /* call every 10 to 20 ms */

void app_set_brightness(int percent);
void app_timer_set(int minutes);
void app_timer_toggle(void);
void app_timer_reset(void);
void app_alarm_stop(void);
void app_click(void);                   /* short buzz under the finger */

#endif
