#include "game/save_sync.h"

#include <stdarg.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <SDL3/SDL.h>

#ifdef _WIN32
#include <windows.h>

#include <sys/utime.h>
#else
#include <utime.h>
#endif

#include "tig/compat.h"

// A save slot is four files: SlotNNNN<name>.gsi, SlotNNNN.bmp, SlotNNNN.tfaf
// and SlotNNNN.tfai. They only make sense together, while the program that
// carries the shared folder moves files one by one and in any order. So:
//
// - Next to a slot the shared folder has SlotNNNN.sync, written last, with a
//   hash of the four files. A slot whose files do not match it has not fully
//   arrived yet and is left alone until it has.
// - Save/savesync.tsv remembers the hash each slot had when both sides were
//   last equal. If only one side differs from it, that side is newer and
//   replaces the other. If both differ, two saves were made under one number:
//   the own one moves to a free number and both are kept. For the quick save
//   and autosaves, which have no numbers, the newer one wins.
// - An own slot replaced by the other computer's one, and either side of a
//   lost quick save/autosave, goes to Save/sync-backup first.
// - Deleting is not passed on: a slot deleted here stays in the shared folder
//   and is not brought back.

#define SAVE_SYNC_PATH 1024
#define SAVE_SYNC_NAME 256
#define SAVE_SYNC_KEY 8
#define SAVE_SYNC_BACKUPS 20

#define SAVE_SYNC_STATE_FILE "savesync.tsv"
#define SAVE_SYNC_BACKUP_DIR "sync-backup"
#define SAVE_SYNC_TMP_PREFIX "~sync"

typedef enum SaveSyncFile {
    SAVE_SYNC_BMP,
    SAVE_SYNC_TFAF,
    SAVE_SYNC_TFAI,
    SAVE_SYNC_GSI, // last: the save list goes by .gsi files
    SAVE_SYNC_FILE_COUNT,
} SaveSyncFile;

static const char* const save_sync_ext[SAVE_SYNC_FILE_COUNT] = { ".bmp", ".tfaf", ".tfai", ".gsi" };

typedef struct SaveSyncSlot {
    char key[SAVE_SYNC_KEY + 1];
    char names[SAVE_SYNC_FILE_COUNT][SAVE_SYNC_NAME];
    SDL_Time gsi_time;
    bool has_manifest;
    Uint64 manifest_hash;
} SaveSyncSlot;

typedef struct SaveSyncList {
    char dir[SAVE_SYNC_PATH];
    SaveSyncSlot* slots;
    int count;
    bool failed;
} SaveSyncList;

typedef enum SaveSyncFlag {
    SAVE_SYNC_FLAG_NONE = '-',
    SAVE_SYNC_FLAG_DELETED = 'D', // deleted here, still in the shared folder
    SAVE_SYNC_FLAG_SENDING = 'S', // interrupted while writing the shared folder
    SAVE_SYNC_FLAG_RECEIVING = 'R', // interrupted while writing the save folder
} SaveSyncFlag;

typedef struct SaveSyncRow {
    char key[SAVE_SYNC_KEY + 1];
    char flag;
    Uint64 hash;
    Uint64 own_stamp;
    Uint64 shared_stamp;
} SaveSyncRow;

typedef struct SaveSync {
    SaveSyncList own;
    SaveSyncList shared;
    SaveSyncRow* rows;
    int row_count;
    SaveSyncResult result;
} SaveSync;

typedef enum SaveSyncStatus {
    SAVE_SYNC_ABSENT,
    SAVE_SYNC_PARTIAL,
    SAVE_SYNC_READY,
} SaveSyncStatus;

static void (*save_sync_log_func)(const char* str);

// The pass may run on another thread than the one asking about it.
static SDL_AtomicInt save_sync_done;
static SDL_AtomicInt save_sync_total;
static SDL_AtomicInt save_sync_cancelled;

static void save_sync_log(const char* fmt, ...)
{
    char str[2048];
    va_list args;

    if (save_sync_log_func == NULL) {
        return;
    }

    va_start(args, fmt);
    vsnprintf(str, sizeof(str), fmt, args);
    va_end(args);

    save_sync_log_func(str);
}

void save_sync_set_log_func(void (*func)(const char* str))
{
    save_sync_log_func = func;
}

void save_sync_reset(void)
{
    SDL_SetAtomicInt(&save_sync_done, 0);
    SDL_SetAtomicInt(&save_sync_total, 0);
    SDL_SetAtomicInt(&save_sync_cancelled, 0);
}

void save_sync_progress(int* done, int* total)
{
    *done = SDL_GetAtomicInt(&save_sync_done);
    *total = SDL_GetAtomicInt(&save_sync_total);
}

void save_sync_cancel(void)
{
    SDL_SetAtomicInt(&save_sync_cancelled, 1);
}

static bool save_sync_join(char* path, const char* dir, const char* name)
{
    int len = snprintf(path, SAVE_SYNC_PATH, "%s/%s", dir, name);
    return len > 0 && len < SAVE_SYNC_PATH;
}

