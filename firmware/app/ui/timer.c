/* On its left side: a countdown timer. The blocks around the edge go out as the time runs down. */
#include "ui.h"
#include "../app.h"
#include <stdio.h>

static const int minutes[] = {5, 15, 25, 50};
static lv_obj_t *ring, *time_text, *preset[4], *reset, *toggle_text;

static void on_preset(lv_event_t *e)
{
    app_timer_set(minutes[(intptr_t)lv_event_get_user_data(e)]);
    app_click();
}

static void on_toggle(lv_event_t *e)
{
    (void)e;
    app_timer_toggle();
}

static void on_reset(lv_event_t *e)
{
    (void)e;
    app_timer_reset();
}

lv_obj_t *timer_create(void)
{
    lv_obj_t *s = ui_screen();
    ring = ui_ring(s);
    time_text = ui_text(s, &font_clock, COLOR_TEXT, 240, 68, "25:00");

    for(int i = 0; i < 4; i++) {
        char t[8];
        snprintf(t, sizeof t, "%d", minutes[i]);
        preset[i] = ui_button(s, 40 + i * 102, 220, 94, 88, t, on_preset, (void *)(intptr_t)i);
    }
    reset = ui_button(s, 40, 220, 400, 88, "RESET", on_reset, NULL);

    lv_obj_t *toggle = ui_button(s, 40, 320, 400, 100, "START", on_toggle, NULL);
    toggle_text = lv_obj_get_child(toggle, 0);
    ui_button_color(toggle, COLOR_ACCENT, COLOR_ACCENT_DARK, lv_color_black());
    return s;
}

void timer_update(void)
{
    static const char *action[] = {"START", "PAUSE", "CONTINUE", "START"};
    static int shown = -1;
    char s[16];
    uint32_t left = (app.timer_left + 999) / 1000;
    snprintf(s, sizeof s, "%02d:%02d", (int)(left / 60), (int)(left % 60));
    ui_set_text(time_text, s);
    ui_set_text(toggle_text, action[app.timer]);
    ui_ring_set(ring, (int)(((uint64_t)app.timer_left * 60 + app.timer_length - 1) / app.timer_length));

    int state = app.timer == TIMER_READY ? (int)(app.timer_length / 60000) : -(int)app.timer;
    if(state == shown) return;
    shown = state;
    lv_obj_set_style_text_color(time_text, app.timer == TIMER_PAUSED ? COLOR_MUTED : COLOR_TEXT, 0);
    for(int i = 0; i < 4; i++) {
        bool chosen = state == minutes[i];
        lv_obj_set_hidden(preset[i], state < 0);
        ui_button_color(preset[i], chosen ? COLOR_TEXT : COLOR_PANEL, chosen ? COLOR_MUTED : COLOR_FAINT, chosen ? lv_color_black() : COLOR_TEXT);
    }
    lv_obj_set_hidden(reset, state > 0);
}
