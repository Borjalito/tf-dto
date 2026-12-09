# Makefile — Elaborazione Parallela di Tracciati COBOL in CUDA
# Target GPU parametrizzabile:
#   T4 (Colab Free): sm_75
#   A100:            sm_80
#   L4:              sm_89
ARCH     ?= sm_75
CC       ?= gcc
NVCC     ?= nvcc

CFLAGS   := -O3 -std=c11 -Wall -Wextra -Iinclude
NVCCFLAGS := -O3 -arch=$(ARCH) -Iinclude --ptxas-options=-v

BIN_DIR  := bin

.PHONY: all smoke clean

all: smoke

$(BIN_DIR):
	mkdir -p $(BIN_DIR)

smoke: $(BIN_DIR)/smoke_test

$(BIN_DIR)/smoke_test: src/smoke_test.cu include/record.h include/cuda_utils.h | $(BIN_DIR)
	$(NVCC) $(NVCCFLAGS) -o $@ src/smoke_test.cu

clean:
	rm -rf $(BIN_DIR)
