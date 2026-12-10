-- alfa_advanced_store · opcional: as tabelas são criadas sozinhas no primeiro start.
-- Use este arquivo só se o seu usuário do banco não tiver permissão de CREATE.

CREATE TABLE IF NOT EXISTS `alfa_advanced_store_shops` (`id` INT NOT NULL AUTO_INCREMENT, `data` LONGTEXT NOT NULL, PRIMARY KEY (`id`));
CREATE TABLE IF NOT EXISTS `alfa_advanced_store_settings` (`id` INT NOT NULL, `data` LONGTEXT NOT NULL, PRIMARY KEY (`id`));
CREATE TABLE IF NOT EXISTS `alfa_advanced_store_sales` (
    `id` INT NOT NULL AUTO_INCREMENT, `shop_id` INT NOT NULL, `tx` VARCHAR(12) NOT NULL, `passport` VARCHAR(64) NULL, `name` VARCHAR(80) NULL,
    `cashier` VARCHAR(80) NULL, `method` VARCHAR(10) NOT NULL, `total` INT NOT NULL, `items` TEXT NOT NULL, `at` INT NOT NULL,
    PRIMARY KEY (`id`), KEY `alfa_store_sales_shop` (`shop_id`, `at`), KEY `alfa_store_sales_tx` (`tx`)
);
CREATE TABLE IF NOT EXISTS `alfa_advanced_store_logs` (
    `id` INT NOT NULL AUTO_INCREMENT, `shop_id` INT NULL, `kind` VARCHAR(20) NOT NULL, `passport` VARCHAR(64) NULL, `author` VARCHAR(80) NOT NULL,
    `text` VARCHAR(255) NOT NULL, `at` INT NOT NULL, PRIMARY KEY (`id`), KEY `alfa_store_logs_at` (`at`), KEY `alfa_store_logs_shop` (`shop_id`)
);
