/* Decides what the cube does: which way up it is, sleep, timer, buttons and battery. */
#include "app.h"
#include "display.h"
#include "ui/ui.h"

#define TILT_ENTER 800                  /* mg along one axis before a side counts */
#define TILT_HOLD 300                   /* ms it must stay there */
#define SLEEP_HOLD 1000                 /* a little longer face down, so picking it up doesn't blank it */
#define CHARGE_SCREEN 6000              /* ms the charging animation stays up */
#define ALARM_LIMIT 30000               /* ms before the alarm gives up */
#define BATTERY_EMPTY_MV 3300           /* shut down below this, before the cell is harmed */
#define BATTERY_EMPTY_HOLD 3000

app_t app;

static face_t candidate;
static uint32_t candidate_since, last_step, alarm_since, alarm_beat, empty_since, charge_until;
static bool was_a, was_b, was_powered, switched_off, empty;

static face_t read_face(void)
{
    if(app.in.az > TILT_ENTER) return FACE_UP;
    if(app.in.az < -TILT_ENTER) return FACE_DOWN;
    if(app.in.ay > TILT_ENTER) return FACE_UPRIGHT;
    if(app.in.ax > TILT_ENTER) return FACE_LEFT;
    if(app.in.ax < -TILT_ENTER) return FACE_RIGHT;
    return FACE_UNKNOWN;
}

static void show_face(void)
{
    switch(app.face) {
        case FACE_LEFT:
            display_turn(LV_DISPLAY_ROTATION_270);
            ui_show(SCREEN_TIMER);
            break;
        case FACE_RIGHT:
            display_turn(LV_DISPLAY_ROTATION_90);
            ui_show(SCREEN_SETTINGS);
            break;
        case FACE_UP:
            display_turn(LV_DISPLAY_ROTATION_0);
            ui_show(SCREEN_PICTURE);
            break;
        case FACE_UPRIGHT:
            display_turn(LV_DISPLAY_ROTATION_0);
            ui_show(SCREEN_CLOCK);
            break;
        default:
            break;
    }
}

static void set_asleep(bool asleep)
{
    if(app.asleep == asleep) return;
    app.asleep = asleep;
    if(asleep) {
        cube_screen_power(false);
        ui_pause(true);
    }
    else {
        ui_pause(false);                /* draw the new picture first, then light the screen */
        cube_screen_power(true);
        cube_set_brightness(app.brightness);
    }
}

static void step_face(uint32_t now)
{
    face_t f = read_face();
    if(f != candidate) {
        candidate = f;
        candidate_since = now;
    }
    if(f == FACE_UNKNOWN || f == app.face) return;
    uint32_t hold = f == FACE_DOWN ? SLEEP_HOLD : TILT_HOLD;
    if(now - candidate_since < hold) return;
    app.face = f;
    if(f != FACE_DOWN) {
        switched_off = false;
        show_face();
    }
}

static void step_buttons(void)
{
    bool a = app.in.button_a && !was_a, b = app.in.button_b && !was_b;
    was_a = app.in.button_a;
    was_b = app.in.button_b;

    if(app.timer == TIMER_FINISHED) {
        if(a || b || app.in.power_pressed) app_alarm_stop();
        return;
    }
    if(app.in.power_pressed) {
        switched_off = !app.asleep;
        return;
    }
    if(app.asleep || (!a && !b)) return;

    if(app.face == FACE_LEFT) {
        if(a) app_timer_toggle();
        if(b) app_timer_reset();
    }
    else {
        app_set_brightness(app.brightness + (b ? 20 : -20));
        ui_toast_brightness();
    }
}

static void step_timer(uint32_t now, uint32_t passed)
{
    if(app.timer == TIMER_RUNNING) {
        if(passed < app.timer_left) app.timer_left -= passed;
        else {
            app.timer_left = 0;
            app.timer = TIMER_FINISHED;
            alarm_since = now;
            alarm_beat = 0;
            ui_alarm(true);
        }
    }
    if(app.timer == TIMER_FINISHED) {
        uint32_t t = now - alarm_since;
        if(t > ALARM_LIMIT) {
            app_alarm_stop();
            return;
        }
        if(t / 1000 >= alarm_beat) {    /* once a second */
            alarm_beat = t / 1000 + 1;
            if(app.vibration) cube_vibrate(VIBRATE_ALARM);
        }
        cube_buzzer(app.sound && t % 1000 < 160);
    }
}

static void step_battery(uint32_t now)
{
    if(app.in.external_power && !was_powered) {
        charge_until = now + CHARGE_SCREEN;
        ui_charging(true);
        if(app.vibration) cube_vibrate(VIBRATE_DOUBLE);
    }
    if(charge_until && (!app.in.external_power || (int32_t)(now - charge_until) >= 0)) {
        charge_until = 0;
        ui_charging(false);
    }
    was_powered = app.in.external_power;

    /* No reading at all means the battery chip is missing, not that the battery is flat. */
    bool low = app.parts.battery && app.in.battery_mv && (int)app.in.battery_mv < BATTERY_EMPTY_MV && !app.in.external_power;
    if(!low) {
        if(empty) ui_empty(false);
        empty = false;
    }
    else if(!empty) {
        empty = true;
        empty_since = now;
        ui_empty(true);
    }
    else if(now - empty_since > BATTERY_EMPTY_HOLD) {
        cube_screen_power(false);
        cube_power_off();
    }
}

void app_init(const cube_parts_t *parts)
{
    app = (app_t){
        .parts = *parts, .face = FACE_UPRIGHT, .brightness = 60, .sound = true, .vibration = true, .clock_24h = true,
        .timer_length = 25 * 60000, .timer_left = 25 * 60000,
    };
    candidate = FACE_UNKNOWN;
    last_step = cube_millis();
    cube_read_inputs(&app.in);
    cube_get_time(&app.now);
    was_powered = app.in.external_power;
    ui_init();
    show_face();
    ui_start_check();
    lv_refr_now(NULL);
    cube_screen_power(true);
    cube_set_brightness(app.brightness);
}

void app_step(void)
{
    uint32_t now = cube_millis(), passed = now - last_step;
    last_step = now;

    cube_read_inputs(&app.in);
    cube_get_time(&app.now);
    step_face(now);
    step_buttons();
    step_timer(now, passed);
    step_battery(now);

    /* Docking and alarms light the screen even when it is off. */
    bool needed = charge_until || app.timer == TIMER_FINISHED || empty;
    set_asleep(!needed && (app.face == FACE_DOWN || switched_off));
    if(!app.asleep) ui_update();
}

void app_set_brightness(int percent)
{
    app.brightness = percent < 10 ? 10 : percent > 100 ? 100 : percent;
    if(!app.asleep) cube_set_brightness(app.brightness);
}

void app_timer_set(int minutes)
{
    app.timer_length = app.timer_left = (uint32_t)minutes * 60000;
    app.timer = TIMER_READY;
}

void app_timer_toggle(void)
{
    if(app.timer == TIMER_RUNNING) app.timer = TIMER_PAUSED;
    else if(app.timer != TIMER_FINISHED) app.timer = TIMER_RUNNING;
    app_click();
}

void app_timer_reset(void)
{
    app.timer_left = app.timer_length;
    app.timer = TIMER_READY;
    app_click();
}

void app_alarm_stop(void)
{
    cube_buzzer(false);
    app.timer_left = app.timer_length;
    app.timer = TIMER_READY;
    ui_alarm(false);
}

void app_click(void)
{
    if(app.vibration) cube_vibrate(VIBRATE_CLICK);
}
