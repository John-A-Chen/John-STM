/* Screen switching, shared pieces, and the messages that cover a screen. */
#include "ui.h"
#include "../app.h"
#include <stdio.h>
#include <string.h>

#define HEART_BLOCK 38
#define HEART_W (7 * HEART_BLOCK)
#define HEART_H (6 * HEART_BLOCK)

const uint8_t ui_heart[6] = {0x36, 0x7F, 0x7F, 0x3E, 0x1C, 0x08};

static lv_obj_t *screens[SCREEN_COUNT];
static screen_t current;
static lv_obj_t *charging, *charge_heart, *charge_value, *charge_text;
static lv_obj_t *alarm_box, *empty_box, *toast, *toast_level;
static lv_timer_t *toast_timer;

/* ---- Shared pieces ---- */

void ui_fill(lv_layer_t *layer, int x, int y, int w, int h, lv_color_t color)
{
    lv_draw_fill_dsc_t d;
    lv_draw_fill_dsc_init(&d);
    d.color = color;
    lv_area_t a = {x, y, x + w - 1, y + h - 1};
    lv_draw_fill(layer, &d, &a);
}

lv_obj_t *ui_screen(void)
{
    lv_obj_t *s = lv_obj_create(NULL);
    lv_obj_remove_style_all(s);
    lv_obj_set_style_bg_color(s, lv_color_black(), 0);
    lv_obj_set_style_bg_opa(s, LV_OPA_COVER, 0);
    lv_obj_set_scrollable(s, false);
    return s;
}

lv_obj_t *ui_label(lv_obj_t *parent, const lv_font_t *font, lv_color_t color, const char *text)
{
    lv_obj_t *l = lv_label_create(parent);
    lv_obj_set_style_text_font(l, font, 0);
    lv_obj_set_style_text_color(l, color, 0);
    lv_label_set_text(l, text);
    return l;
}

/* Every letter carries one empty block on its right, so centred text is moved by half a block. */
static int half_block(const lv_font_t *font)
{
    return font->line_height / (font == &font_clock || font == &font_number ? 16 : 14);
}

lv_obj_t *ui_text(lv_obj_t *parent, const lv_font_t *font, lv_color_t color, int x, int y, const char *text)
{
    lv_obj_t *l = ui_label(parent, font, color, text);
    int middle = lv_obj_get_parent(parent) ? lv_obj_get_style_width(parent, 0) / 2 : CUBE_SCREEN / 2;
    lv_obj_align(l, LV_ALIGN_TOP_MID, x - middle + half_block(font), y);
    return l;
}

void ui_set_text(lv_obj_t *label, const char *text)
{
    if(strcmp(lv_label_get_text(label), text) != 0) lv_label_set_text(label, text);
}

/* The case steps in by 4, 2, 1 and 1 pixels at each corner. */
static void draw_box(lv_event_t *e)
{
    static const uint8_t in[] = {4, 2, 1, 1};
    lv_obj_t *o = lv_event_get_target_obj(e);
    lv_layer_t *layer = lv_event_get_layer(e);
    int p = (int)(intptr_t)lv_event_get_user_data(e);
    lv_color_t c = lv_obj_get_style_bg_color(o, 0);
    lv_area_t a;
    lv_obj_get_coords(o, &a);
    int w = lv_area_get_width(&a), h = lv_area_get_height(&a);
    for(int i = 0; i < 4; i++) {
        ui_fill(layer, a.x1 + in[i] * p, a.y1 + i * p, w - 2 * in[i] * p, p, c);
        ui_fill(layer, a.x1 + in[i] * p, a.y2 + 1 - (i + 1) * p, w - 2 * in[i] * p, p, c);
    }
    ui_fill(layer, a.x1, a.y1 + 4 * p, w, h - 8 * p, c);
}

lv_obj_t *ui_box(lv_obj_t *parent, int x, int y, int w, int h, int step, lv_color_t color)
{
    lv_obj_t *b = lv_obj_create(parent);
    lv_obj_remove_style_all(b);
    lv_obj_set_pos(b, x, y);
    lv_obj_set_size(b, w, h);
    lv_obj_set_style_bg_color(b, color, 0);
    lv_obj_set_scrollable(b, false);
    lv_obj_set_clickable(b, false);
    lv_obj_add_event_cb(b, draw_box, LV_EVENT_DRAW_MAIN, (void *)(intptr_t)step);
    return b;
}

