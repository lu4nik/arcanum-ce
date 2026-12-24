#ifndef ARCANUM_UI_SAVE_SYNC_UI_H_
#define ARCANUM_UI_SAVE_SYNC_UI_H_

#include <stdbool.h>

// Local tweak: "Syncing saves: 12 of 83" while a long pass runs, see
// `gamelib_sync_saves_set_wait_func`.
bool save_sync_ui_wait(int done, int total, bool finished);

#endif /* ARCANUM_UI_SAVE_SYNC_UI_H_ */
