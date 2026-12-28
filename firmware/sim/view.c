/* The simulator window: the cube on the left, the controls on the right. */
#include "sim.h"
#include "../app/ui/ui.h"
#include <stdio.h>

#define BODY 560
#define BODY_X 60
#define BODY_Y 60
#define SCREEN_X (BODY_X + (BODY - CUBE_SCREEN) / 2)
#define SCREEN_Y (BODY_Y + (BODY - CUBE_SCREEN) / 2)
#define PANEL_X 680

/* The window's own look, separate from the cube's. */
LV_FONT_DECLARE(font_text);
LV_FONT_DECLARE(font_title);
#define ICON_POWER "\xEF\x80\x91"
#define WINDOW_TEXT lv_color_hex(0xF2F4F7)
#define WINDOW_MUTED lv_color_hex(0x949BA6)
#define WINDOW_FAINT lv_color_hex(0x3A404A)
#define WINDOW_GOOD lv_color_hex(0x3DD68C)
#define CASE_IVORY lv_color_hex(0xDFE0DC)

static uint16_t turned[CUBE_SCREEN * CUBE_SCREEN];
static lv_image_dsc_t shot = {
    .header = {.magic = LV_IMAGE_HEADER_MAGIC, .cf = LV_COLOR_FORMAT_RGB565, .w = CUBE_SCREEN, .h = CUBE_SCREEN, .stride = CUBE_SCREEN * 2},
    .data_size = sizeof turned, .data = (const uint8_t *)turned,
};
static lv_obj_t *screen, *caption, *keys[3], *key_names[3], *faces[5], *battery, *battery_text, *dock, *missing[5];
static lv_obj_t *lights[3], *light_text[3];
static face_t drawn_face = FACE_UNKNOWN;

static void to_panel(int vx, int vy, int *x, int *y)
{
    switch(sim.face) {
        case FACE_LEFT: *x = CUBE_SCREEN - 1 - vy; *y = vx; break;
        case FACE_RIGHT: *x = vy; *y = CUBE_SCREEN - 1 - vx; break;
        default: *x = vx; *y = vy; break;
    }
}

static void on_touch(lv_event_t *e)
{
    lv_event_code_t code = lv_event_get_code(e);
    if(code == LV_EVENT_RELEASED || code == LV_EVENT_PRESS_LOST) {
        sim.touching = false;
        return;
    }
    lv_point_t p;
    lv_indev_get_point(lv_indev_active(), &p);
    int x = LV_CLAMP(0, p.x - SCREEN_X, CUBE_SCREEN - 1), y = LV_CLAMP(0, p.y - SCREEN_Y, CUBE_SCREEN - 1);
    to_panel(x, y, &sim.touch_x, &sim.touch_y);
    sim.touching = true;
}

static void on_key(lv_event_t *e)
{
    int i = (int)(intptr_t)lv_event_get_user_data(e);
    bool down = lv_event_get_code(e) == LV_EVENT_PRESSED;
    if(i == 0) sim.button_a = down;
    else if(i == 1) sim.button_b = down;
    else if(down) sim.power_presses++;
}

static void on_face(lv_event_t *e) { sim.face = (face_t)(intptr_t)lv_event_get_user_data(e); }
static void on_battery(lv_event_t *e) { sim.battery = lv_slider_get_value(lv_event_get_target_obj(e)); }
static void on_dock(lv_event_t *e) { sim.docked = lv_obj_has_state(lv_event_get_target_obj(e), LV_STATE_CHECKED); }
static void on_restart(lv_event_t *e) { (void)e; view_restart(); }

static bool *part(int i)
{
    bool *p[] = {&sim.parts.touch, &sim.parts.motion, &sim.parts.battery, &sim.parts.vibration, &sim.parts.clock};
    return p[i];
}

static void on_missing(lv_event_t *e)
{
    bool *p = part((int)(intptr_t)lv_event_get_user_data(e));
    *p = !*p;
}

static void outline(lv_obj_t *o, bool on)
{
    lv_obj_set_style_border_color(o, COLOR_ACCENT, 0);
    lv_obj_set_style_border_width(o, on ? 2 : 0, 0);
}

static lv_obj_t *box(lv_obj_t *parent, int x, int y, int w, int h, uint32_t color, int radius)
{
    lv_obj_t *o = lv_obj_create(parent);
    lv_obj_remove_style_all(o);
    lv_obj_set_pos(o, x, y);
    lv_obj_set_size(o, w, h);
    lv_obj_set_style_bg_color(o, lv_color_hex(color), 0);
    lv_obj_set_style_bg_opa(o, LV_OPA_COVER, 0);
    lv_obj_set_style_radius(o, radius, 0);
    lv_obj_set_scrollable(o, false);
    return o;
}

static lv_obj_t *text(lv_obj_t *parent, int x, int y, lv_color_t c, const char *s)
{
    lv_obj_t *l = ui_label(parent, &font_text, c, s);
    lv_obj_set_pos(l, x, y);
    return l;
}

