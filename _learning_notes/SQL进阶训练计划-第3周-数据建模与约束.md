

> [!NOTE]
> 本周主题：以电商核心交易链路为背景，从“取数”进阶到“治数”：数据清洗、主外键约束、维度建模（星型模型）与索引策略。

## 1. 环境初始化 (Setup)

> [!TIP]
> 使用 MySQL 8.0 的沙箱环境。`order_items` 初始不设主键，并插入一条完全重复的 iPhone 订单明细以模拟并发重复写入事故。

```sql
CREATE DATABASE IF NOT EXISTS sandbox_ecommerce;
USE sandbox_ecommerce;

DROP TABLE IF EXISTS order_items;
DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS products;
DROP TABLE IF EXISTS users;

CREATE TABLE users (
  id BIGINT NOT NULL AUTO_INCREMENT,
  username VARCHAR(64) NOT NULL,
  email VARCHAR(128) NULL,
  phone VARCHAR(32) NULL,
  create_time TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE products (
  sku_id BIGINT NOT NULL,
  name VARCHAR(128) NOT NULL,
  category VARCHAR(64) NOT NULL,
  price DECIMAL(10,2) NOT NULL,
  status TINYINT NOT NULL DEFAULT 1,
  create_time TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (sku_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE orders (
  order_id BIGINT NOT NULL,
  user_id BIGINT NOT NULL,
  total_amount DECIMAL(12,2) NOT NULL,
  status VARCHAR(32) NOT NULL,
  create_time TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (order_id),
  KEY idx_orders_user (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE order_items (
  id BIGINT NOT NULL AUTO_INCREMENT,
  order_id BIGINT NOT NULL,
  sku_id BIGINT NOT NULL,
  quantity INT NOT NULL,
  price DECIMAL(10,2) NOT NULL,
  amount DECIMAL(12,2) GENERATED ALWAYS AS (quantity * price) STORED,
  created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE KEY uk_order_items_id (id),
  KEY idx_order_items_order (order_id),
  KEY idx_order_items_sku (sku_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO users (username, email, phone) VALUES
('张三', 'zhangsan@example.com', '13800000001'),
('李四', 'lisi@example.com', '13800000002'),
('王五', 'wangwu@example.com', '13800000003');

INSERT INTO products (sku_id, name, category, price) VALUES
(1001, 'iPhone 15 Pro', '手机', 8999.00),
(1002, 'AirPods Pro', '耳机', 1999.00),
(1003, 'USB-C 数据线', '配件', 99.00);

INSERT INTO orders (order_id, user_id, total_amount, status, create_time) VALUES
(5001, 1, 8999.00, 'PAID', NOW()),
(5002, 1, 2098.00, 'PAID', NOW()),
(5003, 2, 99.00, 'PAID', NOW());

INSERT INTO order_items (order_id, sku_id, quantity, price, created_at) VALUES
(5001, 1001, 1, 8999.00, NOW()),
(5001, 1001, 1, 8999.00, NOW()),
(5002, 1002, 1, 1999.00, NOW()),
(5002, 1003, 1, 99.00, NOW()),
(5003, 1003, 1, 99.00, NOW());
```

### 环境数据概览

> [!NOTE]
> `order_items` 存在一组重复明细 `(order_id=5001, sku_id=1001)`，用于后续清洗与加锁演示。

#### users（示例数据）

| id | username | email | phone |
|---:|---|---|---|
| 1 | 张三 | zhangsan@example.com | 13800000001 |
| 2 | 李四 | lisi@example.com | 13800000002 |
| 3 | 王五 | wangwu@example.com | 13800000003 |

#### products（示例数据）

| sku_id | name | category | price |
|---:|---|---|---:|
| 1001 | iPhone 15 Pro | 手机 | 8999.00 |
| 1002 | AirPods Pro | 耳机 | 1999.00 |
| 1003 | USB-C 数据线 | 配件 | 99.00 |

#### orders（示例数据）

| order_id | user_id | total_amount | status |
|---:|---:|---:|---|
| 5001 | 1 | 8999.00 | PAID |
| 5002 | 1 | 2098.00 | PAID |
| 5003 | 2 | 99.00 | PAID |