static bool save_sync_is_dir(const char* path)
{
    SDL_PathInfo info;
    return SDL_GetPathInfo(path, &info) && info.type == SDL_PATHTYPE_DIRECTORY;
}

static bool save_sync_is_file(const char* path)
{
    SDL_PathInfo info;
    return SDL_GetPathInfo(path, &info) && info.type == SDL_PATHTYPE_FILE;
}

static Uint64 save_sync_hash(Uint64 hash, const void* data, size_t size)
{
    const unsigned char* bytes = (const unsigned char*)data;

    // FNV-1a.
    while (size-- != 0) {
        hash = (hash ^ *bytes++) * SDL_UINT64_C(1099511628211);
    }

    return hash;
}

#define SAVE_SYNC_HASH_INIT SDL_UINT64_C(14695981039346656037)

static void save_sync_set_time(const char* path, SDL_Time time)
{
    Sint64 seconds = SDL_NS_TO_SECONDS(time);
#ifdef _WIN32
    wchar_t wpath[SAVE_SYNC_PATH];
    struct __utimbuf64 times;

    if (MultiByteToWideChar(CP_UTF8, 0, path, -1, wpath, SAVE_SYNC_PATH) != 0) {
        times.actime = seconds;
        times.modtime = seconds;
        _wutime64(wpath, &times);
    }
#else
    struct utimbuf times;

    times.actime = (time_t)seconds;
    times.modtime = (time_t)seconds;
    utime(path, &times);
#endif
}

// Copies `src` to `dst` (NULL = only read it), keeps the time and adds the
// content to `hash`.
static bool save_sync_copy(const char* src, const char* dst, Uint64* hash)
{
    static unsigned char buffer[1 << 16];
    SDL_PathInfo info;
    FILE* in;
    FILE* out = NULL;
    size_t size;
    Uint64 total = 0;
    bool success = true;

    if (!SDL_GetPathInfo(src, &info)) {
        return false;
    }

    in = compat_fopen(src, "rb");
    if (in == NULL) {
        return false;
    }

    if (dst != NULL) {
        out = compat_fopen(dst, "wb");
        if (out == NULL) {
            fclose(in);
            return false;
        }
    }

    while ((size = fread(buffer, 1, sizeof(buffer), in)) != 0) {
        total += size;
        *hash = save_sync_hash(*hash, buffer, size);
        if (out != NULL && fwrite(buffer, 1, size, out) != size) {
            success = false;
            break;
        }
    }

    if (ferror(in) || total != info.size) {
        success = false;
    }
    fclose(in);

    // Files are told apart by their sizes too, not only by the joined content.
    *hash = save_sync_hash(*hash, &total, sizeof(total));

    if (out != NULL) {
        if (fclose(out) != 0) {
            success = false;
        }
        if (success) {
            save_sync_set_time(dst, info.modify_time);
        } else {
            SDL_RemovePath(dst);
        }
    }

    return success;
}

// The Mac may hand out decomposed names (и + breve for й), and a name made on
// one system may have characters another one forbids.
static void save_sync_clean_name(char* name)
{
    static const struct {
        const char* from;
        const char* to;
    } pairs[] = {
        { "\xD0\xB8\xCC\x86", "\xD0\xB9" }, // й
        { "\xD0\x98\xCC\x86", "\xD0\x99" }, // Й
        { "\xD1\x96\xCC\x88", "\xD1\x97" }, // ї
        { "\xD0\x86\xCC\x88", "\xD0\x87" }, // Ї
        { "\xD0\xB5\xCC\x88", "\xD1\x91" }, // ё
        { "\xD0\x95\xCC\x88", "\xD0\x81" }, // Ё
        { "\xD1\x83\xCC\x86", "\xD1\x9E" }, // ў
        { "\xD0\xA3\xCC\x86", "\xD0\x8E" }, // Ў
    };
    char* out = name;

    while (*name != '\0') {
        size_t index;

        for (index = 0; index < SDL_arraysize(pairs); index++) {
            if (strncmp(name, pairs[index].from, 4) == 0) {
                break;
            }
        }

        if (index < SDL_arraysize(pairs)) {
            *out++ = pairs[index].to[0];
            *out++ = pairs[index].to[1];
            name += 4;
        } else {
            *out++ = strchr("<>:\"/\\|?*", *name) != NULL ? '_' : *name;
            name++;
        }
    }

    *out = '\0';
}

static SaveSyncSlot* save_sync_find(SaveSyncList* list, const char* key)
{
    int index;

    for (index = 0; index < list->count; index++) {
        if (SDL_strncasecmp(list->slots[index].key, key, SAVE_SYNC_KEY) == 0) {
            return &(list->slots[index]);
        }
    }

    return NULL;
}

static SaveSyncSlot* save_sync_find_or_add(SaveSyncList* list, const char* key)
{
    SaveSyncSlot* slot = save_sync_find(list, key);
    SaveSyncSlot* slots;

    if (slot == NULL) {
        slots = (SaveSyncSlot*)SDL_realloc(list->slots, sizeof(*slots) * (list->count + 1));
        if (slots == NULL) {
            list->failed = true;
            return NULL;
        }
        list->slots = slots;
        slot = &(slots[list->count++]);
        memset(slot, 0, sizeof(*slot));
        memcpy(slot->key, key, SAVE_SYNC_KEY);
    }

    return slot;
}

