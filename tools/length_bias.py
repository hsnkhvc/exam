#!/usr/bin/env python3
"""Doğru şıkkın uzunluğundan belli olup olmadığını ölçer: doğru şıkkın tek başına en uzun olduğu sorular.

Kullanım: length_bias.py [--list <dosya>]   (--list: o dosyadaki soruları şıklarıyla yazar)
"""
import collections
import glob
import json
import sys


def questions(path):
    data = json.load(open(path))
    if "groups" in data:
        for g in data["groups"]:
            if g["kind"] != "anlam-bozan":
                for q in g["questions"]:
                    yield g["kind"], q["id"], q["prompt"], q["options"], q["answer"], q
        return

    def walk(x):
        if isinstance(x, dict):
            a = next((x[k] for k in ("answerIndex", "answer") if isinstance(x.get(k), int)), None)
            if isinstance(x.get("options"), list) and a is not None:
                yield x.get("kind", "soru"), x.get("id", ""), x.get("text", x.get("prompt", "")), x["options"], a, x
            for v in x.values():
                yield from walk(v)
        elif isinstance(x, list):
            for v in x:
                yield from walk(v)
    yield from walk(data)


def longest(options, answer):
    lengths = [len(o) for o in options]
    return lengths[answer] == max(lengths) and lengths.count(max(lengths)) == 1


if __name__ == "__main__":
    if sys.argv[1:2] == ["--list"]:
        for kind, qid, prompt, options, answer, _ in questions(sys.argv[2]):
            if longest(options, answer):
                print(f"[{qid}] {kind}: {prompt}")
                for i, o in enumerate(options):
                    print(f"   {'*' if i == answer else ' '}{len(o):3} {o}")
    else:
        for path in sorted(glob.glob("Content/*.json") + glob.glob("Content/deneme/*.json")):
            total, hit = collections.Counter(), collections.Counter()
            for kind, _, _, options, answer, _ in questions(path):
                for k in (kind, "TOPLAM"):
                    total[k] += 1
                    hit[k] += longest(options, answer)
            print(path, " ".join(f"{k}={hit[k]}/{total[k]}" for k in total), f"%{100 * hit['TOPLAM'] / max(total['TOPLAM'], 1):.0f}")
