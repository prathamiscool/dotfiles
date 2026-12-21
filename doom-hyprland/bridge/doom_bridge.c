#include <SDL.h>
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef int (*poll_fn_t)(SDL_Event *);
static poll_fn_t real_poll = NULL;

static int bridge_fd = -2;
static Uint32 last_window_id = 1;

#define RING_CAP 262144
static unsigned char ring[RING_CAP];
static size_t r_head = 0;
static size_t r_tail = 0;

static void init_bridge(void) {
    if (!real_poll) {
        real_poll = (poll_fn_t)dlsym(RTLD_NEXT, "SDL_PollEvent");
    }
    if (bridge_fd == -2) {
        const char *s = getenv("DOOM_BRIDGE_FD");
        if (s && *s) {
            bridge_fd = atoi(s);
            if (bridge_fd >= 0) {
                int fl = fcntl(bridge_fd, F_GETFL, 0);
                if (fl >= 0) fcntl(bridge_fd, F_SETFL, fl | O_NONBLOCK);
            }
        } else {
            bridge_fd = -1;
        }
    }
}

static size_t ring_used(void) {
    return (r_tail - r_head) & (RING_CAP - 1);
}

static size_t ring_free(void) {
    return RING_CAP - 1 - ring_used();
}

static void pump_fd(void) {
    if (bridge_fd < 0) return;
    unsigned char buf[4096];
    for (;;) {
        size_t avail = ring_free();
        if (avail == 0) break;
        size_t to_read = avail < sizeof(buf) ? avail : sizeof(buf);
        ssize_t n = read(bridge_fd, buf, to_read);
        if (n > 0) {
            for (ssize_t i = 0; i < n; i++) {
                ring[r_tail] = buf[i];
                r_tail = (r_tail + 1) & (RING_CAP - 1);
            }
        } else {
            if (n < 0 && (errno == EAGAIN || errno == EWOULDBLOCK || errno == EINTR)) {
                break;
            }
            if (n == 0) {
                close(bridge_fd);
                bridge_fd = -1;
            }
            break;
        }
    }
}

static SDL_Keycode audio_digit_to_sdlk(unsigned char d) {
    if (d == '0') return SDLK_KP_0;
    if (d >= '1' && d <= '9') return (SDL_Keycode)(SDLK_KP_1 + (d - '1'));
    return SDLK_KP_0;
}

static int pop_event_from_ring(SDL_Event *ev) {
    size_t used = ring_used();
    if (used == 0) return 0;

    unsigned char b0 = ring[r_head];
    // 0x1E <digit>: live audio energy control event delivered even when GUICapture==0
    if (b0 == 0x1E) {
        if (used < 2) return 0;
        unsigned char d = ring[(r_head + 1) & (RING_CAP - 1)];
        r_head = (r_head + 2) & (RING_CAP - 1);
        memset(ev, 0, sizeof(*ev));
        ev->type = SDL_KEYDOWN;
        ev->key.windowID = last_window_id;
        ev->key.state = SDL_PRESSED;
        ev->key.keysym.sym = audio_digit_to_sdlk(d);
        return 1;
    }

    size_t seq_len = 1;
    if ((b0 & 0x80) == 0x00) seq_len = 1;
    else if ((b0 & 0xE0) == 0xC0) seq_len = 2;
    else if ((b0 & 0xF0) == 0xE0) seq_len = 3;
    else if ((b0 & 0xF8) == 0xF0) seq_len = 4;
    else {
        r_head = (r_head + 1) & (RING_CAP - 1);
        return -1;
    }

    if (used < seq_len) return 0;
    if (seq_len == 4) {
        r_head = (r_head + 4) & (RING_CAP - 1);
        return -1;
    }

    char utf8[SDL_TEXTINPUTEVENT_TEXT_SIZE];
    memset(utf8, 0, sizeof(utf8));
    for (size_t i = 0; i < seq_len && i < SDL_TEXTINPUTEVENT_TEXT_SIZE - 1; i++) {
        utf8[i] = (char)ring[(r_head + i) & (RING_CAP - 1)];
    }
    r_head = (r_head + seq_len) & (RING_CAP - 1);

    memset(ev, 0, sizeof(*ev));
    ev->type = SDL_TEXTINPUT;
    ev->text.windowID = last_window_id;
    memcpy(ev->text.text, utf8, sizeof(utf8));
    return 1;
}

static int injected_batch = 0;

int SDL_PollEvent(SDL_Event *event) {
    init_bridge();
    pump_fd();

    // Cap per-poll batch strictly below Doom's D_PostEvent queue (~128 events/tic)
    // so long bridge frames (video rows / dir catalogs) never overflow or drop ETX.
    if (event && injected_batch < 96) {
        while (ring_used() > 0) {
            int res = pop_event_from_ring(event);
            if (res == 1) {
                injected_batch++;
                return 1;
            }
            if (res == 0) break;
        }
    }

    int rc = real_poll ? real_poll(event) : 0;
    if (rc == 0) {
        injected_batch = 0;
    }
    if (rc > 0 && event) {
        if (event->type == SDL_KEYDOWN || event->type == SDL_KEYUP) {
            if (event->key.windowID) last_window_id = event->key.windowID;
        } else if (event->type == SDL_WINDOWEVENT) {
            if (event->window.windowID) last_window_id = event->window.windowID;
        } else if (event->type == SDL_MOUSEMOTION) {
            if (event->motion.windowID) last_window_id = event->motion.windowID;
        }
    }
    return rc;
}
