/* Desk cube simulator for Windows.
 *
 *   cube_sim                      quick simulator
 *   cube_sim --firmware           shows the STM32 program running in Renode
 *   cube_sim --script file --out folder    runs a list of actions and saves pictures
 *   cube_sim --missing touch,motion        starts with those parts left off
 */
#include "sim.h"
#include "../app/ui/ui.h"
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define WIDTH 1000
#define HEIGHT 680

sim_t sim = {.face = FACE_UPRIGHT, .battery = 76, .parts = {true, true, true, true, true}, .brightness = 60};

static uint16_t pixels[WIDTH * HEIGHT];
static HWND window;
static bool firmware, quit, mouse_down, started;
static int mouse_x, mouse_y, failures, beeps;
static FILE *script;
static const char *out = ".";
static uint32_t virtual_ms, script_until;

uint32_t sim_millis(void) { return script && !firmware ? virtual_ms : GetTickCount(); }

void sim_gravity(int16_t *x, int16_t *y, int16_t *z)
{
    *x = sim.face == FACE_LEFT ? 1000 : sim.face == FACE_RIGHT ? -1000 : 0;
    *y = sim.face == FACE_UPRIGHT ? 1000 : 0;
    *z = sim.face == FACE_UP ? 1000 : sim.face == FACE_DOWN ? -1000 : 0;
}

/* Rough curve for a lithium cell: 3.2 V empty, 4.2 V full. */
uint16_t sim_battery_mv(void) { return sim.battery < 5 ? 3200 + sim.battery * 60 : 3500 + (sim.battery - 5) * 700 / 95; }

static LRESULT CALLBACK on_message(HWND h, UINT m, WPARAM w, LPARAM l)
{
    switch(m) {
        case WM_LBUTTONDOWN: SetCapture(h); mouse_down = true; goto move;
        case WM_LBUTTONUP: ReleaseCapture(); mouse_down = false; goto move;
        case WM_MOUSEMOVE:
        move:
            mouse_x = (short)LOWORD(l);
            mouse_y = (short)HIWORD(l);
            return 0;
        case WM_KEYDOWN:
            if(l & (1 << 30)) return 0;
            if(w == VK_UP) sim.face = FACE_UPRIGHT;
            if(w == VK_LEFT) sim.face = FACE_LEFT;
            if(w == VK_RIGHT) sim.face = FACE_RIGHT;
            if(w == VK_DOWN) sim.face = FACE_DOWN;
            if(w == VK_SPACE) sim.face = FACE_UP;
            if(w == 'A') sim.button_a = true;
            if(w == 'B') sim.button_b = true;
            if(w == 'P') sim.power_presses++;
            if(w == 'D') sim.docked = !sim.docked;
            return 0;
        case WM_KEYUP:
            if(w == 'A') sim.button_a = false;
            if(w == 'B') sim.button_b = false;
            return 0;
        case WM_PAINT: {
            struct { BITMAPINFOHEADER h; DWORD mask[3]; } info = {
                {sizeof(BITMAPINFOHEADER), WIDTH, -HEIGHT, 1, 16, BI_BITFIELDS}, {0xF800, 0x07E0, 0x001F}};
            PAINTSTRUCT p;
            HDC dc = BeginPaint(h, &p);
            SetDIBitsToDevice(dc, 0, 0, WIDTH, HEIGHT, 0, 0, 0, HEIGHT, pixels, (BITMAPINFO *)&info, DIB_RGB_COLORS);
            EndPaint(h, &p);
            return 0;
        }
        case WM_DESTROY: quit = true; return 0;
    }
    return DefWindowProcW(h, m, w, l);
}

static void flush(lv_display_t *d, const lv_area_t *a, uint8_t *px)
{
    (void)px;
    RECT r = {a->x1, a->y1, a->x2 + 1, a->y2 + 1};
    if(window) InvalidateRect(window, &r, FALSE);
    lv_display_flush_ready(d);
}

static void read_mouse(lv_indev_t *i, lv_indev_data_t *data)
{
    (void)i;
    data->point.x = mouse_x;
    data->point.y = mouse_y;
    data->state = mouse_down ? LV_INDEV_STATE_PRESSED : LV_INDEV_STATE_RELEASED;
}

