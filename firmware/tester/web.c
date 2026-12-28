/* The cube without a window. serve.py runs this and shows it in a browser.
 *
 * Commands come in on stdin, one per line. Pictures and readings go out on stdout as
 * a letter, a 4-byte length and the data. Anything the UI prints goes to stderr. */
#include "../sim/sim.h"
#include "lvgl.h"
#include "src/core/lv_obj_class_private.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#ifdef _WIN32
#include <windows.h>
#include <fcntl.h>
#include <io.h>
#define dup _dup
#define dup2 _dup2
#define fdopen _fdopen
static CRITICAL_SECTION lock;
#define LOCK() EnterCriticalSection(&lock)
#define UNLOCK() LeaveCriticalSection(&lock)
#define LOCK_INIT() InitializeCriticalSection(&lock)
#define NAP(ms) Sleep(ms)
static double real_ms(void)
{
    LARGE_INTEGER n, f;
    QueryPerformanceCounter(&n);
    QueryPerformanceFrequency(&f);
    return n.QuadPart * 1000.0 / f.QuadPart;
}
#else
#include <pthread.h>
#include <time.h>
#include <unistd.h>
static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
#define LOCK() pthread_mutex_lock(&lock)
#define UNLOCK() pthread_mutex_unlock(&lock)
#define LOCK_INIT() ((void)0)
#define NAP(ms) usleep((ms) * 1000)
static double real_ms(void)
{
    struct timespec t;
    clock_gettime(CLOCK_MONOTONIC, &t);
    return t.tv_sec * 1000.0 + t.tv_nsec / 1e6;
}
#endif

sim_t sim = {.face = FACE_UPRIGHT, .battery = 76, .parts = {true, true, true, true, true}, .brightness = 60};

static FILE *out;
static double cube_ms, last_real;
static int speed = 1;

#define QUEUE 256
static char queue[QUEUE][80];
static int head, tail;

uint32_t sim_millis(void) { return (uint32_t)cube_ms; }

void sim_gravity(int16_t *x, int16_t *y, int16_t *z)
{
    *x = sim.face == FACE_LEFT ? 1000 : sim.face == FACE_RIGHT ? -1000 : 0;
    *y = sim.face == FACE_UPRIGHT ? 1000 : 0;
    *z = sim.face == FACE_UP ? 1000 : sim.face == FACE_DOWN ? -1000 : 0;
}

/* Rough curve for a lithium cell: 3.2 V empty, 4.2 V full. */
uint16_t sim_battery_mv(void) { return sim.battery < 5 ? 3200 + sim.battery * 60 : 3500 + (sim.battery - 5) * 700 / 95; }

static void put(char type, const void *data, uint32_t size)
{
    unsigned char h[5] = {type, size & 255, size >> 8 & 255, size >> 16 & 255, size >> 24};
    fwrite(h, 1, 5, out);
    fwrite(data, 1, size, out);
    if(fflush(out)) exit(0);            /* the server has gone */
}

/* ---- What is under the pointer ---- */

static lv_obj_t *find(lv_obj_t *o, int x, int y)
{
    lv_area_t a;
    if(lv_obj_is_hidden(o)) return NULL;
    for(int i = (int)lv_obj_get_child_count(o) - 1; i >= 0; i--) {
        lv_obj_t *c = find(lv_obj_get_child(o, i), x, y);
        if(c) return c;
    }
    lv_obj_get_coords(o, &a);
    return x >= a.x1 && x <= a.x2 && y >= a.y1 && y <= a.y2 ? o : NULL;
}

static void look(int x, int y)
{
    char s[600], text[200] = "";
    lv_obj_t *o = find(lv_layer_top(), x, y);
    if(!o || o == lv_layer_top()) o = find(lv_screen_active(), x, y);
    if(!o) return;
    if(lv_obj_check_type(o, &lv_label_class)) {
        int n = 0;
        for(const char *p = lv_label_get_text(o); *p && n < 180; p++) {
            if(*p == '"' || *p == '\\') text[n++] = '\\';
            text[n++] = (unsigned char)*p < 32 ? ' ' : *p;
        }
        text[n] = 0;
    }
    lv_area_t a;
    lv_obj_get_coords(o, &a);
    int depth = 0;
    for(lv_obj_t *p = lv_obj_get_parent(o); p; p = lv_obj_get_parent(p)) depth++;
    const char *name = lv_obj_get_class(o)->name;
    int size = snprintf(s, sizeof s, "{\"kind\":\"%s\",\"x\":%d,\"y\":%d,\"w\":%d,\"h\":%d,\"depth\":%d,\"text\":\"%s\"}", name ? name : "object",
                        (int)a.x1, (int)a.y1, (int)lv_area_get_width(&a), (int)lv_area_get_height(&a), depth, text);
    put('I', s, size);
}

/* ---- Commands ---- */

