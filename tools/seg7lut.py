#!/usr/bin/env python3
"""seg7lut.py — 7 セグメントデコードテーブルを GreenPAK の LUT に手動マッピングする

verilog/<品番>.sv のデコードテーブルを読み、lutsearch（C）で
「共有中間 LUT k 個 + セグメントごとの 3LUT（1 本だけ 4LUT 可）」の構成を k の小さい順に探す。
解が見つかったら結線を復元し、GP_* セルのインスタンス記述を出力する。

使い方は tools/README.md を参照。
"""
import argparse
import itertools
import os
import re
import subprocess
import sys
import threading
from concurrent.futures import ThreadPoolExecutor
from math import comb

TOOLS = os.path.dirname(os.path.abspath(__file__))
SEG_NAMES = "abcdefg"
BEGIN_MARK = "// BEGIN seg7lut"
END_MARK = "// END seg7lut"

# q[v] の真理値表（bit x = 入力値 x のときの値）
VAR = [sum(1 << x for x in range(16) if (x >> v) & 1) for v in range(4)]


def read_table(path):
    """`logic [0:15][6:0] decoder = { 7'b..., ... };` から 16 エントリを読む"""
    src = open(path, encoding="utf-8").read()
    m = re.search(r"\bdecoder\s*=\s*\{(.*?)\};", src, re.S)
    if not m:
        sys.exit(f"{path}: decoder テーブルが見つかりません")
    body = re.sub(r"//[^\n]*", "", m.group(1))
    rows = re.findall(r"7'b([01_]+)", body)
    rows = [r.replace("_", "") for r in rows]
    if len(rows) != 16 or any(len(r) != 7 for r in rows):
        sys.exit(f"{path}: 7'b のエントリが 16 個ではありません（{len(rows)} 個）")
    # rows[x] の先頭が a。セグメント s の真理値表を作る
    return [sum(1 << x for x in range(16) if rows[x][s] == "1") for s in range(7)]


def build_search():
    exe = os.path.join(TOOLS, "build", "lutsearch")
    src = os.path.join(TOOLS, "lutsearch.c")
    if not os.path.exists(exe) or os.path.getmtime(exe) < os.path.getmtime(src):
        os.makedirs(os.path.dirname(exe), exist_ok=True)
        subprocess.run(["cc", "-O3", "-march=native", "-o", exe, src], check=True)
    return exe


def plan_tasks(n, k, jobs):
    """探索を (i, jlo, jhi) のタスクに分ける。並びはそのまま探索順（辞書順）になる。

    i は中間 LUT の 1 個目の候補番号、[jlo, jhi) は 2 個目の候補番号の範囲。
    i が小さいほど後ろに続く組み合わせが多く重いので、重い i は j の範囲で分割する。
    1 タスクの重さの目安は、最も重い i=0 がおよそ jobs 個に分かれる大きさ
    （ただしタスクが多くなりすぎないよう、全体の 1/MAX_TASKS より小さくはしない）。
    """
    MAX_TASKS = 4000
    if k == 0:
        return [(0, 0, 0)]
    if k <= 2:  # 軽いので分割しない
        return [(i, 0, n) for i in range(n)]
    target = max(comb(n - 1, k - 1) / jobs, comb(n, k) / MAX_TASKS)
    tasks = []
    for i in range(n):
        if comb(n - 1 - i, k - 1) <= target:
            tasks.append((i, i + 1, n))
            continue
        jlo, acc = i + 1, 0
        for j in range(i + 1, n):
            acc += comb(n - 1 - j, k - 2)  # j を 2 個目に選んだときの組み合わせ数
            if acc >= target:
                tasks.append((i, jlo, j + 1))
                jlo, acc = j + 1, 0
        if jlo < n:
            tasks.append((i, jlo, n))
    return tasks


