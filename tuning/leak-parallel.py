#!/usr/bin/env python3
# Leak check with 2 requests at once (llama.cpp#27148 was first seen under concurrent load; cache-switch.py sends one
# request at a time, so on a 2-slot model like marvin's `big` it never has both slots busy). Written for #73 (marvin).
#   BASE_URL=http://marvin:8080/v1 API_KEY=... python3 -I tuning/leak-parallel.py big [rounds]
# Each round: 4 conversations of ~12K tokens, each with its own codeword and its own source text.
#   1. C1 + C2 at the same time (both slots busy)   2. C3 + C4 at the same time (they take over the slots)
#   3. follow-ups C1 + C3 at the same time          4. follow-ups C2 + C4 at the same time
# Every answer must name its own codeword and no other: one with another conversation's codeword is a LEAK.
# Writes tuning/runs/<date>-leak-parallel-<model>.json. Good result: leaks 0, every answer has its own codeword.
import json, os, statistics, sys, sysconfig, time, urllib.request, uuid
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

URL = os.environ.get("BASE_URL", "http://127.0.0.1:8080/v1") + "/chat/completions"
KEY = os.environ.get("API_KEY") or os.environ["ZAPHOD_KEY"]
HEADERS = {"Authorization": "Bearer " + KEY, "Content-Type": "application/json"}
if os.environ.get("ACCEPT_ENCODING"): HEADERS["Accept-Encoding"] = os.environ["ACCEPT_ENCODING"]
MODEL = sys.argv[1] if len(sys.argv) > 1 else "coder"
ROUNDS = int(sys.argv[2]) if len(sys.argv) > 2 else 2
lib = Path(sysconfig.get_paths()["stdlib"])
FILES = [["argparse.py", "inspect.py"], ["typing.py", "dataclasses.py"],
         ["subprocess.py", "tarfile.py"], ["pathlib/__init__.py", "pathlib/_local.py", "zipfile/__init__.py", "logging/__init__.py"]]


def text(files, chars):
    s = ""
    for f in files:
        if (lib / f).exists():
            s += f"\n# ==== {f}\n" + (lib / f).read_text(errors="replace")
    return s[:chars]


TEXTS = [text(f, 55_000) for f in FILES]   # about 12K tokens each, nothing shared


def ask(messages):
    body = {"model": MODEL, "messages": messages, "max_tokens": 600, "temperature": 0, "seed": 1, "stream": True,
            "stream_options": {"include_usage": True}}
    req = urllib.request.Request(URL, json.dumps(body).encode(), HEADERS)
    t0 = time.time(); first = None; content = ""; timings = {}
    with urllib.request.urlopen(req, timeout=1800) as r:
        for line in r:
            line = line.decode().strip()
            if not line.startswith("data:") or line == "data: [DONE]":
                continue
            d = json.loads(line[5:])
            delta = (d.get("choices") or [{}])[0].get("delta") or {}
            if (delta.get("content") or delta.get("reasoning_content")) and first is None:
                first = time.time()
            content += delta.get("content") or ""
            timings = d.get("timings") or timings
    return {"ttft_s": round((first or time.time()) - t0, 2), "answer": content.strip(),
            "prompt_n": timings.get("prompt_n"), "cache_n": timings.get("cache_n")}


def opening(code, body):
    return (f"Codeword for this conversation: {code}\n\nHere is some Python source code:\n{body}\n\n"
            f"Question: what is the codeword at the top of this message? Answer with the codeword only.")


def pair(convs, i, j):
    with ThreadPoolExecutor(2) as ex:
        a, b = ex.submit(ask, convs[i]), ex.submit(ask, convs[j])
        return {i: a.result(), j: b.result()}


rounds, leaks, missing = [], 0, 0
for n in range(ROUNDS):
    codes = [f"C{k + 1}-" + uuid.uuid4().hex[:8].upper() for k in range(4)]
    convs = [[{"role": "user", "content": opening(codes[k], TEXTS[k])}] for k in range(4)]
    first = {**pair(convs, 0, 1), **pair(convs, 2, 3)}
    for k in range(4):
        convs[k] += [{"role": "assistant", "content": first[k]["answer"]},
                     {"role": "user", "content": "Repeat the codeword of this conversation once more, nothing else."}]
    again = {**pair(convs, 0, 2), **pair(convs, 1, 3)}
    row = {"round": n + 1, "codewords": codes, "first": [], "again": []}
    for phase, res in (("first", first), ("again", again)):
        for k in range(4):
            r = res[k]
            r["own_codeword"] = codes[k] in r["answer"]
            r["leak_from"] = [codes[m] for m in range(4) if m != k and codes[m] in r["answer"]]
            leaks += bool(r["leak_from"]); missing += not r["own_codeword"]
            row[phase].append(r)
    rounds.append(row)
    print(f"round {n + 1}: first token " + " ".join(f"C{k + 1} {first[k]['ttft_s']}s" for k in range(4))
          + " | again " + " ".join(f"C{k + 1} {again[k]['ttft_s']}s" for k in range(4))
          + f" | own codeword {sum(r['own_codeword'] for r in row['first'] + row['again'])}/8"
          + f" | leaks {sum(bool(r['leak_from']) for r in row['first'] + row['again'])}", flush=True)

res = {"model": MODEL, "base_url": URL, "rounds": rounds, "leaks": leaks, "missing_own_codeword": missing,
       "median_ttft_first_s": statistics.median(r["ttft_s"] for x in rounds for r in x["first"]),
       "median_ttft_again_s": statistics.median(r["ttft_s"] for x in rounds for r in x["again"])}
out = Path(__file__).parent / "runs" / f"{time.strftime('%Y-%m-%d-%H%M')}-leak-parallel-{MODEL.replace('/', '-')}.json"
out.write_text(json.dumps(res, indent=1))
print(f"median first token: first {res['median_ttft_first_s']} s, again {res['median_ttft_again_s']} s; "
      f"missing own codeword {missing}; leaks {leaks}; saved {out.name}")
