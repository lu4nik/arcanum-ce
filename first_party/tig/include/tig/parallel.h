#ifndef TIG_PARALLEL_H_
#define TIG_PARALLEL_H_

#ifdef __cplusplus
extern "C" {
#endif

// Pieces to cut a frame-sized copy into.
#define TIG_PARALLEL_PARTS 4

typedef void(TigParallelFunc)(int index, void* data);

// Runs func(0..num-1) on several cores and returns when all are done. For
// short work of every frame, from the main thread only.
void tig_parallel(int num, TigParallelFunc* func, void* data);

#ifdef __cplusplus
}
#endif

#endif /* TIG_PARALLEL_H_ */