static lv_obj_t *chip(lv_obj_t *parent, int x, int y, int w, const char *s, lv_event_cb_t cb, int i)
{
    lv_obj_t *b = box(parent, x, y, w, 40, 0x262A31, 8);
    lv_obj_set_style_bg_color(b, WINDOW_FAINT, LV_STATE_PRESSED);
    lv_obj_center(ui_label(b, &font_text, WINDOW_TEXT, s));
    lv_obj_add_event_cb(b, cb, LV_EVENT_CLICKED, (void *)(intptr_t)i);
    return b;
}

static void place_keys(void)
{
    for(int i = 0; i < 3; i++) {
        int along = 500 - i * 160;      /* distance along the top edge. From the front the order is power, B, A */
        lv_obj_set_hidden(keys[i], sim.face == FACE_DOWN);
        lv_obj_set_hidden(key_names[i], sim.face == FACE_DOWN);
        if(sim.face == FACE_LEFT) {
            lv_obj_set_size(keys[i], 18, 84);
            lv_obj_set_pos(keys[i], BODY_X - 16, 680 - along - 42);
        }
        else if(sim.face == FACE_RIGHT) {
            lv_obj_set_size(keys[i], 18, 84);
            lv_obj_set_pos(keys[i], BODY_X + BODY - 2, along - 42);
        }
        else {
            lv_obj_set_size(keys[i], 84, 18);
            lv_obj_set_pos(keys[i], along - 42, BODY_Y - 16);
        }
        lv_obj_align_to(key_names[i], keys[i],
                        sim.face == FACE_LEFT ? LV_ALIGN_OUT_LEFT_MID : sim.face == FACE_RIGHT ? LV_ALIGN_OUT_RIGHT_MID : LV_ALIGN_OUT_TOP_MID,
                        sim.face == FACE_LEFT ? -8 : sim.face == FACE_RIGHT ? 8 : 0, sim.face == FACE_LEFT || sim.face == FACE_RIGHT ? 0 : -6);
    }
}

void view_create(const char *title, bool firmware)
{
    static const char *face_name[] = {"Upright", "Left side", "Right side", "On its back", "Face down"};
    static const char *part_name[] = {"Touch", "Motion", "Battery", "Vibration", "Clock"};
    static const char *key_name[] = {"A", "B", ICON_POWER};
    lv_obj_t *s = lv_screen_active();
    lv_obj_remove_style_all(s);
    lv_obj_set_style_bg_color(s, lv_color_hex(0x0D0F12), 0);
    lv_obj_set_style_bg_opa(s, LV_OPA_COVER, 0);
    lv_obj_set_scrollable(s, false);

    for(int i = 0; i < 3; i++) {
        keys[i] = box(s, 0, 0, 84, 18, 0xC8573C, 0);
        lv_obj_set_style_bg_color(keys[i], COLOR_ACCENT_DARK, LV_STATE_PRESSED);
        lv_obj_set_ext_click_area(keys[i], 14);
        lv_obj_add_event_cb(keys[i], on_key, LV_EVENT_PRESSED, (void *)(intptr_t)i);
        lv_obj_add_event_cb(keys[i], on_key, LV_EVENT_RELEASED, (void *)(intptr_t)i);
        lv_obj_add_event_cb(keys[i], on_key, LV_EVENT_PRESS_LOST, (void *)(intptr_t)i);
        key_names[i] = ui_label(s, &font_text, WINDOW_MUTED, key_name[i]);
    }
    lv_obj_t *body = ui_box(s, BODY_X, BODY_Y, BODY, BODY, 14, CASE_IVORY);
    ui_box(body, 24, 24, BODY - 48, BODY - 48, 8, lv_color_hex(0x07080A));
    caption = ui_label(body, &font_text, WINDOW_MUTED, "Screen facing down");
    lv_obj_center(caption);
    screen = lv_image_create(s);
    lv_obj_set_pos(screen, SCREEN_X, SCREEN_Y);
    lv_obj_set_size(screen, CUBE_SCREEN, CUBE_SCREEN);
    lv_image_set_src(screen, &shot);
    lv_obj_set_style_image_recolor(screen, lv_color_black(), 0);
    lv_obj_set_clickable(screen, true);
    lv_obj_set_press_lock(screen, true);
    lv_obj_add_event_cb(screen, on_touch, LV_EVENT_PRESSED, NULL);
    lv_obj_add_event_cb(screen, on_touch, LV_EVENT_PRESSING, NULL);
    lv_obj_add_event_cb(screen, on_touch, LV_EVENT_RELEASED, NULL);
    lv_obj_add_event_cb(screen, on_touch, LV_EVENT_PRESS_LOST, NULL);

    lv_obj_t *p = box(s, PANEL_X, 0, 320, 680, 0x15181D, 0);
    lv_obj_set_pos(ui_label(p, &font_title, WINDOW_TEXT, "Desk cube"), 24, 20);
    text(p, 24, 58, firmware ? WINDOW_GOOD : WINDOW_MUTED, title);

    text(p, 24, 104, WINDOW_MUTED, "Position");
    for(int i = 0; i < 5; i++)
        faces[i] = chip(p, i == 0 ? 24 : i % 2 ? 24 : 164, i == 0 ? 136 : 182 + (i - 1) / 2 * 46, i == 0 ? 272 : 132, face_name[i], on_face, i);

    text(p, 24, 290, WINDOW_MUTED, "Battery");
    battery_text = text(p, 0, 0, WINDOW_TEXT, "");
    lv_obj_align(battery_text, LV_ALIGN_TOP_RIGHT, -24, 290);
    battery = lv_slider_create(p);
    lv_obj_remove_style_all(battery);
    lv_obj_set_size(battery, 256, 8);
    lv_obj_set_pos(battery, 32, 332);
    lv_obj_set_ext_click_area(battery, 14);
    lv_slider_set_range(battery, 0, 100);
    lv_obj_set_style_bg_opa(battery, LV_OPA_COVER, 0);
    lv_obj_set_style_bg_color(battery, WINDOW_FAINT, 0);
    lv_obj_set_style_radius(battery, 4, 0);
    lv_obj_set_style_bg_opa(battery, LV_OPA_COVER, LV_PART_INDICATOR);
    lv_obj_set_style_bg_color(battery, COLOR_ACCENT, LV_PART_INDICATOR);
    lv_obj_set_style_radius(battery, 4, LV_PART_INDICATOR);
    lv_obj_set_style_bg_opa(battery, LV_OPA_COVER, LV_PART_KNOB);
    lv_obj_set_style_bg_color(battery, WINDOW_TEXT, LV_PART_KNOB);
    lv_obj_set_style_radius(battery, LV_RADIUS_CIRCLE, LV_PART_KNOB);
    lv_obj_set_style_pad_all(battery, 7, LV_PART_KNOB);
    lv_obj_add_event_cb(battery, on_battery, LV_EVENT_VALUE_CHANGED, NULL);

    dock = chip(p, 24, 360, 272, "On the dock or USB", on_dock, 0);
    lv_obj_set_checkable(dock, true);

    text(p, 24, 420, WINDOW_MUTED, "Parts fitted");
    for(int i = 0; i < 5; i++) missing[i] = chip(p, i % 2 ? 164 : 24, 452 + i / 2 * 46, 132, part_name[i], on_missing, i);
    chip(p, 164, 544, 132, "Restart", on_restart, 0);

    static const char *light[] = {"Screen", "Buzzer", "Vibration"};
    static const int light_x[] = {24, 24, 164};
    for(int i = 0; i < 3; i++) {
        int y = i == 0 ? 608 : 640;
        lights[i] = box(p, light_x[i], y + 8, 12, 12, 0x3A404A, 6);
        light_text[i] = text(p, light_x[i] + 22, y, WINDOW_MUTED, light[i]);
    }
    place_keys();
}