static bool save_sync_read_manifest(const char* dir, const char* key, Uint64* hash, char* gsi)
{
    char name[SAVE_SYNC_KEY + 8];
    char path[SAVE_SYNC_PATH];
    char line[SAVE_SYNC_NAME + 32];
    unsigned long long value;
    char* tab;
    FILE* stream;
    bool success = false;

    snprintf(name, sizeof(name), "%.8s.sync", key);
    if (!save_sync_join(path, dir, name)) {
        return false;
    }

    stream = compat_fopen(path, "rb");
    if (stream == NULL) {
        return false;
    }

    if (fgets(line, sizeof(line), stream) != NULL && sscanf(line, "%llx", &value) == 1) {
        *hash = value;
        line[strcspn(line, "\r\n")] = '\0';
        tab = strchr(line, '\t');
        if (tab != NULL && strlen(tab + 1) < SAVE_SYNC_NAME) {
            strcpy(gsi, tab + 1);
            success = true;
        }
    }
    fclose(stream);

    return success;
}

static SDL_EnumerationResult SDLCALL save_sync_scan_callback(void* userdata, const char* dirname, const char* fname)
{
    SaveSyncList* list = (SaveSyncList*)userdata;
    SaveSyncSlot* slot;
    SDL_PathInfo info;
    char path[SAVE_SYNC_PATH];
    char manifest_gsi[SAVE_SYNC_NAME];
    char clean[SAVE_SYNC_NAME];
    const char* ext;
    size_t len = strlen(fname);
    int file;
    int index;

    (void)dirname;

    if (len >= SAVE_SYNC_NAME || SDL_strncasecmp(fname, "slot", 4) != 0) {
        return SDL_ENUM_CONTINUE;
    }

    for (index = 0; index < SAVE_SYNC_KEY; index++) {
        if (!SDL_isalnum((unsigned char)fname[index]) || (unsigned char)fname[index] >= 0x80) {
            return SDL_ENUM_CONTINUE;
        }
    }

    ext = strrchr(fname, '.');
    if (ext == NULL) {
        return SDL_ENUM_CONTINUE;
    }

    for (file = 0; file < SAVE_SYNC_FILE_COUNT; file++) {
        if (SDL_strcasecmp(ext, save_sync_ext[file]) == 0) {
            break;
        }
    }

    // Only the .gsi has the save's name in it. This also skips the "Slot0001
    // (1).tfaf" that cloud programs like to make.
    if (file == SAVE_SYNC_FILE_COUNT
        || (file != SAVE_SYNC_GSI && ext != fname + SAVE_SYNC_KEY)) {
        return SDL_ENUM_CONTINUE;
    }

    if (!save_sync_join(path, list->dir, fname)
        || !SDL_GetPathInfo(path, &info)
        || info.type != SDL_PATHTYPE_FILE) {
        return SDL_ENUM_CONTINUE;
    }

    slot = save_sync_find_or_add(list, fname);
    if (slot == NULL) {
        return SDL_ENUM_FAILURE;
    }

    if (file == SAVE_SYNC_GSI) {
        if (slot->names[file][0] != '\0') {
            // Two names for one slot: the one the slot was sent with, else the
            // newest.
            bool take = info.modify_time > slot->gsi_time;
            Uint64 hash;

            if (save_sync_read_manifest(list->dir, slot->key, &hash, manifest_gsi)) {
                strcpy(clean, slot->names[file]);
                save_sync_clean_name(clean);
                if (strcmp(clean, manifest_gsi) == 0) {
                    take = false;
                } else {
                    strcpy(clean, fname);
                    save_sync_clean_name(clean);
                    take = take || strcmp(clean, manifest_gsi) == 0;
                }
            }

            if (!take) {
                return SDL_ENUM_CONTINUE;
            }
        }
        slot->gsi_time = info.modify_time;
    }

    strcpy(slot->names[file], fname);

    return SDL_ENUM_CONTINUE;
}

static bool save_sync_scan(SaveSyncList* list, const char* dir, bool shared)
{
    int index;
    char gsi[SAVE_SYNC_NAME];

    if (strlen(dir) >= sizeof(list->dir)) {
        return false;
    }
    strcpy(list->dir, dir);

    if (!SDL_EnumerateDirectory(dir, save_sync_scan_callback, list) || list->failed) {
        return false;
    }

    if (shared) {
        for (index = 0; index < list->count; index++) {
            SaveSyncSlot* slot = &(list->slots[index]);
            slot->has_manifest = save_sync_read_manifest(dir, slot->key, &(slot->manifest_hash), gsi);
        }
    }

    return true;
}

static SaveSyncStatus save_sync_status(const SaveSyncSlot* slot)
{
    int file;

    if (slot == NULL) {
        return SAVE_SYNC_ABSENT;
    }

    for (file = 0; file < SAVE_SYNC_FILE_COUNT; file++) {
        if (slot->names[file][0] == '\0') {
            return SAVE_SYNC_PARTIAL;
        }
    }

    return SAVE_SYNC_READY;
}

