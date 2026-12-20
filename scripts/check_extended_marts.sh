#!/usr/bin/env bash
# Сверка независимых расчётов после сборки на одном состоянии PostgreSQL.
set -euo pipefail
PG=(docker compose exec -T postgres psql -X -U postgres -d retailco -v ON_ERROR_STOP=1 -qAt -F $'\t')
SR=(docker compose exec -T starrocks mysql -h127.0.0.1 -P9030 -uroot --batch --raw -N)
work=$(mktemp -d)
trap 'rm -f "$work/expected" "$work/actual"; rmdir "$work"' EXIT

check_rows() {
    local label="$1" sql="$2"
    "${SR[@]}" -e "$sql" >"$work/actual"
    if ! cmp -s "$work/expected" "$work/actual"; then
        echo "Расхождение в $label" >&2
        diff -u "$work/expected" "$work/actual" | head -30 >&2 || true
        exit 1
    fi
    echo "$label — совпало строк $(wc -l <"$work/actual")"
}

"${PG[@]}" >"$work/expected" <<'SQL'
SELECT r.return_ts::date, o.channel::text, count(*), sum(r.qty), sum(r.refund_amount)
FROM erp.returns r
JOIN erp.order_lines l USING (order_line_id)
JOIN erp.orders o USING (order_id)
GROUP BY 1, 2 ORDER BY 1, 2;
SQL
for mart in inmon_marts.dm_returns_daily anchor_marts.agg_anc_returns_daily; do
    check_rows "$mart" "SELECT return_date, channel, returns_cnt, returned_qty, refund_amt
                        FROM iceberg.$mart ORDER BY 1, 2"
done

# Контроль по сумме заголовка заказа, без повторного расчёта из строк продаж.
"${PG[@]}" >"$work/expected" <<'SQL'
WITH refunds AS (
    SELECT l.order_id, sum(r.refund_amount) AS amt
    FROM erp.returns r JOIN erp.order_lines l USING (order_line_id)
    GROUP BY 1
)
SELECT o.order_ts::date, o.channel::text, sum(o.total_amount), sum(coalesce(r.amt,0)),
       sum(o.total_amount - coalesce(r.amt,0))
FROM erp.orders o LEFT JOIN refunds r USING (order_id)
WHERE o.status IN ('paid','shipped','delivered','returned')
GROUP BY 1, 2 ORDER BY 1, 2;
SQL
for mart in inmon_marts.dm_net_sales_daily anchor_marts.agg_anc_net_sales_daily; do
    check_rows "$mart" "SELECT sales_date, channel, gross_revenue_amt, refund_amt, net_revenue_amt
                        FROM iceberg.$mart ORDER BY 1, 2"
done

marts=(inmon_marts.dm_inventory_daily vault_marts.im_inventory_daily anchor_marts.agg_anc_inventory_daily)
keys='snap_date, store_id, product_id'
"${PG[@]}" -c "SELECT $keys, qty_on_hand, qty_reserved, qty_on_hand - qty_reserved
                FROM erp.inventory ORDER BY 1, 2, 3" >"$work/expected"
for mart in "${marts[@]}"; do
    check_rows "$mart" "SELECT $keys, qty_on_hand, qty_reserved, qty_available
                        FROM iceberg.$mart ORDER BY 1, 2, 3"
done

# В PostgreSQL есть только текущая категория. Историю независимо ведёт Kimball.
"${SR[@]}" -e "SELECT $keys, category_id FROM analytics.fact_inventory_daily ORDER BY 1, 2, 3" >"$work/expected"
for mart in "${marts[@]}"; do
    check_rows "$mart (категория на дату)" "SELECT $keys, category_id FROM iceberg.$mart ORDER BY 1, 2, 3"
done
