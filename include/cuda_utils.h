#ifndef CUDA_UTILS_H
#define CUDA_UTILS_H

#include <stdio.h>
#include <stdlib.h>
#include <time.h>

/*
 * Timer host portabile (C11), coerente con gli esempi del corso (modulo-2-tosi).
 * Restituisce il tempo in secondi.
 */
static inline double cpuSecond(void) {
    struct timespec ts;
    timespec_get(&ts, TIME_UTC);
    return ((double)ts.tv_sec + (double)ts.tv_nsec * 1.e-9);
}

#ifdef __CUDACC__
#include <cuda_runtime.h>

/*
 * Macro CHECK(call) allineata alle convenzioni del corso
 * (Professional CUDA C Programming / modulo-2-tosi).
 */
#define CHECK(call) do {                                                        \
    const cudaError_t error = (call);                                           \
    if (error != cudaSuccess) {                                                 \
        fprintf(stderr, "CUDA Error: %s:%d, code:%d, reason: %s\n",             \
                __FILE__, __LINE__, (int)error, cudaGetErrorString(error));     \
        exit(EXIT_FAILURE);                                                     \
    }                                                                           \
} while (0)

/* Controllo errori post-lancio kernel + sincronizzazione */
#define CHECK_KERNEL() do {                                                     \
    CHECK(cudaGetLastError());                                                  \
    CHECK(cudaDeviceSynchronize());                                             \
} while (0)

typedef struct {
    cudaEvent_t start;
    cudaEvent_t stop;
} GpuTimer;

static inline void gpuTimerInit(GpuTimer *t) {
    CHECK(cudaEventCreate(&t->start));
    CHECK(cudaEventCreate(&t->stop));
}

static inline void gpuTimerStart(GpuTimer *t, cudaStream_t stream) {
    CHECK(cudaEventRecord(t->start, stream));
}

static inline float gpuTimerStopMs(GpuTimer *t, cudaStream_t stream) {
    float ms = 0.0f;
    CHECK(cudaEventRecord(t->stop, stream));
    CHECK(cudaEventSynchronize(t->stop));
    CHECK(cudaEventElapsedTime(&ms, t->start, t->stop));
    return ms;
}

static inline void gpuTimerDestroy(GpuTimer *t) {
    CHECK(cudaEventDestroy(t->start));
    CHECK(cudaEventDestroy(t->stop));
}

static inline void printDeviceSummary(int dev) {
    cudaDeviceProp prop;
    CHECK(cudaGetDeviceProperties(&prop, dev));
    printf("Using Device %d: %s (CC %d.%d, SMs: %d, GlobalMem: %.2f GB, SMEM/block: %zu KB)\n",
           dev, prop.name, prop.major, prop.minor,
           prop.multiProcessorCount,
           (double)prop.totalGlobalMem / (1024.0 * 1024.0 * 1024.0),
           prop.sharedMemPerBlock / 1024);
}
#endif /* __CUDACC__ */

#endif /* CUDA_UTILS_H */
