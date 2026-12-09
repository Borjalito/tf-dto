# AGENTS.md — Elaborazione Parallela di Tracciati COBOL in CUDA

## Contesto
- **Corso:** Sistemi di Elaborazione Accelerata (Università di Bologna — Modulo 2: CUDA).
- **Materiale del corso:** `C:\Users\danie\OneDrive\Desktop\magistrale\SISTEMI DI ELABORAZIONE ACCELERATA` (consultare per convenzioni, pattern CUDA, esempi e criteri del corso).
- **Obiettivo:** Elaborare su GPU file batch posizionali COBOL a lunghezza fissa (64 byte/record, centinaia di MB / milioni di record):
  1. **Parallel Parsing (Map):** estrarre `SIGN` e `AMOUNT_CENTS` in `int64_t`.
  2. **Parallel Prefix Sum / Scan:** calcolare il saldo progressivo (`RUN_BALANCE`).
  3. **Validazione & Write-back:** verificare sforamento plafond (`OK`/`KO`) e riscrivere i campi ASCII zero-padded nel buffer di output.
- **Effort target:** 10–20 ore. Focus su correttezza, ottimizzazioni di memoria/algoritmo e analisi prestazionale (Roofline Model, bandwidth, coalescing, bank conflicts).

## Workflow Locale ↔ Google Colab
- **Sviluppo:** tutti i file sorgente (`include/`, `src/`, `Makefile`, `colab/`) risiedono in locale in questo repository.
- **Esecuzione:** compilazione, benchmark e profilazione avvengono su **Google Colab** (clonando/aggiornando il repo in `/content/` per evitare la lentezza di Google Drive FUSE sui file dati).
- **Target GPU:** parametrizzare l'architettura nel `Makefile` (es. `ARCH ?= sm_75` per T4 Colab, facilmente adattabile a L4 `sm_89` / A100 `sm_80`).
- **Profilazione su Colab:** verificare sempre la disponibilità dei counter hardware per `ncu` (spesso ristretti su VM Colab); usare `nsys` per timeline/memcpy/streams, `cudaEvent` per timing accurato e `--ptxas-options=-v` per registri/shared memory/occupancy.

## Specifica del Tracciato (64 byte fissi per record)
Offset record `i`: `i * 64`.

| Campo | Offset | Lunghezza | Formato | Note |
| :--- | :---: | :---: | :--- | :--- |
| `REC_TYPE` | 0 | 2 | `TX` | Tipo record |
| `TX_ID` | 2 | 10 | `0000000042` | ID movimento |
| `SIGN` | 12 | 1 | `+` / `-` | Segno importo |
| `AMOUNT_CENTS` | 13 | 12 | `000000125050` | Importo in centesimi (`int64_t`) |
| `RUN_BALANCE` | 25 | 14 | *(output)* | 1 char segno (`+`/`-`) + 13 cifre zero-padded (`+0000000000000`) |
| `STATUS` | 39 | 2 | `OK` / `KO` | `KO` se `balance < -PLAFOND`, altrimenti `OK` |
| `FILLER` | 41 | 22 | spazi | Padding COBOL |
| `NEWLINE` | 63 | 1 | `\n` | Terminatore record |

## Perimetro e Scaletta Incrementale
1. **Setup & Baseline CPU:** generatore sintetico deterministico (`generator.c`), baseline sequenziale C (`cpu_baseline.c`), utility di verifica byte-per-byte e `Makefile`.
2. **CUDA V1 (Naive):** parsing diretto da Global Memory, Multi-Block Scan base (Kogge-Stone in Shared Memory), write-back diretto.
3. **CUDA V2 (Ottimizzata):** caricamento coalescente in Shared Memory per parsing (e write-back), Multi-Block Scan *work-efficient* (**Blelloch**) senza bank conflicts, **Pinned Memory** (`cudaMallocHost`).
4. **CUDA V3 (Bonus — Out-of-Core):** chunking su file grandi con **CUDA Streams** (overlap H2D / compute / D2H) e propagazione del saldo tra chunk tramite scalare `int64_t carry_balance`.
5. **Benchmark & Profilazione:** confronto CPU vs V1 vs V2 vs V3 (tempi kernel-only e end-to-end PCIe, bandwidth effettiva GB/s, speedup, analisi `nsys`/`ncu` e Roofline).

## Vincoli Tecnici e Regole di Qualità
- **Aritmetica esatta:** usare solo `int64_t` (centesimi), mai `float`/`double`.
- **Correttezza:** ogni versione CUDA deve produrre un output **identico byte-per-byte** alla baseline CPU, anche per `N` non multiplo del block size e non potenza di 2.
- **Misurazioni pulite:** escludere l'I/O su disco dai tempi di calcolo; misurare separatamente solo-kernel (`cudaEvent`) e trasferimenti PCIe (`H2D + compute + D2H`).
- **Dipendenze:** solo C/C++ e CUDA Toolkit standard (nessuna libreria esterna come Thrust/CUB per lo scan, poiché l'implementazione manuale è il cuore del progetto).
- **Error checking & convenzioni del corso:** wrappare tutte le chiamate CUDA con la macro `CHECK(call)` (e `CHECK_KERNEL()` post-lancio) in `include/cuda_utils.h`, e usare `cpuSecond()` (`timespec_get`) per timing host, seguendo lo stile del Modulo 2 (`modulo-2-tosi`).
- **Dataset incrementali:** iniziare sempre test e sviluppo con file piccoli (es. `data/sample_tiny.dat`, 512 byte / 8 record, fino a pochi KB) prima di scalare a centinaia di MB su Colab.