// Changes whenever any of the files is written: saves reading them all again.
static Uint64 save_sync_stamp(const SaveSyncList* list, const SaveSyncSlot* slot)
{
    Uint64 hash = SAVE_SYNC_HASH_INIT;
    SDL_PathInfo info;
    char path[SAVE_SYNC_PATH];
    int file;

    for (file = 0; file < SAVE_SYNC_FILE_COUNT; file++) {
        if (!save_sync_join(path, list->dir, slot->names[file]) || !SDL_GetPathInfo(path, &info)) {
            return 0;
        }
        hash = save_sync_hash(hash, &(info.size), sizeof(info.size));
        hash = save_sync_hash(hash, &(info.modify_time), sizeof(info.modify_time));
    }

    return hash;
}

static bool save_sync_content(const SaveSyncList* list, const SaveSyncSlot* slot, Uint64* hash)
{
    char path[SAVE_SYNC_PATH];
    int file;

    *hash = SAVE_SYNC_HASH_INIT;
    for (file = 0; file < SAVE_SYNC_FILE_COUNT; file++) {
        if (!save_sync_join(path, list->dir, slot->names[file]) || !save_sync_copy(path, NULL, hash)) {
            return false;
        }
    }

    return true;
}

static SaveSyncRow* save_sync_row_find(SaveSync* sync, const char* key)
{
    int index;

    for (index = 0; index < sync->row_count; index++) {
        if (SDL_strncasecmp(sync->rows[index].key, key, SAVE_SYNC_KEY) == 0) {
            return &(sync->rows[index]);
        }
    }

    return NULL;
}

static void save_sync_state_load(SaveSync* sync)
{
    char path[SAVE_SYNC_PATH];
    char line[SAVE_SYNC_PATH + 32];
    FILE* stream;

    if (!save_sync_join(path, sync->own.dir, SAVE_SYNC_STATE_FILE)) {
        return;
    }

    stream = compat_fopen(path, "rb");
    if (stream == NULL) {
        return;
    }

    // Another shared folder: what was known about the old one says nothing.
    if (fgets(line, sizeof(line), stream) != NULL) {
        line[strcspn(line, "\r\n")] = '\0';
        if (strcmp(line, sync->shared.dir) == 0) {
            while (fgets(line, sizeof(line), stream) != NULL) {
                SaveSyncRow row = { 0 };
                SaveSyncRow* rows;
                unsigned long long hash;
                unsigned long long own_stamp;
                unsigned long long shared_stamp;

                if (sscanf(line, "%8s %c %llx %llx %llx", row.key, &(row.flag), &hash, &own_stamp, &shared_stamp) != 5
                    || strlen(row.key) != SAVE_SYNC_KEY) {
                    continue;
                }

                row.hash = hash;
                row.own_stamp = own_stamp;
                row.shared_stamp = shared_stamp;

                rows = (SaveSyncRow*)SDL_realloc(sync->rows, sizeof(*rows) * (sync->row_count + 1));
                if (rows == NULL) {
                    break;
                }
                sync->rows = rows;
                sync->rows[sync->row_count++] = row;
            }
        }
    }

    fclose(stream);
}

static bool save_sync_state_save(SaveSync* sync)
{
    char path[SAVE_SYNC_PATH];
    char tmp[SAVE_SYNC_PATH];
    FILE* stream;
    int index;
    bool success;

    if (!save_sync_join(path, sync->own.dir, SAVE_SYNC_STATE_FILE)
        || !save_sync_join(tmp, sync->own.dir, SAVE_SYNC_TMP_PREFIX "-state")) {
        return false;
    }

    stream = compat_fopen(tmp, "wb");
    if (stream == NULL) {
        return false;
    }

    fprintf(stream, "%s\n", sync->shared.dir);
    for (index = 0; index < sync->row_count; index++) {
        SaveSyncRow* row = &(sync->rows[index]);
        fprintf(stream, "%s\t%c\t%llx\t%llx\t%llx\n",
            row->key,
            row->flag,
            (unsigned long long)row->hash,
            (unsigned long long)row->own_stamp,
            (unsigned long long)row->shared_stamp);
    }

    success = !ferror(stream);
    if (fclose(stream) != 0) {
        success = false;
    }

    return success && SDL_RenamePath(tmp, path);
}

static bool save_sync_row_set(SaveSync* sync, const char* key, char flag, Uint64 hash, Uint64 own_stamp, Uint64 shared_stamp)
{
    SaveSyncRow* row = save_sync_row_find(sync, key);

    if (row == NULL) {
        SaveSyncRow* rows = (SaveSyncRow*)SDL_realloc(sync->rows, sizeof(*rows) * (sync->row_count + 1));
        if (rows == NULL) {
            return false;
        }
        sync->rows = rows;
        row = &(rows[sync->row_count++]);
        memset(row, 0, sizeof(*row));
        memcpy(row->key, key, SAVE_SYNC_KEY);
    } else if (row->flag == flag
        && row->hash == hash
        && row->own_stamp == own_stamp
        && row->shared_stamp == shared_stamp) {
        return true;
    }

    row->flag = flag;
    row->hash = hash;
    row->own_stamp = own_stamp;
    row->shared_stamp = shared_stamp;

    return save_sync_state_save(sync);
}

