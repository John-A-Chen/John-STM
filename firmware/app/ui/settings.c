/* On its right side: brightness, sound, vibration and the clock. */
#include "ui.h"
#include "../app.h"
#include <stdio.h>

static lv_obj_t *level, *tiles[3], *clock_kind;
static bool *const values[3] = {&app.sound, &app.vibration, &app.clock_24h};

/* Setting the time takes two pages: the time, then the date. */
static lv_obj_t *time_page, *date_page, *time_value, *date_value[3];
static cube_time_t edit;

static void on_brightness(lv_event_t *e)
{
    app_set_brightness(app.brightness / 20 * 20 + (int)(intptr_t)lv_event_get_user_data(e));
    app_click();
}

static void on_tile(lv_event_t *e)
{
    bool *v = values[(intptr_t)lv_event_get_user_data(e)];
    *v = !*v;
    app_click();
}

/* ---- Time and date ---- */

static int month_days(void)
{
    static const uint8_t days[] = {31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31};
    return days[edit.month - 1] + (edit.month == 2 && edit.year % 4 == 0);
}

static void show_edit(void)
{
    static const char *months[] = {"JAN", "FEB", "MAR", "APR", "MAY", "JUN", "JUL", "AUG", "SEP", "OCT", "NOV", "DEC"};
    char s[8];
    snprintf(s, sizeof s, "%02d:%02d", edit.hour, edit.minute);
    ui_set_text(time_value, s);
    snprintf(s, sizeof s, "%d", edit.day);
    ui_set_text(date_value[0], s);
    ui_set_text(date_value[1], months[edit.month - 1]);
    snprintf(s, sizeof s, "%d", edit.year);
    ui_set_text(date_value[2], s);
}

/* The arrows go round: after 23 comes 0. Data is the field times two, plus one for up. */
static void on_arrow(lv_event_t *e)
{
    int data = (int)(intptr_t)lv_event_get_user_data(e), d = data & 1 ? 1 : -1;
    switch(data >> 1) {
        case 0: edit.hour = (edit.hour + 24 + d) % 24; break;
        case 1: edit.minute = (edit.minute + 60 + d) % 60; break;
        case 2: edit.day = (edit.day - 1 + month_days() + d) % month_days() + 1; break;
        case 3: edit.month = (edit.month - 1 + 12 + d) % 12 + 1; break;
        case 4: edit.year = LV_CLAMP(2026, edit.year + d, 2099); break;
    }
    if(edit.day > month_days()) edit.day = month_days();
    show_edit();
}

static void open_time(lv_event_t *e)
{
    (void)e;
    edit = app.now;
    if(edit.year < 2026) edit.year = 2026;
    show_edit();
    lv_obj_set_hidden(time_page, false);
}

static void close_time(lv_event_t *e)
{
    (void)e;
    lv_obj_set_hidden(time_page, true);
}

static void open_date(lv_event_t *e)
{
    (void)e;
    lv_obj_set_hidden(date_page, false);
}

static void close_date(lv_event_t *e)
{
    (void)e;
    lv_obj_set_hidden(date_page, true);
}

static void save(lv_event_t *e)
{
    edit.second = 0;
    cube_set_time(&edit);
    app_click();
    close_date(e);
    close_time(e);
}

static lv_obj_t *page(lv_obj_t *s, const char *next, lv_event_cb_t on_back, lv_event_cb_t on_next)
{
    lv_obj_t *p = lv_obj_create(s);
    lv_obj_remove_style_all(p);
    lv_obj_set_size(p, CUBE_SCREEN, CUBE_SCREEN);
    lv_obj_set_style_bg_color(p, lv_color_black(), 0);
    lv_obj_set_style_bg_opa(p, LV_OPA_COVER, 0);
    lv_obj_set_scrollable(p, false);
    lv_obj_set_hidden(p, true);
    ui_button(p, 32, 364, 202, 88, "BACK", on_back, NULL);
    ui_button_color(ui_button(p, 246, 364, 202, 88, next, on_next, NULL), COLOR_ACCENT, COLOR_ACCENT_DARK, lv_color_black());
    return p;
}

/* Up and down arrows for one field. Holding one keeps going. */
static void arrows(lv_obj_t *p, int field, int x, int w)
{
    for(int up = 0; up < 2; up++) {
        lv_obj_t *b = ui_button(p, x, up ? 28 : 264, w, 84, up ? ICON_UP : ICON_DOWN, on_arrow, (void *)(intptr_t)(field * 2 + up));
        lv_obj_add_event_cb(b, on_arrow, LV_EVENT_LONG_PRESSED_REPEAT, (void *)(intptr_t)(field * 2 + up));
    }
}

static void create_pages(lv_obj_t *s)
{
    time_page = page(s, "NEXT", close_time, open_date);
    time_value = ui_text(time_page, &font_clock, COLOR_TEXT, 240, 124, "00:00");
    arrows(time_page, 0, 40, 176);
    arrows(time_page, 1, 264, 176);

    static const int x[] = {32, 160, 300}, w[] = {120, 132, 148};
    date_page = page(s, "SAVE", close_date, save);
    for(int i = 0; i < 3; i++) {
        date_value[i] = ui_text(date_page, &font_medium, COLOR_TEXT, x[i] + w[i] / 2, 167, "");
        arrows(date_page, 2 + i, x[i], w[i]);
    }
}

/* ---- Main page ---- */

lv_obj_t *settings_create(void)
{
    static const char *icon[] = {ICON_SOUND, ICON_VIBRATION, "24"}, *name[] = {"SOUND", "BUZZ", "CLOCK"};
    lv_obj_t *s = ui_screen();
    ui_button(s, 32, 48, 92, 96, "-", on_brightness, (void *)(intptr_t)-20);
    ui_button(s, 356, 48, 92, 96, "+", on_brightness, (void *)(intptr_t)20);
    level = ui_level(s, 140, 68, 200, 56);

    for(int i = 0; i < 3; i++) {
        tiles[i] = ui_button(s, 32 + i * 142, 160, 132, 136, NULL, on_tile, (void *)(intptr_t)i);
        lv_obj_t *l = ui_text(tiles[i], &font_medium, COLOR_TEXT, 66, 26, icon[i]);
        if(i == 2) clock_kind = l;
        ui_text(tiles[i], &font_small, COLOR_TEXT, 66, 86, name[i]);
    }
    ui_button(s, 32, 312, 416, 112, "SET TIME", open_time, NULL);
    create_pages(s);
    return s;
}

void settings_update(void)
{
    static int shown_level = -1;
    if(shown_level != app.brightness) {
        shown_level = app.brightness;
        lv_obj_invalidate(level);
    }
    for(int i = 0; i < 2; i++) {
        bool on = *values[i];
        ui_button_color(tiles[i], on ? COLOR_ACCENT : COLOR_PANEL, on ? COLOR_ACCENT_DARK : COLOR_FAINT, on ? lv_color_black() : COLOR_MUTED);
    }
    ui_set_text(clock_kind, app.clock_24h ? "24" : "12");    /* a choice of two, not on or off */
}