def run_search(exe, k, segs, jobs, first):
    """中間 LUT k 個の解を探す。first > 0 なら解を first 個集めた時点で打ち切る。

    plan_tasks で分けたタスクを jobs 本のスレッドが先頭から順に取っていく（1 タスク 1 プロセス）。
    打ち切りは「先頭から途切れずに完了したタスクの解が first 個以上」になった時点で行い、
    その中から探索順に first 個を返す。タスクの並びは探索順と一致するので、
    結果は jobs の値（＝分割のしかた）によらず同じになる。
    """
    segargs = [f"{t:04x}" for t in segs]
    out = subprocess.run([exe, str(k), "-1", "0", "0", *segargs],
                         check=True, capture_output=True, text=True).stdout
    tasks = plan_tasks(int(out.split()[1]), k, jobs)
    ntasks = len(tasks)

    results = [None] * ntasks
    procs = {}
    lock = threading.Lock()
    stop = threading.Event()

    def one(i):
        if stop.is_set():
            return
        ti, jlo, jhi = tasks[i]
        p = subprocess.Popen([exe, str(k), str(ti), str(jlo), str(jhi), *segargs, str(first)],
                             stdout=subprocess.PIPE, text=True)
        with lock:
            procs[i] = p
        stdout, _ = p.communicate()
        with lock:
            del procs[i]
            if stop.is_set() and p.returncode != 0:
                return  # 打ち切りで止めたもの
            if p.returncode != 0:
                raise subprocess.CalledProcessError(p.returncode, p.args)
            results[i] = [l for l in stdout.splitlines() if not l.startswith("found")]
            if first and not stop.is_set():
                total = 0
                for m, r in enumerate(results):
                    if r is None:
                        break
                    total += len(r)
                    if total >= first:
                        stop.set()
                        for j, q in procs.items():
                            if j > m:
                                q.kill()
                        break

    with ThreadPoolExecutor(jobs) as ex:
        for _ in ex.map(one, range(ntasks)):
            pass

    lines = []
    for r in results:
        if r is None:
            break
        lines += r
    if first:
        lines = lines[:first]
    return sorted(tuple(int(x, 16) for x in l.split()) for l in lines)


def func_of(sigs, f):
    """f が sigs（(名前, 真理値表) のリスト）の関数なら INIT を返す。IN0 が LSB"""
    tbl = {}
    for x in range(16):
        key = sum(((sigs[j][1] >> x) & 1) << j for j in range(len(sigs)))
        if tbl.setdefault(key, (f >> x) & 1) != (f >> x) & 1:
            return None
    return sum(tbl.get(key, 0) << key for key in range(1 << len(sigs)))


def depends(t):
    return [v for v in range(4) if any(((t >> x) ^ (t >> (x ^ (1 << v)))) & 1 for x in range(16))]


def reconstruct(ints, segs):
    """中間 LUT の真理値表から、全 LUT の (出力名, 入力 [(名前, 真理値表)], INIT) を作る"""
    sigs = [(f"q[{v}]", VAR[v]) for v in range(4)]
    luts = []
    for i, t in enumerate(ints):
        ins = [sigs[v] for v in depends(t)]
        luts.append((f"h{i}", ins, func_of(ins, t)))
        sigs.append((f"h{i}", t))

    def fill(sigs, luts, done, used4):
        # 3 入力で作れるものは貪欲に作り、行き詰まったら 4LUT の割り当てを総当たり
        sigs, luts, done = list(sigs), list(luts), set(done)
        progress = True
        while progress:
            progress = False
            for s in range(7):
                if s in done:
                    continue
                for c in itertools.combinations(sigs, 3):
                    init = func_of(list(c), segs[s])
                    if init is not None:
                        luts.append((f"{SEG_NAMES[s]}_out", list(c), init))
                        sigs.append((f"{SEG_NAMES[s]}_out", segs[s]))
                        done.add(s)
                        progress = True
                        break
        if len(done) == 7:
            return sigs, luts
        if used4:
            return None
        for s in range(7):
            if s in done:
                continue
            for c in itertools.combinations(sigs, 4):
                init = func_of(list(c), segs[s])
                if init is not None:
                    r = fill(sigs + [(f"{SEG_NAMES[s]}_out", segs[s])],
                             luts + [(f"{SEG_NAMES[s]}_out", list(c), init)], done | {s}, True)
                    if r:
                        return r
                    break
        return None

    return fill(sigs, luts, set(), False)


