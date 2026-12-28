/* cube.h for the quick simulator. */
#include "sim.h"
#include "../app/display.h"
#include <string.h>
#include <time.h>

#ifndef _WIN32
#define gmtime_s(result, time) gmtime_r(time, result)
#endif

static int64_t clock_offset;
static uint8_t presses_seen;

static int64_t seconds(int64_t y, int m, int d, int h, int mi, int s)
{
    y -= m <= 2;
    int64_t era = y / 400, yoe = y - era * 400;
    int64_t doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
    return ((era * 146097 + yoe * 365 + yoe / 4 - yoe / 100 + doy - 719468) * 24 + h) * 3600 + mi * 60 + s;
}

uint32_t cube_millis(void) { return sim_millis(); }

void cube_read_inputs(cube_inputs_t *in)
{
    sim_gravity(&in->ax, &in->ay, &in->az);
    if(!sim.parts.motion) in->ax = 0, in->ay = 1000, in->az = 0;
    in->button_a = sim.button_a;
    in->button_b = sim.button_b;
    in->power_pressed = sim.parts.battery && sim.power_presses != presses_seen;
    presses_seen = sim.power_presses;
    in->external_power = sim.parts.battery && sim.docked;
    in->battery_percent = sim.parts.battery ? sim.battery : 0;
    in->battery_mv = sim.parts.battery ? sim_battery_mv() : 0;
    in->charging = in->external_power && sim.battery < 100;
}

void cube_get_time(cube_time_t *t)
{
    time_t now = clock_offset + sim_millis() / 1000;
    struct tm b;
    gmtime_s(&b, &now);
    *t = (cube_time_t){b.tm_year + 1900, b.tm_mon + 1, b.tm_mday, b.tm_hour, b.tm_min, b.tm_sec};
}

void cube_set_time(const cube_time_t *t)
{
    clock_offset = seconds(t->year, t->month, t->day, t->hour, t->minute, t->second) - sim_millis() / 1000;
}

void cube_set_brightness(uint8_t percent) { sim.brightness = percent; }
void cube_screen_power(bool on) { sim.screen_on = on; }
void cube_vibrate(cube_vibration_t effect) { (void)effect; if(sim.parts.vibration) sim.vibrations++; }
void cube_buzzer(bool on) { sim.buzzer = on; }
void cube_power_off(void) { sim.screen_on = false; }

void cube_draw(int x, int y, int w, int h, uint16_t *pixels)
{
    for(int i = 0; i < h; i++) memcpy(&sim.panel[(y + i) * CUBE_SCREEN + x], &pixels[i * w], w * 2);
    sim.panel_changed = true;
    display_done();
}

bool cube_touch(int *x, int *y)
{
    if(!sim.parts.touch) return false;
    *x = sim.touch_x;
    *y = sim.touch_y;
    return sim.touching;
}

void local_start(void)
{
    sim.connected = true;
    display_init();
    app_init(&sim.parts);
}

void local_step(void) { app_step(); }
