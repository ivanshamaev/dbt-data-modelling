#!/usr/bin/env bash
# Из корня проекта на Docker Compose. Первый аргумент задаёт общий префикс схем.
set -euo pipefail
prefix=${1:-}
[[ -z "$prefix" || "$prefix" =~ ^[a-z][a-z0-9_]*_$ ]] || exit 2
export LC_ALL=C
pg=(docker compose exec -T -e "PGOPTIONS=-c max_parallel_workers_per_gather=0" postgres
    psql -X -U postgres -d retailco -v ON_ERROR_STOP=1 -qAt -F $'\t')
sr=(docker compose exec -T starrocks mysql -h127.0.0.1 -P9030 -uroot --batch --raw -N)
folder=$(mktemp -d)
trap 'rm -f "$folder"/{payments,returns,pairs,links,actual} && rmdir "$folder"' EXIT

compare() {
    "${sr[@]}" -e "$3" | sort -S 64M > "$folder/actual"
    cmp "$folder/$1" "$folder/actual"
    printf '%s\t%s\t%s\n' "$1" "$2" "$(wc -l < "$folder/actual")"
}

"${pg[@]}" -c "SELECT return_id,md5(order_line_id::text),(return_ts AT TIME ZONE 'UTC')::date,
                     qty,refund_amount,reason FROM ${prefix}erp.returns" | sort > "$folder/returns"
"${pg[@]}" -c "SELECT payment_id,md5(order_id::text),(paid_ts AT TIME ZONE 'UTC')::date,
                     method,status,amount,refunded_amount FROM ${prefix}erp.payments" | sort > "$folder/payments"
cut -f1-5 "$folder/returns" | sort > "$folder/links"
cut -f1-3 "$folder/payments" | sort > "$folder/pairs"
for contour in inmon anchor medallion; do
    case "$contour" in
        inmon) r=inmon_core.int_returns; p='inmon_core.int_payments WHERE is_current' ;;
        anchor) r=anchor_core.latest_anc_return; p=anchor_core.latest_anc_payment ;;
        medallion) r=med_silver.slv_erp__returns; p=med_silver.slv_erp__payments ;;
    esac
    compare returns "$contour" "SELECT return_id,md5(cast(order_line_id AS varchar)),cast(return_ts AS date),
                                  qty,refund_amount,reason FROM iceberg.$prefix$r"
    compare payments "$contour" "SELECT payment_id,md5(cast(order_id AS varchar)),cast(paid_ts AS date),
                                   method,status,amount,refunded_amount FROM iceberg.$prefix$p"
done
compare returns kimball "SELECT return_id,order_line_key,return_date,return_qty,refund_amt,reason
                          FROM ${prefix}analytics.fact_returns"
compare payments kimball "SELECT payment_id,order_key,paid_date,method,payment_status,payment_amt,refunded_amount
                           FROM ${prefix}analytics.fact_payments"
# В Vault проверяем только поля, сохраняемые в соответствующих связях.
compare links vault "SELECT return_id,order_line_hk,cast(return_ts AS date),return_qty,refund_amt
                     FROM iceberg.${prefix}vault_core.l_return_order_line"
compare pairs vault "SELECT payment_id,order_hk,cast(paid_ts AS date)
                     FROM iceberg.${prefix}vault_core.l_payment_order"
