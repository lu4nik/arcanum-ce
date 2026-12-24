#include "ui/save_sync_ui.h"

#include <stdio.h>

#include <SDL3/SDL.h>

#include "game/hrp.h"
#include "game/mes.h"
#include "tig/art.h"
#include "tig/color.h"
#include "tig/core.h"
#include "tig/font.h"
#include "tig/message.h"
#include "tig/rect.h"
#include "tig/timer.h"
#include "tig/window.h"

// A usual pass is over sooner and shows nothing.
#define SAVE_SYNC_UI_DELAY 400
#define SAVE_SYNC_UI_INTERVAL 33

#define SAVE_SYNC_UI_WIDTH 400
#define SAVE_SYNC_UI_HEIGHT 96
#define SAVE_SYNC_UI_MARGIN 16
#define SAVE_SYNC_UI_BAR_Y 42
#define SAVE_SYNC_UI_BAR_HEIGHT 10
#define SAVE_SYNC_UI_FONT 229

typedef enum SaveSyncUiText {
    SAVE_SYNC_UI_TEXT_TITLE,
    SAVE_SYNC_UI_TEXT_SKIP,
    SAVE_SYNC_UI_TEXT_STOPPING,
    SAVE_SYNC_UI_TEXT_COUNT,
} SaveSyncUiText;

static bool save_sync_ui_message_filter(TigMessage* msg);
static void save_sync_ui_open(void);
static void save_sync_ui_close(void);
static void save_sync_ui_draw(int done, int total);

// options_ui.mes 292-294. A translation may not have them yet.
static const char* const save_sync_ui_default_text[SAVE_SYNC_UI_TEXT_COUNT] = {
    "Syncing saves",
    "Esc: skip, the rest will be synced later",
    "Stopping after this save...",
};

static char save_sync_ui_text[SAVE_SYNC_UI_TEXT_COUNT][128];
static tig_window_handle_t save_sync_ui_window = TIG_WINDOW_HANDLE_INVALID;
static tig_font_handle_t save_sync_ui_font;
static bool save_sync_ui_started;
static bool save_sync_ui_opened;
static bool save_sync_ui_stopping;
static bool save_sync_ui_quit;
static tig_timestamp_t save_sync_ui_start_time;
static tig_timestamp_t save_sync_ui_draw_time;

bool save_sync_ui_wait(int done, int total, bool finished)
{
    TigMessage msg;

    if (finished) {
        save_sync_ui_close();
        return true;
    }

    if (!save_sync_ui_started) {
        save_sync_ui_started = true;
        save_sync_ui_stopping = false;
        save_sync_ui_quit = false;
        tig_timer_now(&save_sync_ui_start_time);
    }

    if (!save_sync_ui_opened) {
        if (tig_timer_elapsed(save_sync_ui_start_time) < SAVE_SYNC_UI_DELAY) {
            return true;
        }
        save_sync_ui_open();
        save_sync_ui_draw_time = save_sync_ui_start_time;
    }

    if (tig_timer_elapsed(save_sync_ui_draw_time) < SAVE_SYNC_UI_INTERVAL) {
        return !save_sync_ui_stopping;
    }
    tig_timer_now(&save_sync_ui_draw_time);

    tig_ping();

    // All of it ends in `save_sync_ui_message_filter`.
    while (tig_message_dequeue(&msg) == TIG_OK) {
    }

    save_sync_ui_draw(done, total);
    tig_window_display();

    return !save_sync_ui_stopping;
}

bool save_sync_ui_message_filter(TigMessage* msg)
{
    switch (msg->type) {
    case TIG_MESSAGE_QUIT:
        save_sync_ui_quit = true;
        save_sync_ui_stopping = true;
        break;
    case TIG_MESSAGE_KEYBOARD:
        // On release, as the menus do: they would take it as their own
        // otherwise.
        if (!msg->data.keyboard.pressed
            && msg->data.keyboard.scancode == SDL_SCANCODE_ESCAPE) {
            save_sync_ui_stopping = true;
        }
        break;
    default:
        break;
    }

    return true;
}

