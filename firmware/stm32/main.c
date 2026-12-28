/* Desk cube, board 3. Starts the hardware, then hands over to the app. */
#include "board.h"
#include "../app/app.h"
#include "../app/display.h"

static cube_parts_t parts;
static int64_t clock_ms;                /* since 1 January 2026, 00:00 */
static uint32_t clock_tick;

uint32_t cube_millis(void) { return HAL_GetTick(); }
void cube_vibrate(cube_vibration_t effect)
{
    static const uint8_t number[] = {[VIBRATE_CLICK] = 1, [VIBRATE_DOUBLE] = 10, [VIBRATE_ALARM] = 16};
    if(parts.vibration) vibration_play(number[effect]);
}
void cube_buzzer(bool on) { board_buzzer(on); }
void cube_power_off(void) { if(parts.battery) charger_power_off(); }

/* ---- Clock ----
 * The clock chip keeps the time and is read five times a second. Without it, this counts processor ticks,
 * which drift with the processor's own oscillator and stop when it restarts. */

static int month_days(int year, int month)
{
    static const uint8_t days[] = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31};
    return days[month - 1] + (month == 2 && year % 4 == 0);
}

void cube_get_time(cube_time_t *t)
{
    static cube_time_t last;
    static uint32_t read_at;
    uint32_t now = HAL_GetTick();
    if(parts.clock) {
        if((!last.month || now - read_at >= 200) && clock_read(&last)) read_at = now;
        *t = last;
        return;
    }
    clock_ms += now - clock_tick;
    clock_tick = now;
    int32_t s = clock_ms / 1000, day = s / 86400;
    s %= 86400;
    *t = (cube_time_t){.year = 2026, .month = 1, .hour = s / 3600, .minute = s / 60 % 60, .second = s % 60};
    for(; day >= month_days(t->year, t->month); ) {
        day -= month_days(t->year, t->month);
        if(++t->month > 12) t->month = 1, t->year++;
    }
    t->day = day + 1;
}

void cube_set_time(const cube_time_t *t)
{
    if(parts.clock) {
        clock_write(t);
        return;
    }
    int64_t day = t->day - 1;
    for(int y = 2026; y <= t->year; y++)
        for(int m = 1; m <= 12; m++)
            if(y < t->year || m < t->month) day += month_days(y, m);
    clock_ms = (((day * 24 + t->hour) * 60 + t->minute) * 60 + t->second) * 1000;
    clock_tick = HAL_GetTick();
}

/* ---- Inputs ---- */

/* A press or release only counts once it has been steady for 20 ms. */
static bool steady(bool level, bool *state, uint32_t *since)
{
    if(level == *state) *since = HAL_GetTick();
    else if(HAL_GetTick() - *since >= 20) *state = level;
    return *state;
}

void cube_read_inputs(cube_inputs_t *in)
{
    static bool a, b, external, charging, read_once;
    static uint32_t a_since, b_since, battery_at;
    static uint8_t percent;
    static uint16_t mv;

    in->button_a = steady(HAL_GPIO_ReadPin(BTN_1) == GPIO_PIN_SET, &a, &a_since);
    in->button_b = steady(HAL_GPIO_ReadPin(BTN_2) == GPIO_PIN_SET, &b, &b_since);

    if(!parts.motion) in->ax = 0, in->ay = 1000, in->az = 0;
    else motion_read(&in->ax, &in->ay, &in->az);

    in->power_pressed = parts.battery && charger_button();
    if(parts.battery && (!read_once || HAL_GetTick() - battery_at >= 500)) {
        read_once = true;
        battery_at = HAL_GetTick();
        charger_read(&percent, &mv, &external, &charging);
    }
    in->battery_percent = percent;
    in->battery_mv = mv;
    in->external_power = external;
    in->charging = charging;
}

int main(void)
{
    board_init();
    parts.battery = charger_init();
    parts.motion = motion_init();
    parts.vibration = vibration_init();
    parts.clock = clock_init();
    parts.touch = touch_init();
    screen_init();

    lv_init();
    lv_tick_set_cb(HAL_GetTick);
    display_init();
    cube_time_t t;
    if(!parts.clock || !clock_read(&t)) cube_set_time(&(cube_time_t){2026, 1, 1, 12, 0, 0});
    app_init(&parts);

    uint32_t next = HAL_GetTick();
    for(;;) {
        app_step();
        lv_timer_handler();
        next += 10;
        if((int32_t)(HAL_GetTick() - next) > 0) next = HAL_GetTick();
        while((int32_t)(HAL_GetTick() - next) < 0) __WFI();
    }
}
