#include "tig/parallel.h"

#include <SDL3/SDL.h>

#define MAX_WORKERS (TIG_PARALLEL_PARTS - 1)

static int parallel_workers = -1;
static SDL_Semaphore* parallel_start;
static SDL_Semaphore* parallel_done;
static TigParallelFunc* parallel_func;
static void* parallel_data;
static int parallel_num;
static SDL_AtomicInt parallel_next;

static void parallel_run(void)
{
    int index;
    while ((index = SDL_AddAtomicInt(&parallel_next, 1)) < parallel_num) {
        parallel_func(index, parallel_data);
    }
}

static int SDLCALL parallel_thread(void* data)
{
    (void)data;
    for (;;) {
        SDL_WaitSemaphore(parallel_start);
        parallel_run();
        SDL_SignalSemaphore(parallel_done);
    }
    return 0;
}

static void parallel_init(void)
{
    int wanted = SDL_clamp(SDL_GetNumLogicalCPUCores() - 1, 0, MAX_WORKERS);

    parallel_workers = 0;
    parallel_start = SDL_CreateSemaphore(0);
    parallel_done = SDL_CreateSemaphore(0);
    if (parallel_start == NULL || parallel_done == NULL) {
        return;
    }
    while (parallel_workers < wanted) {
        SDL_Thread* thread = SDL_CreateThread(parallel_thread, "Frame copies", NULL);
        if (thread == NULL) {
            break;
        }
        SDL_DetachThread(thread);
        parallel_workers++;
    }
}

void tig_parallel(int num, TigParallelFunc* func, void* data)
{
    if (parallel_workers < 0) {
        parallel_init();
    }

    int helpers = SDL_min(num - 1, parallel_workers);
    parallel_func = func;
    parallel_data = data;
    parallel_num = num;
    SDL_SetAtomicInt(&parallel_next, 0);
    for (int i = 0; i < helpers; i++) {
        SDL_SignalSemaphore(parallel_start);
    }
    parallel_run();
    for (int i = 0; i < helpers; i++) {
        SDL_WaitSemaphore(parallel_done);
    }
}
