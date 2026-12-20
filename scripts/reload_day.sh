#!/usr/bin/env bash
# Повторное чтение источников с заданного бизнес-дня и пересчёт всех зависимых слоёв.
# Выбор по source охватывает независимые входы всех пяти контуров.
set -euo pipefail
DAY="${DAY:?укажите DAY=YYYY-MM-DD}"
ONLY="${ONLY:-all}"
[[ "$DAY" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] || { echo 'Неверный формат DAY' >&2; exit 1; }
[[ "$(date -d "$DAY" +%F)" == "$DAY" ]] || { echo 'Неверная дата DAY' >&2; exit 1; }
case "$ONLY" in
  all|tag:bronze) selection=('path:models') ;;
  raw_erp__*|raw_crm__*|erp__*|crm__*)
    # Прежние имена raw_* по-прежнему принимаются в командной строке.
    entity="${ONLY#raw_}"
    [[ "$entity" =~ ^(erp|crm)__[a-z_]+$ && -f "dbt/models/medallion/bronze/brz_$entity.sql" ]] || {
        echo 'Неизвестный источник ONLY' >&2
        exit 1
    }
    selection=("source:${entity%%__*}_pg.${entity#*__}+") ;;
  *) echo 'ONLY должен быть all или именем источника erp__... / crm__...' >&2; exit 1 ;;
esac
EXCLUDE=()
if [ -n "${DBT_EXCLUDE:-}" ]; then
    read -r -a EXCLUDED_NAMES <<< "$DBT_EXCLUDE"
    EXCLUDE=(--exclude "${EXCLUDED_NAMES[@]}")
fi
# Абсолютная дата не зависит от часов хоста и от того, до какого дня дошла симуляция.
VARS="{reload_from_date: '$DAY'${DBT_CONTEXT:+, $DBT_CONTEXT}}"
echo "==> Повторное чтение с $DAY для ${selection[*]}"
docker compose exec -T dbt dbt build --select "${selection[@]}" --vars "$VARS" \
    --target-path target/reload "${EXCLUDE[@]}"
echo 'Готово. Проверка: make kpi && make reconcile'