/* Starts this program again with the same choices, so the app begins from a clean slate. */
void view_restart(void)
{
    if(firmware) {
        renode_restart();
        return;
    }
    char path[MAX_PATH], line[MAX_PATH + 80];
    GetModuleFileNameA(NULL, path, sizeof path);
    snprintf(line, sizeof line, "\"%s\" --missing x%s%s%s%s%s", path, sim.parts.touch ? "" : ",touch", sim.parts.motion ? "" : ",motion",
             sim.parts.battery ? "" : ",battery", sim.parts.vibration ? "" : ",vibration", sim.parts.clock ? "" : ",clock");
    STARTUPINFOA si = {.cb = sizeof si};
    PROCESS_INFORMATION pi;
    if(CreateProcessA(NULL, line, NULL, NULL, FALSE, 0, NULL, NULL, &si, &pi)) quit = true;
}

/* ---- Scripts ---- */

static void save(const char *name, const uint16_t *src, int w, int h)
{
    char path[MAX_PATH];
    snprintf(path, sizeof path, "%s/%s.bmp", out, name);
    FILE *f = fopen(path, "wb");
    if(!f) {
        printf("FAIL can't write %s\n", path);
        failures++;
        return;
    }
    struct { BITMAPINFOHEADER h; DWORD mask[3]; } info = {{sizeof(BITMAPINFOHEADER), w, -h, 1, 16, BI_BITFIELDS, w * h * 2}, {0xF800, 0x07E0, 0x001F}};
    DWORD start = 14 + sizeof info, size = start + w * h * 2;
    fwrite("BM", 1, 2, f);
    fwrite(&size, 4, 1, f);
    fwrite("\0\0\0\0", 1, 4, f);
    fwrite(&start, 4, 1, f);
    fwrite(&info, sizeof info, 1, f);
    fwrite(src, 2, w * h, f);
    fclose(f);
}

static void check(const char *line, bool ok)
{
    printf("%s %s\n", ok ? "ok  " : "FAIL", line);
    if(!ok) failures++;
}

static void run_script(void)
{
    static bool releasing;
    static int drag_x, drag_y;
    char line[120], a[40] = "", b[40] = "";
    int x, y, x2, y2, n;

    if((int32_t)(sim_millis() - script_until) < 0) return;
    if(drag_x || drag_y) {              /* finish a drag before letting go */
        sim.touch_x = drag_x;
        sim.touch_y = drag_y;
        drag_x = drag_y = 0;
        script_until = sim_millis() + 120;
        return;
    }
    if(releasing) {
        sim.touching = sim.button_a = sim.button_b = releasing = false;
        script_until = sim_millis() + 120;
        return;
    }
    do {
        if(!fgets(line, sizeof line, script)) {
            printf("%d problem(s)\n", failures);
            quit = true;
            return;
        }
        line[strcspn(line, "\r\n")] = 0;
    } while(!line[0] || line[0] == '#');

    if(sscanf(line, "wait %d", &n) == 1) script_until = sim_millis() + n;
    else if(sscanf(line, "turn %39s", a) == 1) {
        static const char *names[] = {"upright", "left", "right", "back", "down"};
        for(int i = 0; i < 5; i++) if(!strcmp(a, names[i])) sim.face = i;
    }
    else if(sscanf(line, "tap %d %d", &x, &y) == 2) {
        sim.touch_x = x, sim.touch_y = y;
        sim.touching = releasing = true;
        script_until = sim_millis() + 120;
    }
    else if(sscanf(line, "drag %d %d %d %d", &x, &y, &x2, &y2) == 4) {
        sim.touch_x = x, sim.touch_y = y, drag_x = x2, drag_y = y2;
        sim.touching = releasing = true;
        script_until = sim_millis() + 120;
    }
    else if(sscanf(line, "press %39s", a) == 1) {
        if(!strcmp(a, "a")) sim.button_a = true;
        if(!strcmp(a, "b")) sim.button_b = true;
        if(!strcmp(a, "power")) sim.power_presses++;
        releasing = true;
        script_until = sim_millis() + 120;
    }
    else if(sscanf(line, "battery %d", &n) == 1) sim.battery = n;
    else if(!strcmp(line, "restart")) {
        renode_restart();               /* only the firmware can restart in the middle of a script */
        started = sim.screen_on = false;
    }
    else if(sscanf(line, "missing %39s", a) == 1) {
        sim.parts.touch = !strstr(a, "touch");
        sim.parts.motion = !strstr(a, "motion");
        sim.parts.battery = !strstr(a, "battery");
        sim.parts.vibration = !strstr(a, "vibration");
        sim.parts.clock = !strstr(a, "clock");
    }
    else if(sscanf(line, "dock %39s", a) == 1) sim.docked = !strcmp(a, "on");
    else if(sscanf(line, "shot %39s", a) == 1) save(a, sim.panel, CUBE_SCREEN, CUBE_SCREEN);
    else if(sscanf(line, "window %39s", a) == 1) save(a, pixels, WIDTH, HEIGHT);
    else if(sscanf(line, "expect screen %39s", b) == 1) check(line, sim.screen_on == !strcmp(b, "on"));
    else if(sscanf(line, "expect beeps %39s", b) == 1) {
        if(strcmp(b, "any")) check(line, (beeps > 0) == !strcmp(b, "yes"));
        beeps = 0;
    }
    else if(sscanf(line, "expect brightness %d", &n) == 1) check(line, sim.brightness == n);
    else if(sscanf(line, "expect vibrations %d", &n) == 1) {
        check(line, sim.vibrations == n);
        if(sim.vibrations != n) printf("     counted %d\n", sim.vibrations);
        sim.vibrations = 0;
    }
    else check(line, false);
}