void save_sync_ui_open(void)
{
    TigWindowData window_data = { 0 };
    TigFont font = { 0 };
    MesFileEntry mes_file_entry;
    mes_file_handle_t mes_file;
    int index;

    save_sync_ui_opened = true;

    for (index = 0; index < SAVE_SYNC_UI_TEXT_COUNT; index++) {
        SDL_strlcpy(save_sync_ui_text[index], save_sync_ui_default_text[index], sizeof(save_sync_ui_text[index]));
    }

    if (mes_load("mes\\options_ui.mes", &mes_file)) {
        for (index = 0; index < SAVE_SYNC_UI_TEXT_COUNT; index++) {
            mes_file_entry.num = 292 + index;
            if (mes_search(mes_file, &mes_file_entry)) {
                SDL_strlcpy(save_sync_ui_text[index], mes_file_entry.str, sizeof(save_sync_ui_text[index]));
            }
        }
        mes_unload(mes_file);
    }

    window_data.flags = TIG_WINDOW_ALWAYS_ON_TOP | TIG_WINDOW_MODAL;
    window_data.message_filter = save_sync_ui_message_filter;
    window_data.rect.x = (hrp_iso_window_width_get() - SAVE_SYNC_UI_WIDTH) / 2;
    window_data.rect.y = (hrp_iso_window_height_get() - SAVE_SYNC_UI_HEIGHT) / 2;
    window_data.rect.width = SAVE_SYNC_UI_WIDTH;
    window_data.rect.height = SAVE_SYNC_UI_HEIGHT;
    if (tig_window_create(&window_data, &save_sync_ui_window) != TIG_OK) {
        save_sync_ui_window = TIG_WINDOW_HANDLE_INVALID;
        return;
    }

    tig_art_interface_id_create(SAVE_SYNC_UI_FONT, 0, 0, 0, &(font.art_id));
    font.color = tig_color_make(250, 250, 250);
    tig_font_create(&font, &save_sync_ui_font);
}

void save_sync_ui_close(void)
{
    if (save_sync_ui_window != TIG_WINDOW_HANDLE_INVALID) {
        tig_font_destroy(save_sync_ui_font);
        tig_window_destroy(save_sync_ui_window);
        save_sync_ui_window = TIG_WINDOW_HANDLE_INVALID;
        tig_window_invalidate_rect(NULL);
        tig_window_display();
    }

    save_sync_ui_started = false;
    save_sync_ui_opened = false;

    // For the menu, which asks before leaving.
    if (save_sync_ui_quit) {
        save_sync_ui_quit = false;
        tig_message_post_quit(0);
    }
}

static void save_sync_ui_write(const char* str, int y)
{
    TigFont font = { 0 };
    TigRect rect;

    font.str = str;
    tig_font_measure(&font);

    rect.x = SDL_max((SAVE_SYNC_UI_WIDTH - font.width) / 2, 4);
    rect.y = y;
    rect.width = SAVE_SYNC_UI_WIDTH - rect.x - 4;
    rect.height = font.height;
    tig_window_text_write(save_sync_ui_window, str, &rect);
}

void save_sync_ui_draw(int done, int total)
{
    TigRect rect = { 0, 0, SAVE_SYNC_UI_WIDTH, SAVE_SYNC_UI_HEIGHT };
    char str[192];

    if (save_sync_ui_window == TIG_WINDOW_HANDLE_INVALID) {
        return;
    }

    tig_window_fill(save_sync_ui_window, &rect, tig_color_make(20, 16, 12));
    tig_window_box(save_sync_ui_window, &rect, tig_color_make(150, 120, 70));

    rect.x = SAVE_SYNC_UI_MARGIN;
    rect.y = SAVE_SYNC_UI_BAR_Y;
    rect.width = SAVE_SYNC_UI_WIDTH - 2 * SAVE_SYNC_UI_MARGIN;
    rect.height = SAVE_SYNC_UI_BAR_HEIGHT;
    tig_window_box(save_sync_ui_window, &rect, tig_color_make(150, 120, 70));

    if (total > 0) {
        rect.x += 2;
        rect.y += 2;
        rect.width = (rect.width - 4) * done / total;
        rect.height -= 4;
        if (rect.width > 0) {
            tig_window_fill(save_sync_ui_window, &rect, tig_color_make(210, 170, 90));
        }
        snprintf(str, sizeof(str), "%s: %d / %d", save_sync_ui_text[SAVE_SYNC_UI_TEXT_TITLE], done, total);
    } else {
        snprintf(str, sizeof(str), "%s...", save_sync_ui_text[SAVE_SYNC_UI_TEXT_TITLE]);
    }

    tig_font_push(save_sync_ui_font);
    save_sync_ui_write(str, 14);
    save_sync_ui_write(save_sync_ui_text[save_sync_ui_stopping ? SAVE_SYNC_UI_TEXT_STOPPING : SAVE_SYNC_UI_TEXT_SKIP], 64);
    tig_font_pop();
}