static bool save_sync_is_backup_name(const char* name)
{
    // 20261222-201530-Slot0012, maybe with a counter.
    return strlen(name) >= 24
        && strspn(name, "0123456789") == 8
        && name[8] == '-'
        && strspn(name + 9, "0123456789") == 6
        && SDL_strncasecmp(name + 15, "-slot", 5) == 0;
}

typedef struct SaveSyncBackups {
    char oldest[SAVE_SYNC_NAME];
    int count;
} SaveSyncBackups;

static SDL_EnumerationResult SDLCALL save_sync_backups_callback(void* userdata, const char* dirname, const char* fname)
{
    SaveSyncBackups* backups = (SaveSyncBackups*)userdata;

    (void)dirname;

    if (strlen(fname) < SAVE_SYNC_NAME && save_sync_is_backup_name(fname)) {
        if (backups->count++ == 0 || strcmp(fname, backups->oldest) < 0) {
            strcpy(backups->oldest, fname);
        }
    }

    return SDL_ENUM_CONTINUE;
}

static SDL_EnumerationResult SDLCALL save_sync_remove_callback(void* userdata, const char* dirname, const char* fname)
{
    char path[SAVE_SYNC_PATH];

    (void)dirname;

    if (save_sync_join(path, (const char*)userdata, fname) && save_sync_is_file(path)) {
        SDL_RemovePath(path);
    }

    return SDL_ENUM_CONTINUE;
}

static void save_sync_backups_prune(const char* dir)
{
    SaveSyncBackups backups;
    char path[SAVE_SYNC_PATH];
    int attempt;

    for (attempt = 0; attempt < SAVE_SYNC_BACKUPS; attempt++) {
        memset(&backups, 0, sizeof(backups));
        if (!SDL_EnumerateDirectory(dir, save_sync_backups_callback, &backups)
            || backups.count <= SAVE_SYNC_BACKUPS
            || !save_sync_join(path, dir, backups.oldest)) {
            return;
        }
        SDL_EnumerateDirectory(path, save_sync_remove_callback, path);
        if (!SDL_RemovePath(path)) {
            return;
        }
    }
}

// Copies a slot from either side to Save/sync-backup.
static bool save_sync_backup(SaveSync* sync, const SaveSyncList* list, const SaveSyncSlot* slot)
{
    char root[SAVE_SYNC_PATH];
    char dir[SAVE_SYNC_PATH];
    char src[SAVE_SYNC_PATH];
    char dst[SAVE_SYNC_PATH];
    char name[64];
    char clean[SAVE_SYNC_NAME];
    SDL_Time now;
    SDL_DateTime dt;
    Uint64 hash = 0;
    int attempt;
    int file;

    if (!save_sync_join(root, sync->own.dir, SAVE_SYNC_BACKUP_DIR)
        || (!save_sync_is_dir(root) && !SDL_CreateDirectory(root))
        || !SDL_GetCurrentTime(&now)
        || !SDL_TimeToDateTime(now, &dt, true)) {
        return false;
    }

    for (attempt = 0; attempt < 100; attempt++) {
        snprintf(name, sizeof(name), "%04d%02d%02d-%02d%02d%02d-%s",
            dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second, slot->key);
        if (attempt != 0) {
            snprintf(name + strlen(name), sizeof(name) - strlen(name), "-%02d", attempt);
        }
        if (!save_sync_join(dir, root, name)) {
            return false;
        }
        if (!save_sync_is_dir(dir)) {
            break;
        }
    }

    if (attempt == 100 || !SDL_CreateDirectory(dir)) {
        return false;
    }

    for (file = 0; file < SAVE_SYNC_FILE_COUNT; file++) {
        if (slot->names[file][0] == '\0') {
            continue;
        }
        strcpy(clean, slot->names[file]);
        save_sync_clean_name(clean);
        if (!save_sync_join(src, list->dir, slot->names[file])
            || !save_sync_join(dst, dir, clean)
            || !save_sync_copy(src, dst, &hash)) {
            return false;
        }
    }

    save_sync_log("backup of %s: %s", slot->key, dir);
    save_sync_backups_prune(root);

    return true;
}

typedef struct SaveSyncStale {
    const char* dir;
    const char* key;
    const char* keep;
} SaveSyncStale;

// Removes the slot's .gsi files under other names, except `keep`.
static SDL_EnumerationResult SDLCALL save_sync_stale_callback(void* userdata, const char* dirname, const char* fname)
{
    SaveSyncStale* stale = (SaveSyncStale*)userdata;
    char path[SAVE_SYNC_PATH];
    char clean[SAVE_SYNC_NAME];
    const char* ext = strrchr(fname, '.');

    (void)dirname;

    if (ext == NULL
        || strlen(fname) >= SAVE_SYNC_NAME
        || SDL_strcasecmp(ext, ".gsi") != 0
        || SDL_strncasecmp(fname, stale->key, SAVE_SYNC_KEY) != 0) {
        return SDL_ENUM_CONTINUE;
    }

    strcpy(clean, fname);
    save_sync_clean_name(clean);
    if (strcmp(clean, stale->keep) != 0 && save_sync_join(path, stale->dir, fname)) {
        SDL_RemovePath(path);
    }

    return SDL_ENUM_CONTINUE;
}

