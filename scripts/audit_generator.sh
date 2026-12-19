#!/usr/bin/env bash
# Сохраняет изолированный набор для повторных запросов аудитора.
set -euo pipefail
cd "$(dirname "$0")/.."
months="${2:-6}"
case "$months" in
    6) period=six ;;
    12) period=year ;;
    *) echo 'Период аудита — 6 или 12 месяцев' >&2; exit 2 ;;
esac
compose=(docker compose -p retailco-generator-check -f docker-compose.generator-test.yml)
"${compose[@]}" up -d --wait postgres
pg=("${compose[@]}" exec -T postgres)
db="generator_audit_${period}_$(date +%s)_$$"
"${pg[@]}" createdb -U postgres "$db"
printf 'База для аудита в локальном Compose-проекте retailco-generator-check — %s\n' "$db"
psql=("${pg[@]}" psql -X -q -P pager=off -U postgres -d "$db" -v ON_ERROR_STOP=1)
"${psql[@]}" < sql/00_init_sources.sql
"${psql[@]}" < sql/01_generator.sql
"${psql[@]}" < tests/generator_calendar.sql
"${psql[@]}" < tests/generator_numbering.sql
first_day="${1:-2026-06-01}"
"${psql[@]}" -v first_day="$first_day" <<'SQL'
SELECT date_trunc('month', :'first_day'::date)::date = :'first_day'::date AS starts_month \gset
\if :starts_month
SELECT version(),
       meta.seed_history((:'first_day'::date + interval '1 month - 1 day')::date,
                         extract(day FROM :'first_day'::date + interval '1 month - 1 day')::int,
                         5000,160,100);
\else
DO $$ BEGIN RAISE EXCEPTION 'Укажите первый день календарного месяца'; END $$;
\endif
SQL

check_snapshot() {
    "${psql[@]}" -c "SELECT max(sim_date) AS checked_through FROM meta.simulated_days"
    "${psql[@]}" < tests/generator_business_contracts.sql
    "${psql[@]}" < tests/generator_consistency.sql
    "${psql[@]}" < tests/generator_money.sql
}
check_snapshot

# Отдельная транзакция на день, как при последовательных make simulate-day.
for ((months_after_seed=1; months_after_seed<months; months_after_seed++)); do
    "${psql[@]}" -v first_day="$first_day" -v month_offset="$months_after_seed" <<'SQL'
WITH bounds AS (
    SELECT :'first_day'::date + make_interval(months => :month_offset) AS month_start
)
SELECT format('DO %L;', format('BEGIN PERFORM meta.simulate_day(%L::date); END', day::date))
FROM bounds
CROSS JOIN LATERAL generate_series(month_start, month_start + interval '1 month - 1 day',
                                   interval '1 day') AS dates(day)
ORDER BY day
\gexec
SQL
    check_snapshot
done
"${psql[@]}" -v first_day="$first_day" -v months="$months" < tests/generator_period.sql
