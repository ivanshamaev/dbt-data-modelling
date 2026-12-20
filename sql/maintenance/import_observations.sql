-- Разовый перенос истории с версии 4.0 до первого запуска нового графа.
-- Требуются исходные raw_* с тем же контрактом полей и пустые имена obs_*.
-- Сохраняем порядок полей, _batch_id, _loaded_at, _source и _ingest_date.
-- CREATE без IF NOT EXISTS защищает от смешивания разных историй.

CREATE TABLE iceberg.anchor_stage.obs_anc_crm__promotions PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_crm__promotions;
CREATE TABLE iceberg.anchor_stage.obs_anc_erp__customers PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__customers;
CREATE TABLE iceberg.anchor_stage.obs_anc_erp__order_lines PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__order_lines;
CREATE TABLE iceberg.anchor_stage.obs_anc_erp__orders PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__orders;
CREATE TABLE iceberg.anchor_stage.obs_anc_erp__payments PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__payments;
CREATE TABLE iceberg.anchor_stage.obs_anc_erp__products PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__products;

CREATE TABLE iceberg.inmon_stage.obs_in_crm__promotions PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_crm__promotions;
CREATE TABLE iceberg.inmon_stage.obs_in_erp__customers PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__customers;
CREATE TABLE iceberg.inmon_stage.obs_in_erp__order_lines PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__order_lines;
CREATE TABLE iceberg.inmon_stage.obs_in_erp__orders PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__orders;
CREATE TABLE iceberg.inmon_stage.obs_in_erp__payments PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__payments;
CREATE TABLE iceberg.inmon_stage.obs_in_erp__products PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__products;

CREATE TABLE iceberg.kimball_stage.obs_kim_crm__promotions PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_crm__promotions;
CREATE TABLE iceberg.kimball_stage.obs_kim_erp__customers PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__customers;
CREATE TABLE iceberg.kimball_stage.obs_kim_erp__products PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__products;

CREATE TABLE iceberg.vault_stage.obs_dv_crm__promotions PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_crm__promotions;
CREATE TABLE iceberg.vault_stage.obs_dv_erp__customers PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__customers;
CREATE TABLE iceberg.vault_stage.obs_dv_erp__orders PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__orders;
CREATE TABLE iceberg.vault_stage.obs_dv_erp__products PARTITION BY _ingest_date
AS SELECT * FROM iceberg.bronze.raw_erp__products;