static void save_sync_remove_stale(const char* dir, const char* key, const char* keep)
{
    SaveSyncStale stale;

    stale.dir = dir;
    stale.key = key;
    stale.keep = keep;
    SDL_EnumerateDirectory(dir, save_sync_stale_callback, &stale);
}

// Copies a slot between the sides. All four files are first copied under
// temporary names and checked against `hash`, then put in place.
static bool save_sync_transfer(SaveSyncList* from, const SaveSyncSlot* src_slot, SaveSyncList* to, Uint64 hash, bool to_shared)
{
    SaveSyncSlot slot = *src_slot;
    SaveSyncSlot* dst_slot;
    char src[SAVE_SYNC_PATH];
    char tmp[SAVE_SYNC_FILE_COUNT][SAVE_SYNC_PATH];
    char tmp_name[32];
    char dst[SAVE_SYNC_PATH];
    char manifest[SAVE_SYNC_PATH];
    Uint64 check = SAVE_SYNC_HASH_INIT;
    FILE* stream;
    int file;
    bool success = true;

    for (file = 0; file < SAVE_SYNC_FILE_COUNT; file++) {
        snprintf(tmp_name, sizeof(tmp_name), SAVE_SYNC_TMP_PREFIX "%d", file);
        if (!save_sync_join(tmp[file], to->dir, tmp_name)) {
            return false;
        }
    }

    for (file = 0; file < SAVE_SYNC_FILE_COUNT && success; file++) {
        success = save_sync_join(src, from->dir, src_slot->names[file])
            && save_sync_copy(src, tmp[file], &check);
        save_sync_clean_name(slot.names[file]);
    }

    if (success && check != hash) {
        // Changed while being copied.
        success = false;
    }

    if (success && !to_shared) {
        // Out of the save list while the files are being swapped.
        save_sync_remove_stale(to->dir, slot.key, "");
    }

    for (file = 0; file < SAVE_SYNC_FILE_COUNT && success; file++) {
        success = save_sync_join(dst, to->dir, slot.names[file])
            && SDL_RenamePath(tmp[file], dst);
    }

    if (!success) {
        for (file = 0; file < SAVE_SYNC_FILE_COUNT; file++) {
            if (save_sync_is_file(tmp[file])) {
                SDL_RemovePath(tmp[file]);
            }
        }
        return false;
    }

    if (to_shared) {
        save_sync_remove_stale(to->dir, slot.key, slot.names[SAVE_SYNC_GSI]);

        snprintf(tmp_name, sizeof(tmp_name), "%s.sync", slot.key);
        if (!save_sync_join(manifest, to->dir, tmp_name)) {
            return false;
        }
        stream = compat_fopen(tmp[0], "wb");
        if (stream == NULL) {
            return false;
        }
        fprintf(stream, "%016llx\t%s\n", (unsigned long long)hash, slot.names[SAVE_SYNC_GSI]);
        success = !ferror(stream);
        if (fclose(stream) != 0 || !success || !SDL_RenamePath(tmp[0], manifest)) {
            SDL_RemovePath(tmp[0]);
            return false;
        }
        slot.has_manifest = true;
        slot.manifest_hash = hash;
    }

    dst_slot = save_sync_find_or_add(to, slot.key);
    if (dst_slot == NULL) {
        return false;
    }
    *dst_slot = slot;

    return true;
}

static bool save_sync_send(SaveSync* sync, const char* key, Uint64 hash)
{
    SaveSyncSlot* slot = save_sync_find(&(sync->own), key);

    if (!save_sync_row_set(sync, slot->key, SAVE_SYNC_FLAG_SENDING, hash, 0, 0)
        || !save_sync_transfer(&(sync->own), slot, &(sync->shared), hash, true)) {
        save_sync_log("could not send %s", key);
        sync->result.failed++;
        return false;
    }

    sync->result.sent++;
    save_sync_log("sent %s", slot->names[SAVE_SYNC_GSI]);

    return save_sync_row_set(sync, key, SAVE_SYNC_FLAG_NONE, hash,
        save_sync_stamp(&(sync->own), save_sync_find(&(sync->own), key)),
        save_sync_stamp(&(sync->shared), save_sync_find(&(sync->shared), key)));
}