#### order_items（示例数据）

| order_id | sku_id | quantity | price | amount |
|---:|---:|---:|---:|---:|
| 5001 | 1001 | 1 | 8999.00 | 8999.00 |
| 5001 | 1001 | 1 | 8999.00 | 8999.00 |
| 5002 | 1002 | 1 | 1999.00 | 1999.00 |
| 5002 | 1003 | 1 | 99.00 | 99.00 |
| 5003 | 1003 | 1 | 99.00 | 99.00 |

## 2. 题目 1：清洗与加锁 (The Purge & Lock)

- 探针：查找重复的 `(order_id, sku_id)`
- `ROW_NUMBER()` = **分组 (Partition)** + **排序 (Order)** + **计数 (Count)**。 它是 SQL 数据清洗中最精准的手术刀，哪里重复切哪里。
```sql
SELECT order_id, sku_id, COUNT(*) AS cnt
FROM order_items
GROUP BY order_id, sku_id
HAVING COUNT(*) > 1;
```

- 清洗：使用 `ROW_NUMBER()` 标记重复并删除保留之外的行

```sql
-- 第一步：定义 CTE（临时结果集），给每一行打上“排名标签”
WITH dup AS (
  SELECT id,
         -- 核心算子：分组排序打标
         ROW_NUMBER() OVER (
             PARTITION BY order_id, sku_id    -- 按“订单+商品”分组，这是判断重复的标准
             ORDER BY created_at, id          -- 按时间先后排序，id用于兜底保证确定性
         ) AS rn
  FROM order_items
)
-- 第二步：执行物理删除
DELETE oi
FROM order_items oi           -- 目标表，取别名为 oi
JOIN dup d ON d.id = oi.id    -- 与打好标签的 CTE 进行关联
WHERE d.rn > 1;               -- 核心过滤：只删除排名 > 1 的行（保留第1名）
```

- 加锁：为 `order_items` 添加复合主键 `(order_id, sku_id)`，防止再次污染

```sql
ALTER TABLE order_items
ADD PRIMARY KEY (order_id, sku_id);
```

```mermaid
flowchart LR
  A[重复探针] --> B[ROW_NUMBER 标记]
  B --> C[过滤 rn > 1]
  C --> D[DELETE 清理]
  D --> E[ALTER TABLE 添加复合主键]
```

## 3. 题目 2：外键策略与逻辑删除 (FK & Soft Delete)

- 决策对比：
  - CASCADE：级联删除，易误伤历史事实，不推荐生产使用。
  - RESTRICT：有引用则禁止删除，保护一致性，推荐结合逻辑删除。
  - SET NULL：可导致大量孤儿记录，不利审计。

> [!NOTE]
> 生产环境严禁物理删除用户及交易数据。通过 RESTRICT 外键约束 + 逻辑删除实现合规治理。

```mermaid
flowchart LR
  subgraph Users_Table
    U1["id: 1 · 张三"]
    U2["id: 2 · 李四"]
    U3["id: 3 · 王五"]
  end

  subgraph Orders_Table
    O1["order_id: 5001 · user_id: 1"]
    O2["order_id: 5002 · user_id: 1"]
    O3["order_id: 5003 · user_id: 2"]
  end

  O1 -->|fk_orders_user| U1
  O2 -->|fk_orders_user| U1
  O3 -->|fk_orders_user| U2
```
>[!NOTE]
>#### 这里的“保护”是如何发生的？
>当你执行 `DELETE FROM users WHERE id = 1` 时：
>
>1. 数据库顺着 `id=1` 这根“绳子”往回摸。
   > 
>2. 发现 `orders` 表里竟然还有 `5001` 和 `5002` 这两个订单挂在 `user_id=1` 上。
>    
>3. **触发 RESTRICT 策略**：数据库立即拦截操作，抛出错误 `Cannot delete or update a> parent row`。
 >   
>4. **结果**：“张三”保住了，订单数据的**完整性（Integrity）**也保住了。



