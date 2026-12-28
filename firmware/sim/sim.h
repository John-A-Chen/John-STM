/* The simulated cube. The window changes the inputs, a backend fills in the outputs. */
#ifndef SIM_H
#define SIM_H

#include "../app/app.h"

typedef struct {
    /* what you do to the cube */
    face_t face;
    bool button_a, button_b, docked, touching;
    uint8_t power_presses;              /* counts up, so none are missed */
    int touch_x, touch_y;               /* the panel's own coordinates */
    int battery;
    cube_parts_t parts;                 /* false = leave that part off the board */

    /* what the cube does */
    uint16_t panel[CUBE_SCREEN * CUBE_SCREEN];
    bool panel_changed, screen_on, buzzer;
    int brightness, vibrations;
    bool connected;
} sim_t;

extern sim_t sim;

uint32_t sim_millis(void);
void sim_gravity(int16_t *x, int16_t *y, int16_t *z);
uint16_t sim_battery_mv(void);

/* Quick simulator: the app runs inside this program. */
void local_start(void);
void local_step(void);

/* The STM32 program running in Renode, reached over a local connection. */
void renode_start(const char *root);
void renode_step(void);
void renode_restart(void);

void view_create(const char *title, bool firmware);
void view_step(void);
void view_restart(void);                /* asks main.c to start the cube again */

#endif