def find_zero(sigs):
    """値 0 の検出（真理値表 0x0001）を 3 本以下の信号で作れるならその LUT を返す"""
    for n in (1, 2, 3):
        for c in itertools.combinations(sigs, n):
            init = func_of(list(c), 0x0001)
            if init is not None:
                return ("zero_raw", list(c), init)
    return None


def emit(luts):
    lines = []
    for name, ins, init in luts:
        w = max(len(ins), 2)  # 1 入力は 2LUT で作る（IN1 は 0 固定）
        pins = [f".IN{i}({s[0]})" for i, s in enumerate(ins)]
        if len(ins) == 1:
            pins.append(".IN1(1'b0)")
            init = init | (init << 2)
        lines.append(f"    GP_{w}LUT #(.INIT({1 << w}'h{init:x})) u_{name.replace('[', '').replace(']', '')} "
                     f"({', '.join(pins)}, .OUT({name}));")
    return lines


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("sv", help="デコードテーブルを含む参考モデル（例: verilog/TC5068.sv）")
    ap.add_argument("--kmin", type=int, default=0, help="探索する中間 LUT 数の下限（既定 0）")
    ap.add_argument("--kmax", type=int, default=4, help="探索する中間 LUT 数の上限（既定 4）")
    ap.add_argument("-j", "--jobs", type=int, default=os.cpu_count(),
                    help="同時に動かす探索プロセスの数（既定: 論理 CPU 数）")
    ap.add_argument("--first", type=int, default=0, metavar="N",
                    help="解を N 個見つけたら打ち切る（既定 0 = 全探索）")
    ap.add_argument("--no-zero", action="store_true", help="zero_out 用の LUT を作らない")
    ap.add_argument("--replace", metavar="FILE",
                    help=f"FILE の '{BEGIN_MARK}' 〜 '{END_MARK}' の間を生成結果で置き換える")
    a = ap.parse_args()

    segs = read_table(a.sv)
    exe = build_search()

    for k in range(a.kmin, a.kmax + 1):
        print(f"k={k} を探索中...", file=sys.stderr)
        sols = run_search(exe, k, segs, a.jobs, a.first)
        print(f"k={k}: 解 {len(sols)} 個", file=sys.stderr)
        if sols:
            break
    else:
        sys.exit(f"k<={a.kmax} では解なし。--kmax を増やしてください")

    # zero_out も 1 LUT で作れる解を優先する（解の並びはソート済みなので結果は毎回同じ）
    chosen = None
    for ints in sols:
        r = reconstruct(ints, segs)
        if r is None:
            continue
        sigs, luts = r
        zero = None if a.no_zero else find_zero(sigs)
        if a.no_zero or zero:
            chosen = luts + ([zero] if zero else [])
            break
        if chosen is None:
            chosen = luts
    if chosen is None:
        sys.exit("結線の復元に失敗しました")
    if not a.no_zero and not any(n == "zero_raw" for n, _, _ in chosen):
        print("注意: zero_out を 1 LUT で作れる解がありません（zero_raw は生成していません）", file=sys.stderr)

    n4 = sum(len(i) == 4 for _, i, _ in chosen)
    n3 = sum(len(i) == 3 for _, i, _ in chosen)
    n2 = len(chosen) - n4 - n3
    print(f"LUT: 4LUT x{n4}, 3LUT x{n3}, 2LUT x{n2}（合計 {len(chosen)}）", file=sys.stderr)

    wires = [n for n, _, _ in chosen if n.startswith("h") or n == "zero_raw"]
    body = [f"    wire {', '.join(wires)};", ""] + emit(chosen)

    if a.replace:
        src = open(a.replace, encoding="utf-8").read()
        pat = re.compile(rf"([ \t]*{re.escape(BEGIN_MARK)}[^\n]*\n).*?([ \t]*{re.escape(END_MARK)})", re.S)
        if not pat.search(src):
            sys.exit(f"{a.replace}: '{BEGIN_MARK}' と '{END_MARK}' の行が見つかりません")
        src = pat.sub(lambda m: m.group(1) + "\n".join(body) + "\n" + m.group(2), src, count=1)
        open(a.replace, "w", encoding="utf-8").write(src)
        print(f"{a.replace} を更新しました", file=sys.stderr)
    else:
        print("\n".join(body))


if __name__ == "__main__":
    main()
