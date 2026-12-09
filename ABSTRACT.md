# Elaborazione Parallela di Tracciati Posizionali COBOL su GPU con CUDA

## Abstract

In ambito bancario e dei sistemi di pagamento (clearing interbancario, flussi batch, estratti conto scalari), enormi volumi di transazioni vengono scambiati tramite file posizionali COBOL a lunghezza fissa. L'elaborazione tradizionale di questi flussi — lettura del record, aggiornamento del saldo progressivo, verifica di eventuali sforamenti di plafond e riscrittura del tracciato formattato — presenta una dipendenza di dato apparentemente sequenziale tra record consecutivi ed è caratterizzata da una bassa intensità aritmetica (carico fortemente *memory-bound*).

Questo progetto propone la progettazione, l'implementazione e l'analisi prestazionale in **CUDA** di una pipeline parallela per l'elaborazione su GPU di tracciati posizionali COBOL da **64 byte per record** su dataset di grandi dimensioni (fino a centinaia di MB / milioni di record), utilizzando aritmetica intera esatta a 64 bit (`int64_t` in centesimi) per evitare errori di arrotondamento in virgola mobile. La pipeline si articola in tre fasi:

1. **Parallel Parsing (Map):** decodifica parallela dei campi ASCII (`SIGN`, `AMOUNT_CENTS`) dal buffer grezzo in Global Memory verso un array di importi interi con segno.
2. **Multi-Block Parallel Prefix Sum (Scan):** risoluzione della dipendenza sequenziale per il calcolo del saldo progressivo (`RUN_BALANCE`) su milioni di record di lunghezza arbitraria.
3. **Validazione e Write-back:** verifica dello sforamento della soglia di plafond (`OK`/`KO`) e formattazione parallela dei campi di output in ASCII posizionale *zero-padded* direttamente nel buffer del tracciato.

Lo sviluppo segue un approccio incrementale verificato **byte-per-byte** rispetto a una baseline sequenziale in C:

- **Versione V1 (Naive):** parsing e write-back diretti in Global Memory (accessi *strided*) e Multi-Block Scan basato su algoritmo di **Kogge-Stone** in Shared Memory.
- **Versione V2 (Ottimizzata):** caricamento e scrittura cooperativi **coalescenti** tramite Shared Memory, Multi-Block Scan *work-efficient* (**Blelloch**) con rimozione dei *Shared Memory Bank Conflicts* e utilizzo di **Pinned Memory** (`cudaMallocHost`) per accelerare i trasferimenti su bus PCIe.
- **Versione V3 (Estensione Out-of-Core):** gestione di file superiori alla capacità della VRAM tramite suddivisione in chunk, propagazione del saldo tramite scalare `carry_balance` e sovrapposizione di trasferimenti e calcolo con **CUDA Streams**.

Le diverse implementazioni vengono infine confrontate attraverso benchmark sistematici (separando tempi *kernel-only* e tempi *end-to-end* comprensivi di trasferimenti PCIe) e profilazione con gli strumenti NVIDIA Nsight, analizzando speedup, larghezza di banda effettiva, efficienza degli accessi in memoria e posizionamento sul **Roofline Model**.