void ui_button_color(lv_obj_t *button, lv_color_t color, lv_color_t pressed, lv_color_t text)
{
    if(lv_color_eq(lv_obj_get_style_bg_color(button, 0), color) && !lv_obj_has_state(button, LV_STATE_PRESSED)) return;
    lv_obj_set_style_bg_color(button, color, 0);
    lv_obj_set_style_bg_color(button, pressed, LV_STATE_PRESSED);
    for(uint32_t i = 0; i < lv_obj_get_child_count(button); i++)
        lv_obj_set_style_text_color(lv_obj_get_child(button, i), text, 0);
}

lv_obj_t *ui_button(lv_obj_t *parent, int x, int y, int w, int h, const char *text, lv_event_cb_t on_click, void *data)
{
    lv_obj_t *b = ui_box(parent, x, y, w, h, 4, COLOR_PANEL);
    lv_obj_set_style_bg_color(b, COLOR_FAINT, LV_STATE_PRESSED);
    lv_obj_set_clickable(b, true);
    if(text) ui_text(b, &font_medium, COLOR_TEXT, w / 2, (h - font_medium.line_height) / 2, text);
    lv_obj_add_event_cb(b, on_click, LV_EVENT_CLICKED, data);
    return b;
}

/* ---- Ring of 60 blocks ---- */

static void ring_spot(int i, int *x, int *y)
{
    /* One quarter, from the middle of the top to the middle of the right side. */
    static const int16_t spot[15][2] = {{240, 18}, {267, 18}, {294, 18}, {321, 18}, {348, 18}, {375, 18}, {402, 21}, {428, 34},
                                        {446, 52}, {459, 78}, {462, 105}, {462, 132}, {462, 159}, {462, 186}, {462, 213}};
    int a = spot[i % 15][0], b = spot[i % 15][1];
    for(int q = i / 15; q > 0; q--) {
        int t = a;
        a = 480 - b;
        b = t;
    }
    *x = a;
    *y = b;
}

static void draw_ring(lv_event_t *e)
{
    lv_obj_t *ring = lv_event_get_target_obj(e);
    lv_layer_t *layer = lv_event_get_layer(e);
    int lit = (int)(intptr_t)lv_obj_get_user_data(ring);
    lv_area_t a;
    lv_obj_get_coords(ring, &a);
    for(int i = 0; i < 60; i++) {
        int x, y, s = i < lit ? 12 : 4;
        ring_spot(i, &x, &y);
        ui_fill(layer, a.x1 + x - s / 2, a.y1 + y - s / 2, s, s, i < lit ? COLOR_ACCENT : COLOR_FAINT);
    }
}

lv_obj_t *ui_ring(lv_obj_t *parent)
{
    lv_obj_t *r = lv_obj_create(parent);
    lv_obj_remove_style_all(r);
    lv_obj_set_size(r, CUBE_SCREEN, CUBE_SCREEN);
    lv_obj_set_clickable(r, false);
    lv_obj_add_event_cb(r, draw_ring, LV_EVENT_DRAW_MAIN, NULL);
    return r;
}

void ui_ring_set(lv_obj_t *ring, int lit)
{
    int old = (int)(intptr_t)lv_obj_get_user_data(ring);
    if(lit == old) return;
    lv_obj_set_user_data(ring, (void *)(intptr_t)lit);
    if(LV_ABS(lit - old) > 1) {
        lv_obj_invalidate(ring);
        return;
    }
    int x, y;
    lv_area_t a;
    lv_obj_get_coords(ring, &a);
    ring_spot(LV_MIN(lit, old), &x, &y);
    lv_area_t block = {a.x1 + x - 6, a.y1 + y - 6, a.x1 + x + 5, a.y1 + y + 5};
    lv_obj_invalidate_area(ring, &block);
}

/* ---- Brightness blocks ---- */

static void draw_level(lv_event_t *e)
{
    lv_obj_t *o = lv_event_get_target_obj(e);
    lv_area_t a;
    lv_obj_get_coords(o, &a);
    int pitch = (lv_area_get_width(&a) + 8) / 5;
    for(int i = 0; i < 5; i++)
        ui_fill(lv_event_get_layer(e), a.x1 + i * pitch, a.y1, pitch - 8, lv_area_get_height(&a),
                app.brightness > i * 20 ? COLOR_ACCENT : COLOR_FAINT);
}