static void run(const char *line)
{
    int a, b;
    if(sscanf(line, "touch %d %d", &a, &b) == 2) {
        sim.touch_x = LV_CLAMP(0, a, CUBE_SCREEN - 1);
        sim.touch_y = LV_CLAMP(0, b, CUBE_SCREEN - 1);
        sim.touching = true;
    }
    else if(!strncmp(line, "up", 2)) sim.touching = false;
    else if(sscanf(line, "face %d", &a) == 1 && a >= 0 && a < FACE_UNKNOWN) sim.face = a;
    else if(sscanf(line, "a %d", &a) == 1) sim.button_a = a;
    else if(sscanf(line, "b %d", &a) == 1) sim.button_b = a;
    else if(!strncmp(line, "power", 5)) sim.power_presses++;
    else if(sscanf(line, "battery %d", &a) == 1) sim.battery = LV_CLAMP(0, a, 100);
    else if(sscanf(line, "dock %d", &a) == 1) sim.docked = a;
    else if(sscanf(line, "speed %d", &a) == 1) speed = LV_CLAMP(1, a, 600);
    else if(sscanf(line, "look %d %d", &a, &b) == 2) look(a, b);
    else if(!strncmp(line, "clock ", 6)) {
        int y, mo, d, h, mi, s;
        if(sscanf(line + 6, "%d %d %d %d %d %d", &y, &mo, &d, &h, &mi, &s) == 6) {
            cube_time_t t = {(uint16_t)y, (uint8_t)mo, (uint8_t)d, (uint8_t)h, (uint8_t)mi, (uint8_t)s};
            cube_set_time(&t);
        }
    }
}

#ifdef _WIN32
static DWORD WINAPI reader(LPVOID x)
#else
static void *reader(void *x)
#endif
{
    char line[80];
    (void)x;
    while(fgets(line, sizeof line, stdin)) {
        for(;;) {
            LOCK();
            bool room = (head + 1) % QUEUE != tail;
            if(room) {
                strcpy(queue[head], line);
                head = (head + 1) % QUEUE;
            }
            UNLOCK();
            if(room) break;
            NAP(2);
        }
    }
    exit(0);
    return 0;
}

/* One command each time round, so a quick tap is still seen as down and then up. */
static void next_command(void)
{
    char line[80] = "";
    LOCK();
    if(head != tail) {
        strcpy(line, queue[tail]);
        tail = (tail + 1) % QUEUE;
    }
    UNLOCK();
    if(line[0]) run(line);
}

static void send_state(int drawn)
{
    static char last[300];
    static double sent;
    char s[300];
    lv_mem_monitor_t m;
    lv_mem_monitor(&m);
    int n = snprintf(s, sizeof s, "{\"on\":%s,\"brightness\":%d,\"buzzer\":%s,\"vibrations\":%d,\"memory\":%u,\"peak\":%u,\"drawn\":%d}",
                     sim.screen_on ? "true" : "false", sim.brightness, sim.buzzer ? "true" : "false", sim.vibrations,
                     (unsigned)(m.total_size - m.free_size), (unsigned)m.max_used, drawn);
    double now = real_ms();
    if(strcmp(s, last) ? now - sent < 40 : now - sent < 500) return;
    strcpy(last, s);
    sent = now;
    put('S', s, n);
}

int main(int argc, char **argv)
{
    for(int i = 1; i + 1 < argc; i++) {
        if(strcmp(argv[i], "--missing")) continue;
        sim.parts.touch = !strstr(argv[i + 1], "touch");
        sim.parts.motion = !strstr(argv[i + 1], "motion");
        sim.parts.battery = !strstr(argv[i + 1], "battery");
        sim.parts.vibration = !strstr(argv[i + 1], "vibration");
        sim.parts.clock = !strstr(argv[i + 1], "clock");
    }
    LOCK_INIT();
    out = fdopen(dup(1), "wb");
    dup2(2, 1);                         /* printf in the UI now shows up in the log */
    setvbuf(stdout, NULL, _IONBF, 0);
    setvbuf(stderr, NULL, _IONBF, 0);
#ifdef _WIN32
    _setmode(_fileno(out), _O_BINARY);
    timeBeginPeriod(1);
    CreateThread(NULL, 0, reader, NULL, 0, NULL);
#else
    pthread_t t;
    pthread_create(&t, NULL, reader, NULL);
#endif

    last_real = real_ms();
    lv_init();
    lv_tick_set_cb(sim_millis);
    for(int i = 0; i < 40; i++) {       /* the first commands set the time and battery */
        next_command();
        NAP(1);
    }
    local_start();

    double last_frame = 0;
    int drawn = 0;
    for(;;) {
        double now = real_ms();
        cube_ms += (now - last_real) * speed;
        last_real = now;
        next_command();
        local_step();
        lv_timer_handler();
        if(sim.panel_changed && now - last_frame >= 15) {
            sim.panel_changed = false;
            last_frame = now;
            drawn++;
            put('F', sim.panel, sizeof sim.panel);
        }
        send_state(drawn);
        NAP(4);
    }
}
