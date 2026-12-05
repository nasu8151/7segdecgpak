// lutsearch.c — 7 セグメントデコーダを「共有中間 LUT k 個 + 出力 LUT 7 個」で作れるか総当たりで探す
//
// 使い方: lutsearch K I JLO JHI SEG0 SEG1 ... SEG6 [MAXSOL]
//   K       : 共有中間 LUT の数
//   I       : 中間 LUT の 1 個目に使う候補番号（並列実行用。1 プロセスで 1 個の I を探索する）。
//             -1 を指定すると、探索せずに候補の数を "ncand N" と出力して終了する
//   JLO JHI : 中間 LUT の 2 個目に使う候補番号の範囲 [JLO, JHI)。K < 2 のときは無視する
//             （候補番号は i < j < ... の順に選ぶので、実際の下限は max(JLO, I+1)）
//             K = 0 のときは I も無視して全体（組み合わせ 1 通り）を調べる
//   SEGn    : セグメント n（a〜g の順）の真理値表。16bit の 16進数で、bit x が入力値 x のときの出力
//   MAXSOL  : 解を MAXSOL 個見つけたら終了する（省略または 0 で最後まで探索）
//
// 探索順は (1 個目, 2 個目, ...) の辞書順。I と [JLO, JHI) の範囲を辞書順に並べてつなげると、
// 全体の探索順と一致する（seg7lut.py はこの性質を使って、分割に依存しない打ち切りを行う）。
//
// モデル:
//   - 入力はラッチ出力 q[0..3] の 4 本
//   - 中間 LUT は q のうち 3 本以下の任意関数（3LUT か 2LUT 1 個に収まるもの）
//   - 各セグメントは「q、中間 LUT、他のセグメント出力」から選んだ 3 本の関数（3LUT 1 個）
//   - 4LUT は 1 個だけなので、4 本の関数にできるのはセグメント 1 本だけ
//
// 出力: 見つかった解ごとに 1 行「中間LUTの真理値表(16進) ...」。最後に "found N"。
// 結線の復元と Verilog 生成は seg7lut.py が行う。
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef unsigned __int128 u128;

#define MAXSIG 32
#define MAXCAND 1024

static int px[120], py[120];
static unsigned cand[MAXCAND];
static u128 cand_sep[MAXCAND];
static int ncand;
static u128 seg_sep[7];
static int K;
static long found, maxsol;

// 真理値表 t が区別する入力ペア（120 組）のマスク。
// f が信号集合 S の関数である ⇔ f が区別するペアをすべて S のどれかが区別する
static u128 sep(unsigned t) {
    u128 m = 0;
    for (int i = 0; i < 120; i++)
        if (((t >> px[i]) ^ (t >> py[i])) & 1) m |= (u128)1 << i;
    return m;
}

static int cover(const u128 *s, int n, u128 d, int width) {
    for (int a = 0; a < n; a++)
        for (int b = a + 1; b < n; b++) {
            u128 ab = s[a] | s[b];
            if ((ab & d) == d) return 1;
            for (int c = b + 1; c < n; c++) {
                u128 abc = ab | s[c];
                if ((abc & d) == d) return 1;
                if (width == 4)
                    for (int e = c + 1; e < n; e++)
                        if (((abc | s[e]) & d) == d) return 1;
            }
        }
    return 0;
}

// 3 入力で作れるセグメントを作れるだけ作る（作ったものは次の入力に使える）。
// 行き詰まったら、4LUT を使うセグメントの選び方をすべて試す
static int complete(u128 *s, int n, unsigned done, int used4) {
    for (int prog = 1; prog;) {
        prog = 0;
        for (int i = 0; i < 7; i++)
            if (!(done >> i & 1) && cover(s, n, seg_sep[i], 3)) {
                done |= 1u << i;
                s[n++] = seg_sep[i];
                prog = 1;
            }
    }
    if (done == 0x7f) return 1;
    if (used4) return 0;
    for (int i = 0; i < 7; i++)
        if (!(done >> i & 1) && cover(s, n, seg_sep[i], 4)) {
            u128 t[MAXSIG];
            memcpy(t, s, n * sizeof(u128));
            t[n] = seg_sep[i];
            if (complete(t, n + 1, done | 1u << i, 1)) return 1;
        }
    return 0;
}

