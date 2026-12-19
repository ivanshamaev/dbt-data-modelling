# RetailCo dbt-проект

dbt-модели RetailCo (пять контуров методологий) и всё необходимое для их
прогона: локальный docker-стенд и настройки Kubernetes-кластера для деплоя.

Открытый исполняемый проект для курса RetailCo. Здесь ведутся модели dbt, макросы,
тесты, запросы и стенд. Текст курса и исторические свидетельства ведутся отдельно.

Версия dbt-проекта **4.0.0**, генератора **4.1.0**. Для `shop` оплата и выдача происходят на кассе. История и ежедневная симуляция используют общие правила возврата. [Договор источника, изолированная проверка и переход](docs/generator-contract.md). Anchor использует `anc_` для якорей, `attr_` для атрибутов,
`tie_` для связей и `knot_` для кнотов. Собранные последние состояния обозначаются
`latest_anc_`, агрегаты Anchor — `agg_anc_`, факты Kimball — `fact_`.
[Соответствие старых и новых имён и переход](docs/anchor-naming.md),
[история изменений](CHANGELOG.md).

## Поток данных от генератора до витрин

[![Архитектура RetailCo. Генератор PostgreSQL наполняет ERP и CRM, StarRocks читает их через JDBC, а dbt строит 16 витрин в пяти контурах](docs/data-flow.svg)](docs/data-flow.svg)

[Открыть SVG в полном размере](docs/data-flow.svg) · [Код диаграммы](scripts/data_flow.py) · [Источники dbt](dbt/models/sources.yml) · [Каталоги StarRocks](sql/02_catalogs.sql)

[Генератор](sql/01_generator.sql) создаёт историю в PostgreSQL через `meta.seed_history()`.
Каждый вызов `meta.simulate_day()` добавляет один день. При `dbt build` адаптер
`dbt-starrocks` передаёт SQL в StarRocks. Движок читает 9 таблиц ERP и 2 таблицы
CRM через JDBC-каталог `erp_pg` и выполняет модели в порядке зависимостей dbt.

**Серые стрелки** показывают путь данных, **оранжевая** — запуск моделей через dbt,
**зелёные** — чтение и запись таблиц Iceberg. StarRocks обращается к каталогу
Lakekeeper по REST и к файлам в RustFS по S3. Звезда и витрины Kimball хранятся
внутри StarRocks в `default_catalog.analytics`.

Каждый контур публикует три сопоставимые витрины продаж, LTV и эффекта акций.
В Data Vault есть ещё `im_promo` для сравнения заказов с акцией и без неё.
Команда `make reconcile` [сверяет результаты контуров](tests/reconcile.sql),
а `make kpi` запускает [13 аналитических запросов](queries) к звезде Kimball.

<details>
<summary>Как связаны слои dbt в каждом контуре</summary>

Inmon, Kimball, Data Vault и Anchor используют общий слой `iceberg.bronze`
из 11 моделей `raw_*`. Medallion независимо читает те же источники в
`iceberg.med_bronze` через 11 моделей `brz_*`.

| Контур | Подготовка данных | Ядро или Silver | Схема витрин |
| --- | --- | --- | --- |
| [Inmon](dbt/models/inmon) | `inmon_stage` | `inmon_core` · 3НФ | `inmon_marts` |
| [Kimball](dbt/models/kimball) | `kimball_stage`, включая историю | `analytics` · измерения и факты | `analytics` |
| [Data Vault](dbt/models/vault) | `vault_stage` | `vault_core` · Hub, Link, Satellite, PIT и Bridge | `vault_marts` |
| [Anchor](dbt/models/anchor) | Ядро читает Bronze напрямую | `anchor_core` · 6НФ и последние состояния | `anchor_marts` |
| [Medallion](dbt/models/medallion) | `med_bronze` | `med_silver` · сущности и версии | `med_gold` |

Часть моделей ядер Inmon, Kimball и Data Vault читает Bronze напрямую.
Витрина `dm_promo_effect` также использует данные из `inmon_stage`.
В Anchor слой `anchor_stage` строится отдельно и не участвует в расчёте витрин.

</details>

<details>
<summary>Как обновить диаграмму</summary>

Установите Graphviz через `sudo apt-get install graphviz` в Ubuntu или
`brew install graphviz` в macOS. В Python-окружении из корня проекта выполните

