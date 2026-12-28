#ifndef ARCANUM_GAME_WEATHER_H_
#define ARCANUM_GAME_WEATHER_H_

// Local experiment: weather on the world map. Rain is drawn over the world
// at present time (interface windows stay on top) and overcast skies dim the
// outdoor ambient light, morning fog hugs the ground (with the 2.5D lighting).
// HighRes/config.ini "Weather": 0 off, 1 changes with game time, 2 always
// raining, 3 always foggy (2 and 3 for testing).

#include <tig/types.h>

bool weather_init(tig_window_handle_t iso_window_handle);
void weather_exit(void);
void weather_resize(tig_window_handle_t iso_window_handle);

// How wet the ground is, 0..1: soaks up while it rains, dries slowly.
float weather_wetness(void);

// Whether the weather option is on.
bool weather_enabled(void);

// Ground fog, 0..1.
float weather_fog(void);
float weather_mist(void);

// Dust motes in the wind for the climate here: 0 none, 1 normal, up to 3.

// World position (mod 4096) of a point given in iso window coords.
void weather_world_offset(float wx, float wy, float* x, float* y);

// Shift+F11: off -> changing -> rain -> fog, saved to the config.
void weather_cycle(void);

#endif /* ARCANUM_GAME_WEATHER_H_ */