static bool save_sync_receive(SaveSync* sync, const char* key, Uint64 hash)
{
    SaveSyncSlot* slot = save_sync_find(&(sync->shared), key);
    SaveSyncRow* row = save_sync_row_find(sync, key);
    SaveSyncRow old = { 0 };
    bool had_row = row != NULL;

    if (had_row) {
        old = *row;
    }

    if (!save_sync_row_set(sync, slot->key, SAVE_SYNC_FLAG_RECEIVING, hash, 0, 0)
        || !save_sync_transfer(&(sync->shared), slot, &(sync->own), hash, false)) {
        save_sync_log("could not receive %s", key);
        sync->result.failed++;

        // The own save is still whole if the copying itself failed: keep what
        // was known about it.
        if (had_row) {
            SaveSyncSlot* own = save_sync_find(&(sync->own), key);
            char path[SAVE_SYNC_PATH];
            if (own != NULL
                && save_sync_join(path, sync->own.dir, own->names[SAVE_SYNC_GSI])
                && save_sync_is_file(path)) {
                save_sync_row_set(sync, key, old.flag, old.hash, old.own_stamp, old.shared_stamp);
            }
        }
        return false;
    }

    sync->result.received++;
    save_sync_log("received %s", slot->names[SAVE_SYNC_GSI]);

    return save_sync_row_set(sync, key, SAVE_SYNC_FLAG_NONE, hash,
        save_sync_stamp(&(sync->own), save_sync_find(&(sync->own), key)),
        save_sync_stamp(&(sync->shared), save_sync_find(&(sync->shared), key)));
}

static bool save_sync_is_numbered(const char* key)
{
    return strspn(key + 4, "0123456789") == 4;
}

static int save_sync_max_number(const SaveSyncList* list)
{
    int index;
    int max = -1;

    for (index = 0; index < list->count; index++) {
        if (save_sync_is_numbered(list->slots[index].key)) {
            max = SDL_max(max, atoi(list->slots[index].key + 4));
        }
    }

    return max;
}

// Moves an own slot to a number free on both sides. The files' times stay, so
// the save keeps its place in a list sorted by date.
static bool save_sync_renumber(SaveSync* sync, const char* key, char* new_key)
{
    SaveSyncSlot* slot = save_sync_find(&(sync->own), key);
    SaveSyncSlot moved = *slot;
    char src[SAVE_SYNC_PATH];
    char dst[SAVE_SYNC_PATH];
    int number;
    int index;
    int file;

    number = SDL_max(save_sync_max_number(&(sync->own)), save_sync_max_number(&(sync->shared)));
    for (index = 0; index < sync->row_count; index++) {
        if (save_sync_is_numbered(sync->rows[index].key)) {
            number = SDL_max(number, atoi(sync->rows[index].key + 4));
        }
    }
    number++;

    // The game itself stops at 9998.
    if (number > 9998) {
        return false;
    }

    snprintf(new_key, SAVE_SYNC_KEY + 1, "Slot%04d", number);
    memcpy(moved.key, new_key, SAVE_SYNC_KEY);
    for (file = 0; file < SAVE_SYNC_FILE_COUNT; file++) {
        memcpy(moved.names[file], new_key, SAVE_SYNC_KEY);
    }

    for (file = 0; file < SAVE_SYNC_FILE_COUNT; file++) {
        if (!save_sync_join(src, sync->own.dir, slot->names[file])
            || !save_sync_join(dst, sync->own.dir, moved.names[file])
            || !SDL_RenamePath(src, dst)) {
            while (--file >= 0) {
                if (save_sync_join(src, sync->own.dir, slot->names[file])
                    && save_sync_join(dst, sync->own.dir, moved.names[file])) {
                    SDL_RenamePath(dst, src);
                }
            }
            return false;
        }
    }

    save_sync_log("%s is taken by another save, own one is now %s", key, moved.names[SAVE_SYNC_GSI]);
    sync->result.renumbered++;
    *slot = moved;

    return true;
}