lv_obj_t *ui_level(lv_obj_t *parent, int x, int y, int w, int h)
{
    lv_obj_t *o = lv_obj_create(parent);
    lv_obj_remove_style_all(o);
    lv_obj_set_pos(o, x, y);
    lv_obj_set_size(o, w, h);
    lv_obj_set_clickable(o, false);
    lv_obj_add_event_cb(o, draw_level, LV_EVENT_DRAW_MAIN, NULL);
    return o;
}

/* ---- Covers ---- */

static lv_obj_t *cover(void)
{
    lv_obj_t *c = lv_obj_create(lv_layer_top());
    lv_obj_remove_style_all(c);
    lv_obj_set_size(c, CUBE_SCREEN, CUBE_SCREEN);
    lv_obj_set_style_bg_color(c, lv_color_black(), 0);
    lv_obj_set_style_bg_opa(c, LV_OPA_COVER, 0);
    lv_obj_set_clickable(c, true);
    lv_obj_set_scrollable(c, false);
    return c;
}

static void remove_cover(lv_event_t *e)
{
    lv_obj_t *c = lv_event_get_user_data(e);
    lv_obj_delete_async(c);
}

void ui_start_check(void)
{
    const struct { const char *name; bool ok; } part[] = {
        {"TOUCH", app.parts.touch}, {"MOTION", app.parts.motion}, {"BATTERY", app.parts.battery},
        {"VIBRATION", app.parts.vibration}, {"CLOCK", app.parts.clock},
    };
    bool all = app.parts.touch && app.parts.motion && app.parts.battery && app.parts.vibration && app.parts.clock;
    lv_obj_t *c = cover();
    int top = all ? 150 : 112, pitch = all ? 54 : 48;

    ui_text(c, &font_medium, all ? COLOR_ACCENT : COLOR_BAD, 240, all ? 68 : 46, all ? "HELLO" : "PROBLEM");
    for(int i = 0; i < 5; i++) {
        lv_obj_set_pos(ui_label(c, &font_small, part[i].ok ? COLOR_MUTED : COLOR_TEXT, part[i].name), 44, top + i * pitch);
        lv_obj_align(ui_label(c, &font_small, part[i].ok ? COLOR_ACCENT : COLOR_BAD, part[i].ok ? ICON_CHECK : "MISSING"),
                     LV_ALIGN_TOP_RIGHT, -40, top + i * pitch);
    }
    if(all) lv_obj_delete_delayed(c, 1500);
    else {
        ui_button(c, 40, 356, 400, 88, "CONTINUE", remove_cover, c);
        if(!app.parts.touch) lv_obj_delete_delayed(c, 6000);    /* the button can't be pressed */
    }
}

/* ---- Heart that fills up ---- */

/* The object's user data is how full it is, from 0 to HEART_H pixels. */
static void draw_heart(lv_event_t *e)
{
    lv_obj_t *o = lv_event_get_target_obj(e);
    lv_layer_t *layer = lv_event_get_layer(e);
    int full = (int)(intptr_t)lv_obj_get_user_data(o), size = HEART_BLOCK - 4;
    lv_area_t a;
    lv_obj_get_coords(o, &a);
    for(int r = 0; r < 6; r++) {
        int y = r * HEART_BLOCK, lit = LV_CLAMP(0, full - (HEART_H - 4 - y - size), size);
        for(int c = 0; c < 7; c++) {
            if(!(ui_heart[r] & (0x40 >> c))) continue;
            int x = a.x1 + c * HEART_BLOCK;
            if(lit < size) ui_fill(layer, x, a.y1 + y, size, size - lit, COLOR_PANEL);
            if(lit) ui_fill(layer, x, a.y1 + y + size - lit, size, lit, lv_obj_get_style_bg_color(o, 0));
        }
    }
}

static void fill_heart(void *heart, int32_t v)
{
    int full = v * HEART_H / 100;
    if((int)(intptr_t)lv_obj_get_user_data(heart) == full) return;
    lv_obj_set_user_data(heart, (void *)(intptr_t)full);
    lv_obj_invalidate(heart);
}

static lv_obj_t *heart(lv_obj_t *parent, int y, lv_color_t color)
{
    lv_obj_t *h = lv_obj_create(parent);
    lv_obj_remove_style_all(h);
    lv_obj_set_size(h, HEART_W - 4, HEART_H - 4);
    lv_obj_align(h, LV_ALIGN_TOP_MID, 0, y);
    lv_obj_set_style_bg_color(h, color, 0);
    lv_obj_set_clickable(h, false);
    lv_obj_add_event_cb(h, draw_heart, LV_EVENT_DRAW_MAIN, NULL);
    return h;
}

/* ---- Charging ---- */

