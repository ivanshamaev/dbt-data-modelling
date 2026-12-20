"""Сравнить TSV из PostgreSQL и StarRocks по ключам группировки."""
import csv
import sys
from collections import defaultdict
from decimal import Decimal
from pathlib import Path

KEYS = dict(zip((f"{i:02}" for i in range(1, 14)), (4, 5, 1, 0, 3, 2, 1, 1, 2, 1, 2, 4, 2)))
KEYS["pit"] = 1
RATIOS = {"03": 1, "04": 3, "05": 1, "07": 1, "10": 1, "12": 1, "13": 1}


def read(path, label=None):
    groups = defaultdict(dict)
    with path.open(encoding="utf-8") as stream:
        for row in csv.reader(stream, delimiter="\t", quoting=csv.QUOTE_NONE):
            group = label or row.pop(0)
            width = KEYS["pit" if group == "intervals" else group]
            key = tuple(row[:width])
            if key in groups[group] or len(row) <= width:
                raise ValueError(f"{path} — повтор или неверная строка {group} {key}")
            groups[group][key] = [Decimal(x) if x != "NULL" else None for x in row[width:]]
    return groups


def compare(label, expected, actual, ratios=0):
    missing = expected.keys() - actual.keys()
    extra = actual.keys() - expected.keys()
    different = 0
    max_delta = Decimal(0)
    for key in expected.keys() & actual.keys():
        left, right = expected[key], actual[key]
        for i, (a, b) in enumerate(zip(left, right, strict=True)):
            if a == b:
                continue
            if i >= len(left) - ratios and a is not None and b is not None:
                max_delta = max(max_delta, abs(a - b))
                if abs(a - b) <= Decimal("0.000001"):
                    continue
            if different < 3:
                print(label, key, i, a, b, file=sys.stderr)
            different += 1
            break
    print(label, len(expected), len(actual), len(missing), len(extra), different,
          f"{max_delta:.3g}", sep="\t")
    return not (missing or extra or different)


def main(folder):
    source = read(folder / "kpi-source.tsv")
    pit = read(folder / "pit.tsv")
    print("query\tpg\tsr\tmissing\textra\tmismatch\tmax_ratio_delta")
    checks = []
    for k in KEYS:
        if not source[k] and k != "09":
            raise ValueError(f"Нет эталона {k}")
        if k != "pit":
            actual = read(folder / f"kpi-{k}.tsv", k)
            checks.append(compare(k, source[k], actual[k], RATIOS.get(k, 0)))
    for method in ("pit", "intervals"):
        checks.append(compare(method, source["pit"], pit[method]))
    checks.append(compare("im_promo", source["13"], read(folder / "promo.tsv", "13")["13"], 1))
    return 0 if all(checks) else 1


if __name__ == "__main__":
    sys.exit(main(Path(sys.argv[1])))
