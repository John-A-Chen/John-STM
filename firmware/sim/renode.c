/* Runs the STM32 program in Renode and connects this window to it. See renode/DeskCube.cs for the other end. */
#include "sim.h"
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <stdio.h>
#include <string.h>

#define PORT 5475

static SOCKET sock = INVALID_SOCKET;
static uint8_t in[1 << 20];
static int in_count;
static uint8_t restarts;

#pragma pack(push, 1)
typedef struct {
    uint8_t start;                      /* 'I' */
    uint8_t keys;                       /* 1 = A, 2 = B, 4 = dock, 8 = finger down */
    uint8_t presses, restarts, missing, battery;
    uint16_t battery_mv;
    int16_t ax, ay, az;
    uint16_t x, y;
} inputs_t;
#pragma pack(pop)

void renode_start(const char *root)
{
    char line[2048];
    WSADATA w;
    WSAStartup(MAKEWORD(2, 2), &w);

    /* Renode closes with this window. */
    HANDLE job = CreateJobObjectW(NULL, NULL);
    JOBOBJECT_EXTENDED_LIMIT_INFORMATION limit = {.BasicLimitInformation.LimitFlags = JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE};
    SetInformationJobObject(job, JobObjectExtendedLimitInformation, &limit, sizeof limit);

    /* Paths are relative because Renode's scripts can't handle a space in a folder name. */
    snprintf(line, sizeof line, "\"%s/packages/renode/renode_1.17.1-portable/renode.exe\" --plain --disable-gui --port -1 -e \"include @renode/cube.resc\"", root);
    char log[1024];
    snprintf(log, sizeof log, "%s/build/renode.log", root);
    SECURITY_ATTRIBUTES share = {.nLength = sizeof share, .bInheritHandle = TRUE};
    HANDLE file = CreateFileA(log, GENERIC_WRITE, FILE_SHARE_READ, &share, CREATE_ALWAYS, 0, NULL);
    STARTUPINFOA si = {.cb = sizeof si, .dwFlags = STARTF_USESTDHANDLES, .hStdOutput = file, .hStdError = file};
    PROCESS_INFORMATION pi;
    if(!CreateProcessA(NULL, line, NULL, NULL, TRUE, CREATE_SUSPENDED | CREATE_NO_WINDOW, NULL, root, &si, &pi)) {
        printf("Can't start Renode: %s\n", line);
        return;
    }
    AssignProcessToJobObject(job, pi.hProcess);
    ResumeThread(pi.hThread);
}

void renode_restart(void) { restarts++; }

static int length_needed(void)
{
    if(in_count < 1) return 1;
    if(in[0] == 'S') return 5;
    if(in_count < 9) return 9;
    const uint16_t *r = (const uint16_t *)(in + 1);
    return 9 + r[2] * r[3] * 2;
}

static void handle(void)
{
    if(in[0] == 'S') {
        sim.screen_on = in[1];
        sim.brightness = in[2];
        sim.buzzer = in[3];
        sim.vibrations += in[4];
        return;
    }
    const uint16_t *r = (const uint16_t *)(in + 1);
    for(int y = 0; y < r[3]; y++)
        for(int x = 0; x < r[2]; x++) {
            const uint8_t *p = in + 9 + (y * r[2] + x) * 2;
            sim.panel[(r[1] + y) * CUBE_SCREEN + r[0] + x] = p[0] << 8 | p[1];
        }
    sim.panel_changed = true;
}

void renode_step(void)
{
    static uint32_t retry;
    static inputs_t sent;

    if(sock == INVALID_SOCKET) {
        if(GetTickCount() < retry) return;
        retry = GetTickCount() + 250;
        SOCKET s = socket(AF_INET, SOCK_STREAM, 0);
        struct sockaddr_in a = {.sin_family = AF_INET, .sin_port = htons(PORT)};
        a.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
        u_long yes = 1;
        ioctlsocket(s, FIONBIO, &yes);
        connect(s, (struct sockaddr *)&a, sizeof a);
        fd_set ready;
        FD_ZERO(&ready);
        FD_SET(s, &ready);
        struct timeval wait = {0, 50000};
        if(select(0, NULL, &ready, NULL, &wait) != 1) {
            closesocket(s);
            return;
        }
        sock = s;
        memset(&sent, 0, sizeof sent);
        in_count = 0;
        sim.connected = true;
    }

    inputs_t i = {.start = 'I', .presses = sim.power_presses, .restarts = restarts, .battery = (uint8_t)sim.battery,
                  .battery_mv = sim_battery_mv(), .x = (uint16_t)sim.touch_x, .y = (uint16_t)sim.touch_y};
    i.keys = sim.button_a | sim.button_b << 1 | sim.docked << 2 | sim.touching << 3;
    i.missing = !sim.parts.touch | !sim.parts.motion << 1 | !sim.parts.battery << 2 | !sim.parts.vibration << 3 | !sim.parts.clock << 4;
    sim_gravity(&i.ax, &i.ay, &i.az);
    if(memcmp(&i, &sent, sizeof i) && send(sock, (char *)&i, sizeof i, 0) == sizeof i) sent = i;

    for(;;) {
        int need = length_needed();
        if(in_count == need && need > 1) {
            handle();
            in_count = 0;
            continue;
        }
        int n = recv(sock, (char *)in + in_count, need - in_count, 0);
        if(n > 0) in_count += n;
        else {
            if(n == 0 || WSAGetLastError() != WSAEWOULDBLOCK) {
                closesocket(sock);
                sock = INVALID_SOCKET;
                sim.connected = sim.screen_on = false;
            }
            return;
        }
    }
}