static void hide(lv_event_t *e)
{
    lv_obj_set_hidden(lv_event_get_target_obj(e), true);
}

static void create_charging(void)
{
    charging = cover();
    lv_obj_add_event_cb(charging, hide, LV_EVENT_CLICKED, NULL);
    charge_heart = heart(charging, 48, COLOR_ACCENT);
    charge_value = ui_text(charging, &font_number, COLOR_TEXT, 240, 300, "0%");
    charge_text = ui_text(charging, &font_small, COLOR_MUTED, 240, 408, "CHARGING");
    lv_obj_set_hidden(charging, true);
}

void ui_charging(bool show)
{
    lv_obj_set_hidden(charging, !show);
    lv_anim_delete(charge_heart, fill_heart);
    if(!show) return;

    lv_anim_t a;
    lv_anim_init(&a);
    lv_anim_set_var(&a, charge_heart);
    lv_anim_set_exec_cb(&a, fill_heart);
    lv_anim_set_values(&a, 0, app.in.battery_percent);
    lv_anim_set_duration(&a, 1400);
    lv_anim_set_path_cb(&a, lv_anim_path_ease_out);
    lv_anim_start(&a);
}

/* ---- Alarm, empty battery, brightness ---- */

static void stop_alarm(lv_event_t *e)
{
    (void)e;
    app_alarm_stop();
}

static lv_obj_t *message(int full, lv_color_t color, const char *title, const char *text)
{
    lv_obj_t *c = cover();
    fill_heart(heart(c, 56, color), full);
    ui_text(c, &font_medium, COLOR_TEXT, 240, 316, title);
    ui_text(c, &font_small, COLOR_MUTED, 240, 386, text);
    lv_obj_set_hidden(c, true);
    return c;
}

void ui_alarm(bool show)
{
    lv_obj_set_hidden(alarm_box, !show);
}

void ui_empty(bool show)
{
    lv_obj_set_hidden(empty_box, !show);
}

static void toast_end(lv_timer_t *t)
{
    lv_obj_set_hidden(toast, true);
    lv_timer_pause(t);
}

static void create_toast(void)
{
    toast = ui_box(lv_layer_top(), 48, 36, 384, 104, 4, COLOR_PANEL);
    lv_obj_set_pos(ui_label(toast, &font_medium, COLOR_TEXT, ICON_BRIGHTNESS), 26, 31);
    toast_level = ui_level(toast, 92, 28, 264, 48);
    lv_obj_set_hidden(toast, true);
    toast_timer = lv_timer_create(toast_end, 1400, NULL);
    lv_timer_pause(toast_timer);
}

void ui_toast_brightness(void)
{
    lv_obj_invalidate(toast_level);
    lv_obj_set_hidden(toast, false);
    lv_timer_reset(toast_timer);
    lv_timer_resume(toast_timer);
}

/* ---- Switching ---- */

void ui_init(void)
{
    screens[SCREEN_CLOCK] = clock_create();
    screens[SCREEN_TIMER] = timer_create();
    screens[SCREEN_SETTINGS] = settings_create();
    screens[SCREEN_PICTURE] = picture_create();
    create_charging();
    create_toast();
    alarm_box = message(100, COLOR_ACCENT, "TIME'S UP", "TAP TO STOP");
    lv_obj_add_event_cb(alarm_box, stop_alarm, LV_EVENT_CLICKED, NULL);
    empty_box = message(14, COLOR_BAD, "EMPTY", "PUT ME ON THE DOCK");
}

void ui_show(screen_t screen)
{
    current = screen;
    lv_screen_load(screens[screen]);
}

void ui_update(void)
{
    switch(current) {
        case SCREEN_CLOCK: clock_update(); break;
        case SCREEN_TIMER: timer_update(); break;
        case SCREEN_SETTINGS: settings_update(); break;
        default: break;
    }
    if(!lv_obj_is_hidden(charging)) {
        char s[8];
        snprintf(s, sizeof s, "%d%%", app.in.battery_percent);
        ui_set_text(charge_value, s);
        ui_set_text(charge_text, app.in.charging ? "CHARGING" : app.in.battery_percent >= 99 ? "FULL" : "PLUGGED IN");
    }
}

void ui_pause(bool paused)
{
    lv_display_t *d = lv_obj_get_display(screens[0]);
    lv_display_enable_invalidation(d, !paused);
    if(!paused) {
        ui_update();
        lv_obj_invalidate(lv_display_get_screen_active(d));
        lv_refr_now(d);
    }
}
