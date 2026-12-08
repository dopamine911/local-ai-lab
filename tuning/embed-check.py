#!/usr/bin/env python3
"""Check that `embed` and `rerank` give the same answers before and after an engine change.

  tuning/embed-check.py save  runs/<file>.json      # before: store vectors and scores for fixed texts
  tuning/embed-check.py check runs/<file>.json      # after: compare (cosine per text, rerank order and scores)

Good: every cosine >= 0.999 and the same rerank order. Document and memory search depend on unchanged vectors.
Uses zaphod's llama-swap (ZAPHOD_KEY from ~/llama-swap/.env). Written for #73 (llama.cpp v1.1.1).
"""
import json, math, os, sys, urllib.request

BASE = "http://127.0.0.1:8080"
TEXTS = [
    "The R9700 has 32 GB of memory and sits in the x16 slot.",
    "How do I restart the llama-swap container after a config change?",
    "Sourdough needs a starter, flour, water and salt.",
    "def add(a, b):\n    return a + b",
]
QUERY = "how to restart a docker service"
DOCS = [
    "Run docker compose restart in the folder with compose.yaml.",
    "Bread rises because yeast makes carbon dioxide.",
    "systemctl restart docker restarts the Docker daemon itself.",
    "The watchdog sends phone alerts when a card gets hot.",
]


def key():
    for line in open(os.path.expanduser("~/llama-swap/.env")):
        if line.startswith("ZAPHOD_KEY="):
            return line.split("=", 1)[1].strip()
    sys.exit("ZAPHOD_KEY not found")


def post(path, body):
    req = urllib.request.Request(BASE + path, data=json.dumps(body).encode(), headers={
        "Authorization": "Bearer " + key(), "Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(req, timeout=300))


def measure():
    emb = post("/v1/embeddings", {"model": "embed", "input": TEXTS})
    vecs = [d["embedding"] for d in sorted(emb["data"], key=lambda d: d["index"])]
    rr = post("/v1/rerank", {"model": "rerank", "query": QUERY, "documents": DOCS})
    scores = {r["index"]: r["relevance_score"] for r in rr["results"]}
    return {"vectors": vecs, "rerank": [scores[i] for i in range(len(DOCS))]}


def cos(a, b):
    return sum(x * y for x, y in zip(a, b)) / (math.sqrt(sum(x * x for x in a)) * math.sqrt(sum(y * y for y in b)))


def main():
    if len(sys.argv) != 3 or sys.argv[1] not in ("save", "check"):
        sys.exit(__doc__)
    now = measure()
    if sys.argv[1] == "save":
        json.dump(now, open(sys.argv[2], "w"))
        print(f"saved {len(now['vectors'])} vectors (dim {len(now['vectors'][0])}), rerank {now['rerank']}")
        return
    old = json.load(open(sys.argv[2]))
    cs = [cos(a, b) for a, b in zip(old["vectors"], now["vectors"])]
    order = lambda s: sorted(range(len(s)), key=lambda i: -s[i])
    same = order(old["rerank"]) == order(now["rerank"])
    print("embed cosine:", " ".join(f"{c:.5f}" for c in cs))
    print("rerank before:", " ".join(f"{s:.4f}" for s in old["rerank"]))
    print("rerank after: ", " ".join(f"{s:.4f}" for s in now["rerank"]), "| order", "same" if same else "CHANGED")
    ok = min(cs) >= 0.999 and same
    print("EMBED-CHECK", "OK" if ok else "DIFFERENT")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
