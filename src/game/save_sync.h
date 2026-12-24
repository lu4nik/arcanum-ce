#ifndef ARCANUM_GAME_SAVE_SYNC_H_
#define ARCANUM_GAME_SAVE_SYNC_H_

#include <stdbool.h>

// Local tweak: saves kept in step with a folder that some other program
// (Google Drive, iCloud, Syncthing...) carries between computers. The engine
// itself never talks to the network. `SaveSync=<folder>` in HighRes/config.ini
// turns it on; see save_sync.c for the rules.

typedef struct SaveSyncResult {
    int sent; // slots copied to the shared folder
    int received; // slots copied from it
    int renumbered; // own slots moved to a free number, both saves kept
    int waiting; // slots in the shared folder that have not fully arrived
    int failed;
} SaveSyncResult;

// One pass between two existing folders (native UTF-8 paths). `only` limits it
// to one slot ("Slot0012..."), NULL = all slots. Returns false if either folder
// cannot be used; nothing is changed then.
bool save_sync_run(const char* save_dir, const char* shared_dir, const char* only, SaveSyncResult* result);

// For a pass running on another thread: call `save_sync_reset` before starting
// it, then ask how many slots of how many are done. `save_sync_cancel` ends the
// pass after the slot it is working on.
void save_sync_reset(void);
void save_sync_progress(int* done, int* total);
void save_sync_cancel(void);

// Where to report what was done (may be NULL). Called on the thread of the pass.
void save_sync_set_log_func(void (*func)(const char* str));

#endif /* ARCANUM_GAME_SAVE_SYNC_H_ */
