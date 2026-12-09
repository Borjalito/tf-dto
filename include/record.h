#ifndef RECORD_H
#define RECORD_H

#include <stdint.h>

/*
 * Specifica del tracciato posizionale COBOL (64 byte fissi per record).
 * Offset del record i: (size_t)i * RECORD_SIZE.
 *
 * +----------+--------+-----------+------------------+-----------------------------------+
 * | Campo    | Offset | Lunghezza | Formato ASCII    | Note                              |
 * +----------+--------+-----------+------------------+-----------------------------------+
 * | REC_TYPE |      0 |         2 | "TX"             | Tipo record                       |
 * | TX_ID    |      2 |        10 | "0000000042"     | ID movimento zero-padded          |
 * | SIGN     |     12 |         1 | '+' o '-'        | Segno importo                     |
 * | AMOUNT   |     13 |        12 | "000000125050"   | Importo in centesimi (int64_t)    |
 * | BALANCE  |     25 |        14 | "+0000000000000" | 1 char segno ('+'/'-') + 13 cifre |
 * | STATUS   |     39 |         2 | "OK" / "KO"      | "KO" se balance < -PLAFOND_CENTS  |
 * | FILLER   |     41 |        22 | spazi (' ')      | Padding COBOL                     |
 * | NEWLINE  |     63 |         1 | '\n'             | Fine record                       |
 * +----------+--------+-----------+------------------+-----------------------------------+
 */

#define RECORD_SIZE         64

#define OFF_REC_TYPE        0
#define LEN_REC_TYPE        2

#define OFF_TX_ID           2
#define LEN_TX_ID           10

#define OFF_SIGN            12
#define LEN_SIGN            1

#define OFF_AMOUNT          13
#define LEN_AMOUNT          12

#define OFF_BALANCE         25
#define LEN_BALANCE         14   /* 1 byte segno ('+'/'-') + 13 cifre ASCII */
#define LEN_BALANCE_DIGITS  13

#define OFF_STATUS          39
#define LEN_STATUS          2

#define OFF_FILLER          41
#define LEN_FILLER          22

#define OFF_NEWLINE         63
#define LEN_NEWLINE         1

/* Plafond di default: 1.000,00 EUR = 100000 centesimi (sforamento se balance < -100000) */
#define DEFAULT_PLAFOND_CENTS ((int64_t)100000)

/* Valore massimo rappresentabile in 13 cifre decimali: 9.999.999.999.999 centesimi */
#define MAX_BALANCE_ABS_CENTS ((int64_t)9999999999999LL)

#endif /* RECORD_H */