static void light(int i, bool on)
{
    lv_color_t c = on ? COLOR_ACCENT : WINDOW_FAINT;
    if(!lv_color_eq(lv_obj_get_style_bg_color(lights[i], 0), c)) lv_obj_set_style_bg_color(lights[i], c, 0);
}

void view_step(void)
{
    static int shown = -1, seen_vibrations, shown_opa = -1;
    static uint32_t vibration_until;
    char t[32];

    if(sim.panel_changed || drawn_face != sim.face) {
        for(int y = 0; y < CUBE_SCREEN; y++)
            for(int x = 0; x < CUBE_SCREEN; x++) {
                int px, py;
                to_panel(x, y, &px, &py);
                turned[y * CUBE_SCREEN + x] = sim.panel[py * CUBE_SCREEN + px];
            }
        sim.panel_changed = false;
        lv_obj_invalidate(screen);
    }
    if(drawn_face != sim.face) {
        drawn_face = sim.face;
        place_keys();
        lv_obj_set_hidden(screen, sim.face == FACE_DOWN);
        for(int i = 0; i < 5; i++) outline(faces[i], i == (int)sim.face);
    }
    /* A dimmed AMOLED still looks brighter than its percentage, so only darken it part of the way. */
    int opa = !sim.screen_on ? 255 : (100 - sim.brightness) * 110 / 100;
    if(opa != shown_opa) {
        shown_opa = opa;
        lv_obj_set_style_image_recolor_opa(screen, opa, 0);
    }
    if(shown != sim.battery) {
        shown = sim.battery;
        snprintf(t, sizeof t, "%d%%", sim.battery);
        lv_label_set_text(battery_text, t);
        lv_slider_set_value(battery, sim.battery, LV_ANIM_OFF);
    }
    lv_obj_set_state(dock, LV_STATE_CHECKED, sim.docked);
    outline(dock, sim.docked);
    for(int i = 0; i < 5; i++) outline(missing[i], *part(i));

    if(sim.connected) snprintf(t, sizeof t, sim.screen_on ? "Screen on, %d%%" : "Screen off", sim.brightness);
    else snprintf(t, sizeof t, "Starting Renode");
    ui_set_text(light_text[0], t);
    if(sim.vibrations != seen_vibrations) {
        seen_vibrations = sim.vibrations;
        vibration_until = sim_millis() + 250;
    }
    light(0, sim.screen_on);
    light(1, sim.buzzer);
    light(2, (int32_t)(vibration_until - sim_millis()) > 0);
}
