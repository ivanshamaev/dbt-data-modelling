#!/usr/bin/env bash
# Запуск из корня проекта после снимка справочников и dbt build.
set -euo pipefail
prefix=${1:-}
[[ -z "$prefix" || "$prefix" =~ ^[a-z][a-z0-9_]*_$ ]] || exit 2
dir=$(dirname "$0")
p=$(mktemp -d)
trap 'rm -f "$p"/*.tsv && rmdir "$p"' EXIT
pg=(docker compose exec -T -e "PGOPTIONS=-c max_parallel_workers_per_gather=0" postgres
    psql -X -U postgres -d retailco -v ON_ERROR_STOP=1 -qAt -F $'\t' -P null=NULL)
sr=(docker compose exec -T starrocks mysql -h127.0.0.1 -P9030 -uroot --batch --raw -N)
sed -E "s/\\b(erp|crm|meta)\\./${prefix}\\1./g" "$dir/kpi-reference.sql" |
    "${pg[@]}" > "$p/kpi-source.tsv"
for i in $(seq -w 1 13); do
    sed "s/USE analytics;/USE ${prefix}analytics;/" "queries/kpi_$i.sql" |
        "${sr[@]}" > "$p/kpi-$i.tsv"
done
sed "s/USE vault_core;/USE ${prefix}vault_core;/" queries/kpi07_from_vault.sql |
    "${sr[@]}" > "$p/pit.tsv"
"${sr[@]}" -e "SELECT mechanics,order_type,orders_cnt,revenue_amt,aov_amt
              FROM iceberg.${prefix}vault_marts.im_promo" > "$p/promo.tsv"
python3 "$dir/compare-kpi.py" "$p"
