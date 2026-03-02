# Portfolio Packaging Guide (作品集打包指南)

为了将您的 SQL 练习转化为一个专业的求职作品集，建议按照以下步骤进行文件整理和上传。

## 1. 建议的文件目录结构

请在您的电脑上创建一个新文件夹（例如 `SQL_Portfolio_2025`），并将现有文件按照以下结构复制进去。这种结构符合工程惯例，会让面试官觉得您很有条理。

```text
SQL_Portfolio_2025/
├── README.md                 # (已生成) 项目主页，简历中可以直接放这个链接
├── scripts/                  # 存放代码脚本
│   ├── schema_init.sql       # 原: 建表数据导入.sql
│   └── analysis_queries.sql  # 原: 题目思路.sql
├── docs/                     # 存放文档和笔记
│   ├── phase1_querying.md    # 原: 第1周-查询能力.md
│   ├── phase2_analytics.md   # 原: 第2周-统计与窗口函数.md
│   ├── phase3_modeling.md    # 原: 第3周-数据建模与约束.md
│   ├── phase4_tuning.md      # 原: 第4周-性能优化与工程实务.md
│   └── cheat_sheet.md        # 原: 知识点速查-结构化梳理.md
└── assets/                   # (可选) 如果有 ER 图或结果截图，放在这里
```

> **注意**：如果您修改了文件名，请记得检查文档内部的引用链接是否需要更新。如果嫌麻烦，可以保持原文件名，只调整文件夹结构。

## 2. 上传至 GitHub (推荐)

对于央国企金科或互联网大厂，GitHub 链接是标准的“硬通货”。

1.  **注册/登录 GitHub**。
2.  **New Repository**: 创建一个新仓库，命名为 `education-ecommerce-sql-analysis` (推荐英文名)。
3.  **Upload files**: 将整理好的文件夹内容上传。
4.  **Pin**: 在您的个人主页将此仓库 "Pin" (置顶)。

## 3. 简历描述建议 (Resume Bullets)

在简历的“项目经历”或“个人作品”板块，可以使用以下话术（根据您的实际情况微调）：

**项目名称：教育与电商核心链路数据分析实战 (SQL Data Engineering & Analytics)**
*   **架构设计**: 设计符合 3NF 的关系型数据库模型，利用 `RESTRICT` 级联策略与逻辑删除机制保障数据完整性，并从 OLTP 转换至 OLAP 星型模型以支持多维分析。
*   **数据治理**: 针对重复交易数据设计去重清洗流程（基于 `ROW_NUMBER`），构建高可用的数据清洗管道。
*   **商业分析**: 运用 CTE 与窗口函数（Window Functions）输出用户画像、留存分析及业绩排名报表，通过漏斗模型优化业务决策。
*   **性能优化**: 基于 `EXPLAIN` 分析执行计划，通过设计联合索引（Covering Index）将核心查询性能提升（Type 从 ALL 优化至 ref/range），并演示了事务隔离级别对并发的影响。

## 4. 实习网站/附件上传

如果网站不支持 GitHub 链接，只能上传压缩包：
1.  将整理好的文件夹打包为 `.zip` 格式。
2.  命名建议：`SQL_Portfolio_YourName_2025.zip`。
3.  确保 `README.md` 在解压后的第一层级，方便 HR 快速预览。
