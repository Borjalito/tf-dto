#include <stdio.h>
#include <stdlib.h>
#include <stdint.h>
#include <string.h>
#include <cuda_runtime.h>

#include "record.h"
#include "cuda_utils.h"

__global__ void smokeVerifyKernel(const int64_t *in, int64_t *out, int n) {
    int idx = blockIdx.x * blockDim.x + threadIdx.x;
    if (idx < n) {
        out[idx] = in[idx] * 2LL + 1LL;
    }
}

static int verifySampleFile(const char *path) {
    FILE *fp = fopen(path, "rb");
    if (!fp) {
        printf("[INFO] Sample file '%s' non trovato (skip verifica tracciato).\n", path);
        return 0;
    }

    if (fseek(fp, 0, SEEK_END) != 0) {
        fclose(fp);
        return -1;
    }
    long fileSize = ftell(fp);
    rewind(fp);

    if (fileSize <= 0 || (fileSize % RECORD_SIZE) != 0) {
        fprintf(stderr, "[FAIL] '%s': dimensione %ld byte non multipla di %d.\n",
                path, fileSize, RECORD_SIZE);
        fclose(fp);
        return -1;
    }

    size_t nRec = (size_t)fileSize / RECORD_SIZE;
    char *buf = (char *)malloc((size_t)fileSize);
    if (!buf) {
        fclose(fp);
        return -1;
    }

    size_t nRead = fread(buf, 1, (size_t)fileSize, fp);
    fclose(fp);

    if (nRead != (size_t)fileSize) {
        fprintf(stderr, "[FAIL] Lettura incompleta di '%s'.\n", path);
        free(buf);
        return -1;
    }

    for (size_t i = 0; i < nRec; i++) {
        const char *rec = buf + i * RECORD_SIZE;
        if (rec[OFF_NEWLINE] != '\n') {
            fprintf(stderr, "[FAIL] Record %zu: manca '\\n' all'offset %d.\n",
                    i, OFF_NEWLINE);
            free(buf);
            return -1;
        }
    }

    printf("[OK] Tracciato '%s': %ld byte (%zu record da %d byte).\n",
           path, fileSize, nRec, RECORD_SIZE);
    free(buf);
    return 0;
}

int main(int argc, char **argv) {
    int deviceCount = 0;
    CHECK(cudaGetDeviceCount(&deviceCount));
    if (deviceCount == 0) {
        fprintf(stderr, "Nessuna GPU CUDA disponibile.\n");
        return EXIT_FAILURE;
    }

    int dev = 0;
    cudaDeviceProp prop;
    CHECK(cudaGetDeviceProperties(&prop, dev));
    CHECK(cudaSetDevice(dev));

    printf("=== CUDA Smoke Test ===\n");
    printDeviceSummary(dev);

    int memClockKHz = 0;
    int memBusWidthBits = 0;
    CHECK(cudaDeviceGetAttribute(&memClockKHz, cudaDevAttrMemoryClockRate, dev));
    CHECK(cudaDeviceGetAttribute(&memBusWidthBits, cudaDevAttrGlobalMemoryBusWidth, dev));
    /* Bandwidth teorica di picco (DDR = 2x): clock(Hz) * 2 * (bus_bits / 8) / 1e9 */
    double peakBwGBs = 2.0 * ((double)memClockKHz * 1e3) * ((double)memBusWidthBits / 8.0) / 1e9;
    printf("Memory Bus: %d bit, Memory Clock: %.0f MHz -> Theoretical Peak BW: %.1f GB/s\n",
           memBusWidthBits, (double)memClockKHz / 1e3, peakBwGBs);
    printf("Warp Size: %d, Max Threads/Block: %d, L2 Cache: %d KB\n",
           prop.warpSize, prop.maxThreadsPerBlock, prop.l2CacheSize / 1024);

    /* Test esecuzione kernel + int64_t + GpuTimer */
    const int n = 1024;
    const size_t nBytes = (size_t)n * sizeof(int64_t);

    int64_t *h_in = (int64_t *)malloc(nBytes);
    int64_t *h_out = (int64_t *)malloc(nBytes);
    if (!h_in || !h_out) {
        fprintf(stderr, "Host malloc failed.\n");
        return EXIT_FAILURE;
    }
    for (int i = 0; i < n; i++) {
        h_in[i] = (int64_t)i - 512LL;
    }

    int64_t *d_in = NULL;
    int64_t *d_out = NULL;
    CHECK(cudaMalloc((void **)&d_in, nBytes));
    CHECK(cudaMalloc((void **)&d_out, nBytes));
    CHECK(cudaMemcpy(d_in, h_in, nBytes, cudaMemcpyHostToDevice));

    GpuTimer timer;
    gpuTimerInit(&timer);

    dim3 block(256);
    dim3 grid((n + block.x - 1) / block.x);

    gpuTimerStart(&timer, 0);
    smokeVerifyKernel<<<grid, block>>>(d_in, d_out, n);
    CHECK(cudaGetLastError());
    float kernelMs = gpuTimerStopMs(&timer, 0);

    CHECK(cudaMemcpy(h_out, d_out, nBytes, cudaMemcpyDeviceToHost));

    int ok = 1;
    for (int i = 0; i < n; i++) {
        int64_t expected = h_in[i] * 2LL + 1LL;
        if (h_out[i] != expected) {
            fprintf(stderr, "[FAIL] Mismatch at %d: got %lld, expected %lld\n",
                    i, (long long)h_out[i], (long long)expected);
            ok = 0;
            break;
        }
    }

    if (ok) {
        printf("[OK] Kernel smokeVerifyKernel (%d elementi int64_t) in %.4f ms.\n", n, kernelMs);
    }

    gpuTimerDestroy(&timer);
    CHECK(cudaFree(d_in));
    CHECK(cudaFree(d_out));
    free(h_in);
    free(h_out);

    const char *samplePath = (argc > 1) ? argv[1] : "data/sample_tiny.dat";
    if (verifySampleFile(samplePath) != 0) {
        return EXIT_FAILURE;
    }

    return ok ? EXIT_SUCCESS : EXIT_FAILURE;
}
