# SQL Data Engineering & Analysis Portfolio
# SQL 数据工程与商业分析实战项目

![MySQL](https://img.shields.io/badge/MySQL-8.0-blue?style=flat-square&logo=mysql)
![Data Modeling](https://img.shields.io/badge/Data-Modeling-green?style=flat-square)
![Analytics](https://img.shields.io/badge/Business-Analytics-orange?style=flat-square)
![Performance](https://img.shields.io/badge/Performance-Tuning-red?style=flat-square)

## 📌 项目概述 (Executive Summary)

本项目模拟了**教育管理系统**与**电商交易核心链路**的真实数据环境，旨在展示从**数据建模、清洗、复杂查询分析到性能优化**的全链路数据能力。

项目不局限于简单的 SQL 语法练习，而是侧重于解决实际业务问题，如：
- **用户画像与行为分析**：利用窗口函数（Window Functions）进行留存、排名与分箱分析。
- **数据治理与清洗**：处理脏数据（"The Purge"），设计稳健的主外键约束与逻辑删除策略。
- **数仓维度建模**：从 OLTP 范式设计向 OLAP 星型模型（Star Schema）的 ETL 转换。
- **工程化性能调优**：基于 `EXPLAIN` 的索引优化、事务隔离级别控制及并发安全策略。

---

## 🛠️ 核心模块 (Core Modules)

### 1. 基础架构与数据清洗 (Infrastructure & Governance)
- **Schema Design**: 设计了包含 `Student`, `Course`, `Teacher`, `Grade`, `Salary` 等多维度的关系型数据库。
- **Data Integrity**: 实施 `FOREIGN KEY` 约束与 `RESTRICT` 级联策略，防止数据孤岛。
- **Cleaning Strategy**: 使用 `ROW_NUMBER()` 窗口函数识别并清洗重复交易数据（Idempotency check）。
- **Code Reference**: 
  - [Schema Initialization (建表与数据导入)](建表数据导入.sql)
  - [Data Cleaning & Locking Strategy](_learning_notes/SQL进阶训练计划-第3周-数据建模与约束.md)

### 2. 商业分析与复杂查询 (Business Analytics)
- **Advanced Querying**: 熟练使用 `CTE` (Common Table Expressions) 组织复杂逻辑，替代难以维护的嵌套子查询。
- **Window Functions**: 
  - 使用 `RANK/DENSE_RANK` 进行业绩/成绩排名。
  - 使用 `NTILE` 进行四分位分箱（Quartile Analysis）以分析分布。
  - 使用 `LAG/LEAD` 计算环比/同比增幅。
- **Reporting**: 生成多维度透视表（Pivot Tables）与报表。
- **Code Reference**:
  - [Analysis Queries (题目思路)](题目思路.sql)
  - [Analytics Logic (统计与窗口函数)](_learning_notes/SQL进阶训练计划-第2周-统计与窗口函数.md)

### 3. 数据仓库与维度建模 (Data Warehousing)
- **Modeling**: 将业务数据库（OLTP）转化为适合分析的**星型模型 (Star Schema)**。
- **ETL Logic**: 提取 `Fact_Orders` (事实表) 与 `Dim_User`, `Dim_Product` (维表)。
- **Concept**: 理解并应用雪花模型、星座模型与宽表（OBT）的适用场景。
- **Code Reference**:
  - [Data Modeling Guide (数据建模)](_learning_notes/SQL进阶训练计划-第3周-数据建模与约束.md)

### 4. 性能优化与工程实务 (Performance & Engineering)
- **Index Optimization**: 基于最左前缀原则（Leftmost Prefix）设计联合索引，实现**索引覆盖（Covering Index）**，减少回表。
- **Query Tuning**: 通过 `EXPLAIN` 分析执行计划，优化 `type` 从 `ALL` 到 `ref/range`。
- **Concurrency Control**: 演示 `READ COMMITTED` 隔离级别下的事务处理与锁机制。
- **Code Reference**:
  - [Performance Tuning (性能优化)](_learning_notes/SQL进阶训练计划-第4周-性能优化与工程实务.md)

---

## 📂 文件结构说明 (File Structure)

```plaintext
.
├── scripts/
│   ├── schema_init.sql       # [建表数据导入.sql] 数据库初始化与种子数据
│   └── analysis_queries.sql  # [题目思路.sql] 50+ 业务场景查询脚本
├── docs/
│   ├── phase1_querying.md    # [第1周] 复杂查询能力构建
│   ├── phase2_analytics.md   # [第2周] 统计分析与窗口函数
│   ├── phase3_modeling.md    # [第3周] 数据建模与约束
│   ├── phase4_tuning.md      # [第4周] 性能优化与工程实务
│   └── cheat_sheet.md        # [知识点速查] 结构化复习手册
└── README.md                 # 项目主页与能力展示
```

---

## 💡 关键技能点 (Key Competencies)

- **SQL Dialect**: MySQL 8.0
- **Concepts**: ACID, Normalization (3NF), Dimensional Modeling, Indexing (B+ Tree).
- **Tools**: MySQL Workbench, Command Line Interface.
- **Soft Skills**: Problem Solving, Data-Driven Decision Making, Documentation.

---

## 🚀 关于作者 (About Me)
具备扎实的经济学与数据分析背景，致力于利用技术手段解决复杂的商业问题。
- **Focus**: FinTech, Digital Transformation, Product Analytics.
- **Philosophy**: "Structure out of Chaos" —— 通过严谨的数据架构构建业务秩序。