static void save_sync_slot(SaveSync* sync, const char* key)
{
    SaveSyncSlot* own = save_sync_find(&(sync->own), key);
    SaveSyncSlot* shared = save_sync_find(&(sync->shared), key);
    SaveSyncStatus own_status = save_sync_status(own);
    SaveSyncStatus shared_status = save_sync_status(shared);
    SaveSyncRow* row = save_sync_row_find(sync, key);
    char flag = row != NULL ? row->flag : 0;
    char new_key[SAVE_SYNC_KEY + 1];
    Uint64 own_hash = 0;
    Uint64 shared_hash = 0;
    Uint64 own_stamp = 0;
    Uint64 shared_stamp = 0;
    bool stay_deleted;

    if (own_status == SAVE_SYNC_PARTIAL) {
        if (flag != SAVE_SYNC_FLAG_RECEIVING) {
            return;
        }
        own_status = SAVE_SYNC_ABSENT;
    }

    if (own_status == SAVE_SYNC_READY) {
        own_stamp = save_sync_stamp(&(sync->own), own);
        if (row != NULL && row->own_stamp != 0 && row->own_stamp == own_stamp) {
            own_hash = row->hash;
        } else if (!save_sync_content(&(sync->own), own, &own_hash)) {
            sync->result.failed++;
            return;
        }

        // Whatever is in the shared folder was half-written from here.
        if (flag == SAVE_SYNC_FLAG_SENDING) {
            save_sync_send(sync, key, own_hash);
            return;
        }
    }

    if (shared_status == SAVE_SYNC_READY) {
        shared_stamp = save_sync_stamp(&(sync->shared), shared);
        if (row != NULL && row->shared_stamp != 0 && row->shared_stamp == shared_stamp) {
            shared_hash = row->hash;
        } else if (!save_sync_content(&(sync->shared), shared, &shared_hash)) {
            sync->result.failed++;
            return;
        } else if (shared->has_manifest && shared->manifest_hash != shared_hash) {
            shared_status = SAVE_SYNC_PARTIAL;
        }
    }

    if (shared_status == SAVE_SYNC_PARTIAL) {
        save_sync_log("%s has not fully arrived yet", key);
        sync->result.waiting++;
        return;
    }

    if (own_status == SAVE_SYNC_ABSENT) {
        if (shared_status == SAVE_SYNC_ABSENT) {
            return;
        }

        if ((flag == SAVE_SYNC_FLAG_NONE || flag == SAVE_SYNC_FLAG_DELETED) && row->hash == shared_hash) {
            save_sync_row_set(sync, key, SAVE_SYNC_FLAG_DELETED, shared_hash, 0, shared_stamp);
            return;
        }

        save_sync_receive(sync, key, shared_hash);
        return;
    }

    if (shared_status == SAVE_SYNC_ABSENT) {
        save_sync_send(sync, key, own_hash);
        return;
    }

    if (own_hash == shared_hash) {
        save_sync_row_set(sync, key, SAVE_SYNC_FLAG_NONE, own_hash, own_stamp, shared_stamp);
        return;
    }

    if (flag == SAVE_SYNC_FLAG_NONE && row->hash == own_hash) {
        if (save_sync_backup(sync, &(sync->own), own)) {
            save_sync_receive(sync, key, shared_hash);
        } else {
            sync->result.failed++;
        }
        return;
    }

    if (flag == SAVE_SYNC_FLAG_NONE && row->hash == shared_hash) {
        save_sync_send(sync, key, own_hash);
        return;
    }

    // Two different saves in one slot. The number may belong to a save deleted
    // here: that one stays deleted.
    stay_deleted = flag == SAVE_SYNC_FLAG_DELETED && row->hash == shared_hash;
    if (save_sync_is_numbered(key) && save_sync_renumber(sync, key, new_key)) {
        save_sync_send(sync, new_key, own_hash); // may move `sync->rows`

        if (stay_deleted) {
            return;
        }

        save_sync_receive(sync, key, shared_hash);
        return;
    }

    if (own->gsi_time > shared->gsi_time) {
        if (save_sync_backup(sync, &(sync->shared), shared)) {
            save_sync_send(sync, key, own_hash);
        } else {
            sync->result.failed++;
        }
    } else {
        if (save_sync_backup(sync, &(sync->own), own)) {
            save_sync_receive(sync, key, shared_hash);
        } else {
            sync->result.failed++;
        }
    }
}

bool save_sync_run(const char* save_dir, const char* shared_dir, const char* only, SaveSyncResult* result)
{
    SaveSync sync;
    char (*keys)[SAVE_SYNC_KEY + 1];
    const char* delay = SDL_getenv("ARCANUM_SAVE_SYNC_DELAY");
    int key_count = 0;
    int index;

    memset(&sync, 0, sizeof(sync));
    if (result != NULL) {
        *result = sync.result;
    }

    if (!save_sync_is_dir(save_dir)
        || !save_sync_is_dir(shared_dir)
        || !save_sync_scan(&(sync.own), save_dir, false)
        || !save_sync_scan(&(sync.shared), shared_dir, true)) {
        SDL_free(sync.own.slots);
        SDL_free(sync.shared.slots);
        return false;
    }

    save_sync_state_load(&sync);

    // The lists change on the way (new numbers), so go by a copy of the keys.
    keys = SDL_malloc(sizeof(*keys) * (sync.own.count + sync.shared.count + 1));
    if (keys != NULL) {
        for (index = 0; index < sync.own.count; index++) {
            strcpy(keys[key_count++], sync.own.slots[index].key);
        }
        for (index = 0; index < sync.shared.count; index++) {
            if (save_sync_find(&(sync.own), sync.shared.slots[index].key) == NULL) {
                strcpy(keys[key_count++], sync.shared.slots[index].key);
            }
        }

        SDL_SetAtomicInt(&save_sync_total, key_count);

        // Stops only between slots: the rest is taken up by the next pass.
        for (index = 0; index < key_count && SDL_GetAtomicInt(&save_sync_cancelled) == 0; index++) {
            if (only == NULL || SDL_strncasecmp(only, keys[index], SAVE_SYNC_KEY) == 0) {
                save_sync_slot(&sync, keys[index]);

                // Local test hook: every slot takes this many ms longer.
                if (delay != NULL) {
                    SDL_Delay((Uint32)SDL_atoi(delay));
                }
            }
            SDL_SetAtomicInt(&save_sync_done, index + 1);
        }
        SDL_free(keys);
    }

    SDL_free(sync.own.slots);
    SDL_free(sync.shared.slots);
    SDL_free(sync.rows);

    if (result != NULL) {
        *result = sync.result;
    }

    return true;
}