static void set_clock(void)
{
    SYSTEMTIME t;
    GetLocalTime(&t);
    cube_time_t c = {t.wYear, (uint8_t)t.wMonth, (uint8_t)t.wDay, (uint8_t)t.wHour, (uint8_t)t.wMinute, (uint8_t)t.wSecond};
    if(script) c = (cube_time_t){2026, 12, 26, 22, 46, 40};
    cube_set_time(&c);
}

int main(int argc, char **argv)
{
    for(int i = 1; i < argc; i++) {
        const char *next = i + 1 < argc ? argv[i + 1] : "";
        if(!strcmp(argv[i], "--firmware")) firmware = true;
        if(!strcmp(argv[i], "--out")) out = next;
        if(!strcmp(argv[i], "--script")) {
            script = fopen(next, "r");
            if(!script) return printf("Can't open %s\n", next), 1;
        }
        if(!strcmp(argv[i], "--missing")) {
            sim.parts.touch = !strstr(next, "touch");
            sim.parts.motion = !strstr(next, "motion");
            sim.parts.battery = !strstr(next, "battery");
            sim.parts.vibration = !strstr(next, "vibration");
            sim.parts.clock = !strstr(next, "clock");
        }
    }
    setvbuf(stdout, NULL, _IONBF, 0);
    timeBeginPeriod(1);
    lv_init();
    lv_tick_set_cb(sim_millis);
    set_clock();

    if(firmware) renode_start(FIRMWARE_ROOT);
    else local_start();                 /* the cube's own screen must be LVGL's main one */

    lv_display_t *main_display = lv_display_get_default();
    lv_display_t *d = lv_display_create(WIDTH, HEIGHT);
    lv_display_set_color_format(d, LV_COLOR_FORMAT_RGB565);
    lv_display_set_buffers(d, pixels, NULL, sizeof pixels, LV_DISPLAY_RENDER_MODE_DIRECT);
    lv_display_set_flush_cb(d, flush);
    lv_indev_t *mouse = lv_indev_create();
    lv_indev_set_type(mouse, LV_INDEV_TYPE_POINTER);
    lv_indev_set_read_cb(mouse, read_mouse);
    lv_indev_set_display(mouse, d);
    lv_display_set_default(d);
    view_create(firmware ? "Real STM32 program" : "Quick simulator", firmware);
    if(main_display) lv_display_set_default(main_display);

    if(!script) {
        WNDCLASSW c = {.lpfnWndProc = on_message, .hInstance = GetModuleHandleW(NULL), .lpszClassName = L"DeskCube",
                       .hCursor = LoadCursorW(NULL, (LPCWSTR)IDC_ARROW)};
        RegisterClassW(&c);
        DWORD style = WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX;
        RECT r = {0, 0, WIDTH, HEIGHT};
        AdjustWindowRect(&r, style, FALSE);
        window = CreateWindowW(c.lpszClassName, L"Desk cube simulator", style, CW_USEDEFAULT, CW_USEDEFAULT, r.right - r.left,
                               r.bottom - r.top, NULL, NULL, c.hInstance, NULL);
        ShowWindow(window, SW_SHOW);
    }
    while(!quit) {
        MSG m;
        while(PeekMessageW(&m, NULL, 0, 0, PM_REMOVE)) {
            TranslateMessage(&m);
            DispatchMessageW(&m);
        }
        if(firmware) renode_step();
        else local_step();
        static bool was_beeping;
        if(sim.buzzer && !was_beeping) beeps++;
        was_beeping = sim.buzzer;
        view_step();
        lv_timer_handler();
        started |= sim.screen_on;           /* scripts begin once the cube has started */
        if(script && started) run_script();
        if(script && !firmware) virtual_ms += 5;
        else Sleep(5);
    }
    return failures ? 1 : 0;
}
