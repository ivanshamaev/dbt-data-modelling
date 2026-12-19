-- Проверяем сохранение T0 и повторяемость симуляции при смене формата даты.
BEGIN;
SET LOCAL DateStyle TO 'SQL, DMY';
SELECT meta.seed_history(date '2026-06-30',7,20,8,3);
DO $$
BEGIN
    IF (SELECT v FROM meta.config WHERE k='t0') IS DISTINCT FROM '2026-06-30'
       OR current_setting('DateStyle') <> 'SQL, DMY' THEN
        RAISE EXCEPTION 'Seed зависит от DateStyle или изменил настройки клиента';
    END IF;
END $$;
SAVEPOINT before_simulation;
SELECT meta.simulate_day(date '2026-07-01') AS first_day_stats \gset
SELECT meta.day_seed(date '2026-07-01') AS first_day_seed \gset
ROLLBACK TO SAVEPOINT before_simulation;
-- Воспроизводим значение из базы, созданной прежней версией.
UPDATE meta.config SET v='30/06/2026' WHERE k='t0';
SET LOCAL DateStyle TO 'ISO, MDY';
SELECT meta.simulate_day(date '2026-07-01') = :'first_day_stats'::jsonb
   AND meta.day_seed(date '2026-07-01') = :'first_day_seed'::double precision AS same_day \gset
\if :same_day
DO $$
BEGIN
    IF (SELECT v FROM meta.config WHERE k='t0') IS DISTINCT FROM '2026-06-30'
       OR (SELECT max(sim_date) FROM meta.simulated_days) IS DISTINCT FROM date '2026-07-01' THEN
        RAISE EXCEPTION 'Не восстановлена дата T0 или не закрыт следующий день';
    END IF;
    RAISE NOTICE 'PASS: смена DateStyle и продолжение истории со старым T0';
END $$;
\else
DO $$ BEGIN RAISE EXCEPTION 'Результат дня зависит от DateStyle'; END $$;
\endif
ROLLBACK;