```bash
python -m pip install diagrams==0.25.1
python scripts/data_flow.py
```

Скрипт обновляет `docs/data-flow.svg`. Он получает число моделей и имена витрин
из `dbt/models` и встраивает [значки и логотипы](scripts/diagram_assets)
в SVG. Для повторной генерации после установки зависимостей не нужны сеть
и запущенный стенд. При изменении связей между слоями обновите их в скрипте.

</details>

## Источники PostgreSQL

![Связи девяти таблиц ERP и двух таблиц CRM](docs/source-schema.svg)

Стрелки идут от дочерней таблицы к родительской. У заказа может быть несколько
позиций и платежей, а возврат относится к конкретной позиции. Перед объединением
платежей и позиций для расчёта выручки агрегируйте их отдельно до уровня заказа.
Пунктир показывает связь CRM с ERP по `order_no` без внешнего ключа.
Номера `ORD-X…` имитируют участия в акциях без соответствующего заказа.
Схема `meta` хранит внутреннее состояние генератора и на рисунке не показана.

[Открыть SVG](docs/source-schema.svg) · [Локальные испытания и анализ реалистичности](docs/generator-profile.md) · [Полный DDL](sql/00_init_sources.sql)

## Структура

```
dbt/                 dbt-проект retailco: bronze + 5 контуров
  models/bronze/     общий инжест источников (нейтральный)
  models/inmon/      Inmon: staging → 3NF (int_*) → dm_*
  models/kimball/    Kimball: staging → звезда (dim/fact/agg/obt) → km_*
  models/vault/      Data Vault: staging → HUB/LINK/SAT → PIT → im_*
  models/anchor/     Anchor: Bronze → ядро → views/marts, отдельный staging
  models/medallion/  Medallion: bronze → silver → gold
  macros/            кастомные макросы (multicatalog, materializations, hash)
  tests/             singular-тесты контуров (bronze/звезда/vault)
  snapshots/         снапшоты (сейчас отключены)
  profiles.yml       профиль StarRocks; packages.yml — зависимость dbt_utils
docker-compose.yml   стенд: postgres (erp/crm) + rustfs + lakekeeper + starrocks + dbt
docker/              образ dbt-runner: dbt.Dockerfile (dbt-core 1.12.5 + dbt-starrocks)
.env                 переменные стенда
Makefile             цели запуска (up, build, kpi, reconcile, …)
scripts/             скрипты проверок и операций (contours-check, reload-day, отчёты)
sql/                 DDL источников, генератор данных, каталоги StarRocks
queries/             13 KPI-запросов, бенчмарки, ресурсные отчёты
tests/               reconcile, сценарии приёмки, контракты источников
kubernetes/          kubeconfig тестового кластера + как подключаться
```

## Запуск локально

```bash
make up                 # поднять стенд (pg, rustfs, lakekeeper, starrocks, dbt)
make catalogs           # бакет + warehouse + каталоги StarRocks
make sources            # DDL источников + функции генератора (пересоздаёт схемы!)
make seed               # исходные данные (3 года истории)
make deps               # dbt deps (dbt_utils)
make build              # канонический прогон: модели + тесты
make simulate-day       # следующее состояние источника после первого захвата
make build              # захватить состояние и пересчитать модели
make kpi                # 13 KPI-запросов
make reconcile          # сверка ядер методологий
```

Отдельный контур: `make inmon | kimball | vault | anchor | medallion`.

## Деплой на Kubernetes-кластер

Кластер Beget Cloud (`a54281`), pod `stand` в ns `retailco` с docker-стендом
внутри; репозиторий копируется в `/workspace` пода.

```bash
export KUBECONFIG=$PWD/kubernetes/kubeconfig_87aa2491-f136-45db-9bef-ab3bc55d90b6.yaml
kubectl get nodes
kubectl -n retailco get pod stand            # STATUS Running
kubectl -n retailco exec stand -- docker ps  # контейнеры стенда

# доставка репозитория в под и прогон:
kubectl -n retailco cp . stand:/workspace
kubectl -n retailco exec stand -- make -C /workspace up build
```

Подробнее: `kubernetes/_how_to_connect.md`,
в исходном репо — `docs/live-run/runbook-m4-server-session.md`.
