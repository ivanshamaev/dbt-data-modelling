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

Схемы контуров · [Inmon](#inmon) · [Kimball](#kimball) · [Data Vault](#data-vault) · [Anchor](#anchor) · [Medallion](#medallion)

[![Потоки данных RetailCo из PostgreSQL через StarRocks к 23 витринам Inmon, Kimball, Data Vault, Anchor и Medallion](docs/data-flow.png)](docs/data-flow.png)

[Открыть PNG в полном размере](docs/data-flow.png) · [Код диаграммы](scripts/data_flow.py) · [Источники dbt](dbt/models/sources.yml) · [Каталоги StarRocks](sql/02_catalogs.sql)

[Генератор](sql/01_generator.sql) создаёт историю в PostgreSQL через `meta.seed_history()`.
Каждый вызов `meta.simulate_day()` добавляет один день. При `dbt build` адаптер
`dbt-starrocks` передаёт SQL в StarRocks. Движок читает 9 таблиц ERP и 2 таблицы
CRM через JDBC-каталог `erp_pg` и выполняет модели в порядке зависимостей dbt.

**Серые стрелки** показывают путь данных, **оранжевая** — запуск моделей через dbt,
**зелёные** — чтение и запись таблиц Iceberg. StarRocks обращается к каталогу
Lakekeeper по REST и к файлам в RustFS по S3. Звезда и витрины Kimball хранятся
внутри StarRocks в `default_catalog.analytics`.

Каждый контур публикует три сопоставимые витрины продаж, LTV и эффекта акций.
В Inmon и Anchor дополнительно доступны возвраты, чистая выручка и остатки.
В Data Vault есть ещё витрины остатков и продаж по механикам акций.

| Команда | Что проверяет |
| --- | --- |
| `make contours-check` | Все 11 входов каждого контура достигают ядра, звезды или Silver. Витрины не читают исходные таблицы напрямую. |
| `make reconcile` | [Общие показатели пяти контуров](tests/reconcile.sql). |
| `make reconcile-extra` | [Возвраты, чистую выручку и остатки](scripts/check_extended_marts.sh) по данным PostgreSQL. Категории товаров на дату снимка сверяются с историей Kimball. |
| `make kpi` | Выполняет [13 аналитических запросов](queries) к звезде Kimball. |

Для обеих сверок сначала выполните `make build` и оставьте источники без изменений
до конца проверки. При `make reconcile-extra` сравниваются все строки остатков.

<details>
<summary>Как связаны слои dbt в каждом контуре</summary>

Каждый из пяти контуров самостоятельно читает 11 таблиц PostgreSQL через
`source('erp_pg', …)` и `source('crm_pg', …)`. Запуск любого контура на пустом
стенде требует только источников и каталогов. В Inmon, Kimball, Data Vault
и Anchor входом служат модели `stg_*`. В Medallion это модели `brz_*`.

| Контур | Подготовка данных | Ядро или Silver | Схема витрин |
| --- | --- | --- | --- |
| [Inmon](dbt/models/inmon) | `inmon_stage` | `inmon_core` · 3НФ | `inmon_marts` |
| [Kimball](dbt/models/kimball) | `kimball_stage`, включая историю | `analytics` · измерения и факты | `analytics` |
| [Data Vault](dbt/models/vault) | `vault_stage` | `vault_core` · Hub, Link, Satellite, PIT и Bridge | `vault_marts` |
| [Anchor](dbt/models/anchor) | `anchor_stage` | `anchor_core` · 6НФ и последние состояния | `anchor_marts` |
| [Medallion](dbt/models/medallion) | `med_bronze` | `med_silver` · сущности и версии | `med_gold` |

В PostgreSQL хранится последнее состояние изменяемых строк. При каждом
запуске контур обновляет свой текущий срез. Модели `obs_*` сохраняют в его
схеме `*_stage` только новые наблюдения, нужные для истории. Сравниваются все
поля источника, включая `updated_at`. При повторе время первого наблюдения
остаётся прежним. Остатки, возвраты и участия в акциях загружаются по дням.
Для CRM датой загрузки участия служит `sync_ts`.

Чтобы видеть одинаковую историю, запускайте все контуры на одном состоянии
источников до следующего `make simulate-day`. Если контур пропустил изменение,
которое уже перезаписано в PostgreSQL, восстановить его из источника нельзя.
На стенде с общей Bronze до первой сборки выполните
[перенос истории](sql/maintenance/README.md#перенос-истории-из-общей-bronze).
Новые `obs_*` автоматически её не импортируют.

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

## Потоки данных по контурам

Каждая стрелка между моделями показывает прямую зависимость в dbt.
**Синие линии** ведут к витринам, **серый пунктир** обозначает остальные
зависимости. Нажмите на схему, чтобы открыть PNG в полном размере.

### Inmon

Все 11 таблиц staging передают данные в ядро 3НФ. Витрины читают только ядро.
`make contours-check` проверяет оба условия по графу dbt.

[![Inmon. Потоки из PostgreSQL через inmon_stage и ядро 3НФ к шести витринам inmon_marts](docs/data-flow-inmon.png)](docs/data-flow-inmon.png)

| Витрина | Что показывает |
| --- | --- |
| `dm_sales_daily` | Валовые продажи по дате заказа и каналу, включая впоследствии возвращённые товары. |
| `dm_net_sales_daily` | Выручку за вычетом возвратов по дате исходного заказа и каналу. Частичные возвраты суммируются по строке заказа. |
| `dm_returns_daily` | Число событий, количество возвращённых единиц товара и сумму возвратов по дате возврата и каналу. |
| `dm_inventory_daily` | Остаток, резерв и доступное количество по дню, магазину и товару с категорией на день снимка. |
| `dm_customer_ltv` | Выручку по сегментам клиентов на конец дня заказа. |
| `dm_promo_effect` | Заказы и выручку с акциями и без них. Заказ с несколькими акциями учитывается один раз. |

В `int_promo_participation` ядро связывает CRM и ERP по номеру заказа.
Участия без совпадения сохраняются с пустым `order_id`. Условия акций хранятся
в `int_promotion_versions` с точностью до времени изменения в CRM.
Серый пунктир у акций и платежей показывает, что история доступна в ядре.
Платежи используются для независимой проверки чистой выручки.

### Kimball

Факт `fact_sales` связывает строки заказов с версиями измерений на дату продажи.
Из него строятся продажи по дням и LTV. Для оценки акций `obt_sales` объединяет
факт с данными CRM. Календарь `dim_date` генерируется отдельно.

[![Kimball. История измерений, факты звезды и связи с витринами в analytics](docs/data-flow-kimball.png)](docs/data-flow-kimball.png)

### Data Vault

В `b_order_effective_state` сходятся история статусов и суммы заказов.
Витрина `im_promo` показывает результат по механикам акций, а `im_promo_effect`
группирует его по заказам с акцией и без неё.
Хаб `h_category` хранит ключ категории. Спутник `s_category_erp` сохраняет
изменения названия и родительской категории по времени наблюдения.
Модель `b_product_categories` определяет категорию товара на дату снимка
по истории `s_product_erp`. Витрина `im_inventory_daily` объединяет её
с остатками из `s_inventory_daily` и последними названиями из справочника.

[![Data Vault. Хабы, связи, спутники, Business Vault и пять витрин vault_marts](docs/data-flow-vault.png)](docs/data-flow-vault.png)

### Anchor

Модели `latest_anc_order` и `latest_anc_order_line` собирают состояние заказов
и их строк из отдельных атрибутов и связей. Для LTV сегмент клиента определяется
по истории `attr_customer_segment` на дату заказа.

| Витрина | Как собираются данные |
| --- | --- |
| `agg_anc_returns_daily` | Каждый возврат из `latest_anc_return` связан со строкой заказа. Дата события и канал определяют группу. |
| `agg_anc_net_sales_daily` | Суммы продаж, возвратов и платежей сначала считаются отдельно по заказу. Чистая выручка относится к дате заказа и сверяется с оплатой за вычетом возмещений. |
| `agg_anc_inventory_daily` | Остаток и резерв соединяются по дате, магазину и товару. Категорию на день снимка определяет `tie_product_category`. |

В PostgreSQL хранится текущее состояние платежа. `obs_anc_erp__payments`
сохраняет наблюдения для истории его атрибутов. Повторная загрузка
того же состояния не меняет время первого наблюдения.

[![Anchor. Потоки через якоря, кноты, атрибуты и связи к состояниям и витринам anchor_marts](docs/data-flow-anchor.png)](docs/data-flow-anchor.png)

### Medallion

Каждой из 11 таблиц PostgreSQL соответствует пара моделей Bronze и Silver.
Все три витрины Gold используют заказы и их строки. LTV дополнительно учитывает
историю клиентов, а эффект акций — участия из CRM.

[![Medallion. Одиннадцать потоков через med_bronze и med_silver к трём витринам med_gold](docs/data-flow-medallion.png)](docs/data-flow-medallion.png)

<details>
<summary>Как обновить общую схему и схемы контуров</summary>

Установите Graphviz и Cairo через `sudo apt-get install graphviz libcairo2` в Ubuntu
или `brew install graphviz cairo` в macOS. В Python-окружении из корня проекта выполните

```bash
python -m pip install diagrams==0.25.1 cairosvg==2.8.2
python scripts/data_flow.py
cairosvg docs/data-flow.svg --output-width 3840 -b white -o docs/data-flow.png
```

Общая схема использует имена моделей из `dbt/models` и
[локальные значки](scripts/diagram_assets). Для обновления пяти отдельных PNG
нужен актуальный `dbt/target/manifest.json`. На запущенном стенде с установленными
зависимостями dbt выполните

```bash
make contours-check
python scripts/contour_flows.py
```

Если манифест уже актуален, достаточно второй команды. [Генератор схем](scripts/contour_flows.py)
читает зависимости из манифеста и выделяет все пути к витринам. При добавлении
или переименовании моделей обновите их расположение в функции `layout`.

</details>

[Результаты проверки на StarRocks и PostgreSQL](docs/validation/postgresql-2026-12-20/README.md)

[Аудит пяти контуров на 730 днях данных](docs/validation/two-years-2026-12-20/README.md)

## Структура

```
dbt/                 dbt-проект retailco, 5 независимых контуров
  models/sources.yml источники PostgreSQL через JDBC
  models/inmon/      Inmon: staging → 3NF (int_*) → dm_*
  models/kimball/    Kimball: staging → звезда (dim/fact/agg/obt) → km_*
  models/vault/      Data Vault: staging → Raw Vault и Business Vault → im_*
  models/anchor/     Anchor: staging → ядро 6НФ и latest_anc_* → agg_anc_*
  models/medallion/  Medallion: bronze → silver → gold
  macros/            кастомные макросы (multicatalog, materializations, hash)
  tests/             проверки данных и общие шаблоны тестов dbt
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
make reconcile-extra    # возвраты, чистая выручка и остатки
```

Для запуска одного контура выберите `make inmon`, `make kimball`, `make vault`,
`make anchor` или `make medallion`. Команда `make contours-check` проверяет
пути от источников до ядра, зависимости витрин и отсутствие межконтурных ссылок.

Чтобы повторно загрузить таблицу с заданного дня во всех контурах и пересчитать
её потомков, выполните `make reload-day DAY=2026-10-10 ONLY=erp__orders`.
Без `ONLY` команда обрабатывает все источники. Дата ограничивает инкрементальные
чтения. Текущие срезы обновляются полностью.

## Стенд на VPS

Для нового стенда скопируйте [настройки Compose](docker/compose.vps.yml) в
`docker-compose.override.yml` в корне проекта **до** `make up`. Используйте
Docker Compose с поддержкой `!override`. Сервисы доступны внутри сети Compose.
Для команды `make catalogs` порт Lakekeeper привязан к `127.0.0.1:8181`.
Для RustFS установлен лимит в 65 536 открытых файлов. При одновременной
сборке нескольких схем StarRocks открывает много S3-соединений.
У StarRocks 4.1 отдельные тома для метаданных FE и данных BE.
На уже работающем стенде перед сменой томов сохраните и перенесите данные
из `/data/deploy/starrocks/fe/meta` и `/data/deploy/starrocks/be/storage`
остановленного контейнера.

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