- 添加 RESTRICT 外键约束

```sql
ALTER TABLE orders
ADD CONSTRAINT fk_orders_user
FOREIGN KEY (user_id) REFERENCES users(id)
ON DELETE RESTRICT ON UPDATE RESTRICT;

ALTER TABLE order_items
ADD CONSTRAINT fk_items_order
FOREIGN KEY (order_id) REFERENCES orders(order_id)
ON DELETE RESTRICT ON UPDATE RESTRICT,
ADD CONSTRAINT fk_items_product
FOREIGN KEY (sku_id) REFERENCES products(sku_id)
ON DELETE RESTRICT ON UPDATE RESTRICT;
```

### 什么是“逻辑删除”？（配合外键）

> [!NOTE]
> 物理删除会被外键 `RESTRICT` 阻止且不被允许；业务“注销”通过给记录贴标签实现，即逻辑删除：保留数据、改变状态。

#### A. 改造过程图解

```mermaid
classDiagram
  class Users_旧版 {
    +id : BIGINT
    +username : VARCHAR
  }
  class Users_新版_逻辑删除 {
    +id : BIGINT
    +username : VARCHAR
    +is_deleted : TINYINT(1)
  }
  Users_旧版 <|-- Users_新版_逻辑删除 : 增加状态字段
```

> [!TIP]
> `is_deleted` 默认 0（正常），为 1 表示“已注销”。外键约束不拦截 `UPDATE` 状态，因而能与逻辑删除配合。

#### B. SQL 操作的范式转变

- 删除用户（旧物理 vs 新逻辑）

```sql
DELETE FROM users WHERE id=1;
```

```sql
UPDATE users SET is_deleted=1 WHERE id=1;
```

- 查询用户（旧物理 vs 新逻辑）

```sql
SELECT * FROM users;
```

```sql
SELECT * FROM users WHERE is_deleted=0;
```

- 恢复用户（逻辑模式）

```sql
UPDATE users SET is_deleted=0 WHERE id=1;
```

- 为 `users` 添加逻辑删除字段并示例操作

```sql
ALTER TABLE users
ADD COLUMN is_deleted TINYINT(1) NOT NULL DEFAULT 0,
ADD KEY idx_users_is_deleted (is_deleted);

UPDATE users SET is_deleted = 1 WHERE username = '张三';
```

> [!TIP]
> 所有面向用户的查询需显式过滤 `is_deleted = 0`，例如：
>
> ```sql
> SELECT id, username FROM users WHERE is_deleted = 0;
> ```

## 4. 题目 3：维度建模 (OLTP -> OLAP)

- 星型模型（交易明细为事实表，用户与商品为维表）

```mermaid
erDiagram
  FACT_ORDER_DETAIL {
    BIGINT order_id
    BIGINT user_id
    BIGINT sku_id
    INT quantity
    DECIMAL amount
    DATETIME order_create_time
  }
  DIM_USER {
    BIGINT user_id
    VARCHAR username
    VARCHAR email
    VARCHAR phone
  }
  DIM_PRODUCT {
    BIGINT sku_id
    VARCHAR name
    VARCHAR category
    DECIMAL price
  }

  DIM_USER ||--o{ FACT_ORDER_DETAIL : uses
  DIM_PRODUCT ||--o{ FACT_ORDER_DETAIL : uses
```

- OLAP 表结构与 ETL 示例

