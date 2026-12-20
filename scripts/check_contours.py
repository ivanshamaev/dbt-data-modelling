"""Проверка фактического графа dbt; запуск после чистого parse."""

import collections
import json
import sys
from pathlib import Path


def check(manifest):
    nodes = manifest["nodes"]
    models = {key: node for key, node in nodes.items() if node["resource_type"] == "model"}
    contours = {"inmon", "kimball", "vault", "anchor", "medallion"}
    sources = set(manifest.get("sources", {}))
    known = set(nodes) | sources
    inputs = collections.defaultdict(set)
    errors = []
    if not sources:
        errors.append("В manifest нет источников PostgreSQL")
    counts = collections.Counter()
    relations = collections.defaultdict(list)

    def contour(node):
        return Path(node["original_file_path"]).parts[1]

    def layer(node):
        return Path(node["original_file_path"]).parts[2]

    entry_layers = {"staging", "observations", "bronze"}
    core_layers = {"core", "star", "silver"}
    entry_models = set()
    core_ancestors = set()
    pending = []
    for key, node in nodes.items():
        if node["resource_type"] not in {"model", "test"}:
            continue
        if not node["config"].get("enabled", True):
            errors.append(f"Неожиданно отключён узел: {key}")
        for dependency in node["depends_on"]["nodes"]:
            if dependency not in known:
                errors.append(f"Отсутствующая зависимость: {key} → {dependency}")
    for key, variants in manifest.get("disabled", {}).items():
        if any(node["resource_type"] in {"model", "test"} for node in variants):
            errors.append(f"Отключён узел: {key}")
    for key, node in models.items():
        own = contour(node)
        counts[own] += 1
        relations[node["relation_name"]].append(key)
        if own not in contours:
            errors.append(f"Модель вне пяти контуров: {key}")
        if layer(node) in entry_layers:
            entry_models.add(key)
        if layer(node) in core_layers:
            pending.append(key)
        for dependency in node["depends_on"]["nodes"]:
            if dependency in sources:
                inputs[own].add(dependency)
            if dependency in models and contour(models[dependency]) != own:
                errors.append(f"Чужой контур: {key} → {dependency}")
            if layer(node) in {"marts", "gold"}:
                if dependency not in models or layer(models[dependency]) not in core_layers | {"marts", "gold"}:
                    errors.append(f"Витрина {own} обходит ядро: {key} → {dependency}")
    while pending:
        key = pending.pop()
        if key not in core_ancestors:
            core_ancestors.add(key)
            pending.extend(d for d in models[key]["depends_on"]["nodes"] if d in models)
    for key in sorted(entry_models - core_ancestors):
        errors.append(f"Нет пути в ядро {contour(models[key])}: {key}")
    for name in contours:
        for source in sorted(sources - inputs[name]):
            errors.append(f"Нет прямого чтения источника: {name} → {source}")
        if counts[name] == 0:
            errors.append(f"Нет моделей контура: {name}")
    for relation, owners in relations.items():
        if len(owners) != 1:
            errors.append(f"Коллизия физического имени {relation}: {owners}")
    return counts, errors


if __name__ == "__main__":
    counts, errors = check(json.loads(Path(sys.argv[1]).read_text()))
    for name, count in sorted(counts.items()):
        print(f"Контур {name}: {count} моделей")
    if errors:
        print("\n".join(errors), file=sys.stderr)
        raise SystemExit(1)
    print("OK: граф полный, модели контуров независимы")