static int pick[16];

static int task_i, task_jlo, task_jhi;

static void rec(u128 *base, int depth, int start) {
    if (maxsol && found >= maxsol) return;
    if (depth == K) {
        u128 s[MAXSIG];
        memcpy(s, base, (4 + K) * sizeof(u128));
        if (complete(s, 4 + K, 0, 0)) {
            found++;
            for (int i = 0; i < K; i++) printf("%04x%c", cand[pick[i]], i + 1 < K ? ' ' : '\n');
            fflush(stdout);
        }
        return;
    }
    int lo = start, hi = ncand;
    if (depth == 0) { lo = task_i; hi = task_i + 1; }
    if (depth == 1) { if (lo < task_jlo) lo = task_jlo; if (hi > task_jhi) hi = task_jhi; }
    for (int i = lo; i < hi; i++) {
        pick[depth] = i;
        base[4 + depth] = cand_sep[i];
        rec(base, depth + 1, i + 1);
    }
}

int main(int argc, char **argv) {
    if (argc != 12 && argc != 13) {
        fprintf(stderr, "usage: %s K I JLO JHI SEG0..SEG6(hex) [MAXSOL]\n", argv[0]);
        return 2;
    }
    K = atoi(argv[1]);
    task_i = atoi(argv[2]);
    task_jlo = atoi(argv[3]);
    task_jhi = atoi(argv[4]);
    maxsol = argc == 13 ? atol(argv[12]) : 0;
    if (K < 0 || 4 + K + 7 > MAXSIG) { fprintf(stderr, "K out of range\n"); return 2; }

    int n = 0;
    for (int x = 0; x < 16; x++)
        for (int y = x + 1; y < 16; y++) { px[n] = x; py[n] = y; n++; }
    for (int i = 0; i < 7; i++) seg_sep[i] = sep((unsigned)strtoul(argv[5 + i], NULL, 16));

    unsigned var[4];
    for (int v = 0; v < 4; v++) {
        var[v] = 0;
        for (int x = 0; x < 16; x++) if ((x >> v) & 1) var[v] |= 1u << x;
    }

    // 中間 LUT の候補: q のうち 3 本の任意関数。定数・q そのもの・補元どうしの重複は除く
    static char seen[65536];
    static const int vs[4][3] = {{0,1,2}, {0,1,3}, {0,2,3}, {1,2,3}};
    for (int g = 0; g < 4; g++)
        for (int f = 0; f < 256; f++) {
            unsigned t = 0;
            for (int x = 0; x < 16; x++) {
                int idx = 0;
                for (int j = 0; j < 3; j++) idx |= ((x >> vs[g][j]) & 1) << j;
                if ((f >> idx) & 1) t |= 1u << x;
            }
            unsigned c = t < (t ^ 0xffff) ? t : (t ^ 0xffff);
            if (c == 0 || seen[c]) continue;
            int isvar = 0;
            for (int v = 0; v < 4; v++) if (c == var[v] || c == (var[v] ^ 0xffff)) isvar = 1;
            if (isvar) continue;
            seen[c] = 1;
            cand[ncand] = c;
            cand_sep[ncand] = sep(c);
            ncand++;
        }

    if (task_i < 0) {
        printf("ncand %d\n", ncand);
        return 0;
    }

    u128 base[MAXSIG];
    for (int v = 0; v < 4; v++) base[v] = sep(var[v]);
    if (K > 0 && task_i >= ncand) { fprintf(stderr, "I out of range\n"); return 2; }
    rec(base, 0, 0);
    printf("found %ld\n", found);
    return 0;
}