```sql
CREATE DATABASE IF NOT EXISTS dw_ecommerce;
USE dw_ecommerce;

DROP TABLE IF EXISTS fact_order_detail;
DROP TABLE IF EXISTS dim_user;
DROP TABLE IF EXISTS dim_product;

CREATE TABLE dim_user (
  user_id BIGINT NOT NULL,
  username VARCHAR(64) NOT NULL,
  email VARCHAR(128),
  phone VARCHAR(32),
  PRIMARY KEY (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE dim_product (
  sku_id BIGINT NOT NULL,
  name VARCHAR(128) NOT NULL,
  category VARCHAR(64) NOT NULL,
  price DECIMAL(10,2) NOT NULL,
  PRIMARY KEY (sku_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE fact_order_detail (
  order_id BIGINT NOT NULL,
  user_id BIGINT NOT NULL,
  sku_id BIGINT NOT NULL,
  quantity INT NOT NULL,
  amount DECIMAL(12,2) NOT NULL,
  order_create_time DATETIME NOT NULL,
  KEY idx_fact_user_time (user_id, order_create_time),
  KEY idx_fact_sku (sku_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

INSERT INTO dw_ecommerce.dim_user (user_id, username, email, phone)
SELECT id, username, email, phone
FROM sandbox_ecommerce.users
WHERE is_deleted = 0;

INSERT INTO dw_ecommerce.dim_product (sku_id, name, category, price)
SELECT sku_id, name, category, price
FROM sandbox_ecommerce.products;

INSERT INTO dw_ecommerce.fact_order_detail (
  order_id, user_id, sku_id, quantity, amount, order_create_time
)
SELECT oi.order_id,
       o.user_id,
       oi.sku_id,
       oi.quantity,
       oi.amount,
       o.create_time
FROM sandbox_ecommerce.order_items oi
JOIN sandbox_ecommerce.orders o ON oi.order_id = o.order_id
JOIN sandbox_ecommerce.users u ON o.user_id = u.id AND u.is_deleted = 0
JOIN sandbox_ecommerce.products p ON oi.sku_id = p.sku_id;
```

### 4.3 扩展：还有哪些高效的建表模型？
除了星型模型（Star Schema），在数据仓库领域还有几种常见的“流派”，它们各有优劣：
#### 1. 雪花模型 (Snowflake Schema)
- **样子**：星型模型的变体，维度表被进一步拆分（规范化）。
- **例子**：在星型模型里，`Dim_User` 表直接存了“省份”。在雪花模型里，`Dim_User` 只存 `province_id`，然后再连一个 `Dim_Province` 表。
- **优点**：数据冗余极低，省空间，维护一致性容易。
- **缺点**：JOIN 的层数变多了，查询性能不如星型模型。
- **适用**：维度非常复杂且重用的场景。

#### 2. 星座模型 (Constellation Schema / Galaxy Schema)
- **样子**：多个星星连在一起。
- **实质**：**多个事实表**共享**同一个维度表**。
- **例子**：电商业务里，既有“订单事实表”，又有“物流事实表”。它们虽然是两个动作，但都共用“用户维度”和“商品维度”。
- **适用**：复杂的企业级数仓，业务线交叉多。

#### 3. 宽表模型 (OBT - One Big Table)

- **样子**：一张超级巨大的表，把所有维度信息都塞进去。
- **实质**：极端反范式化。直接把 用户名、商品名、省份 全都存在事实表里。
- **优点**：**查询最快**（完全不需要 JOIN，单表扫描）。
- **缺点**：存储极其浪费，数据更新极其痛苦（改个用户名要改几百万行）。
- **适用**：ClickHouse、Elasticsearch 等列式存储数据库，或者报表层的最终输出。

```mermaid

graph TD

    subgraph Models

    A[雪花模型] -->|更规范，但JOIN多| B((星型模型))

    B -->|更冗余，但无需JOIN| C[宽表模型]

    D[星座模型] -->|多事实表共享维度| B

    end

```
## 5. 题目 4：索引设计 (Index Strategy)

- 慢查询：`SELECT * FROM orders WHERE user_id = ? ORDER BY create_time DESC LIMIT 10`
- 最佳联合索引：

```sql
CREATE INDEX idx_orders_user_time ON sandbox_ecommerce.orders (user_id, create_time DESC);
```

- 解释：
  - 最左前缀原则：联合索引按从左到右匹配，`user_id` 过滤后按 `create_time` 有序扫描，避免额外排序。
  - 索引覆盖：当查询所需列全部包含在索引中时可直接命中索引页，减少回表。`SELECT *` 难以覆盖，建议仅选择必要列以提升性能。

> [!TIP]
> 生产环境中为热点查询建立精确的联合索引，并定期通过 `EXPLAIN` 与慢日志校验其有效性。
