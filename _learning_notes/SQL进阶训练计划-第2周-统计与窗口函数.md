# SQL 进阶训练计划（第 2 周：统计与窗口函数）

目标与范围：
- 强化聚合统计与窗口函数（RANK/DENSE_RANK/ROW_NUMBER、NTILE、PERCENT_RANK/CUME_DIST、分组平均/差值），并用 CTE 组织复杂查询。
- 基于当前库 `sql学习` 的表：teacher、student、department、course、schedule、grade（以及可选 salary）。

项目目录与命名约定（延续第 1 周）：
- 文档目录：`_learning_notes/`
  - 本周文件：`SQL进阶训练计划-第2周-统计与窗口函数.md`
  - 保留 `SQL学习笔记模板.md` 作为参考
- 练习脚本：建议新增 `Week2.sql`（可由我后续生成），或继续维护 `题目思路.sql`

目录
- 1. 本周训练清单（5 个核心题目）
- 2. 窗口函数与 CTE 通用模板
- 3. 与现有文档的关联引用
- 4. 下一步（第 3 周建议）

---

## 1. 本周训练清单（5 个核心题目）

### 题目 1：课程内成绩排名与并列（RANK vs DENSE_RANK vs ROW_NUMBER）
目标：按课程对有效成绩进行排名，比较三种排名的差异；同时保留稳定排序。

示例 SQL：
```sql
WITH base AS (
  SELECT Sch.课程编号,
         C.课程名称,
         G.学号,
         G.成绩
  FROM grade    AS G
  JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN course   AS C   ON Sch.课程编号 = C.课程编号
  WHERE G.成绩 IS NOT NULL
)
SELECT 课程编号,
       课程名称,
       学号,
       成绩,
       RANK()        OVER (PARTITION BY 课程编号 ORDER BY 成绩 DESC) AS 排名,
       DENSE_RANK()  OVER (PARTITION BY 课程编号 ORDER BY 成绩 DESC) AS 密集排名,
       ROW_NUMBER()  OVER (PARTITION BY 课程编号 ORDER BY 成绩 DESC, 学号) AS 行号
FROM base
ORDER BY 课程编号, 排名, 学号;
```
验证与扩展：并列分数时 RANK 会有跳号，DENSE_RANK 不跳号；ROW_NUMBER 唯一排位（不考虑并列）。

### 题目 2：四分位分箱（NTILE）与人数分布（优化版）
目标：对每门课程的成绩按四分位分箱（Q1~Q4），统计各分箱人数。

思路：采用两步法，先在 CTE 计算分箱，再按分箱聚合计数，逻辑更清晰。

```mermaid
flowchart TD
  A["grade"] --> D["JOIN + 过滤"]
  B["schedule"] --> D
  C["course"] --> D
  E["CTE binned_scores：NTILE(4) OVER (PARTITION BY 课程编号 ORDER BY 成绩) 生成四分位"]
  D --> E
  F["GROUP BY 课程编号, 课程名称, 四分位"]
  E --> F
  G["COUNT(*) 统计分箱人数"]
  F --> G
  H["结果：课程 | 四分位 | 人数"]
  G --> H
```

示例 SQL：
```sql
WITH binned_scores AS (
  SELECT
    Sch.课程编号,
    C.课程名称,
    G.成绩,
    NTILE(4) OVER (PARTITION BY Sch.课程编号 ORDER BY G.成绩) AS 四分位
  FROM grade AS G
  JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN course AS C ON Sch.课程编号 = C.课程编号
  WHERE G.成绩 IS NOT NULL
)
#窗口函数（Window Function）是“非破坏性”的，它只在当前表旁边“新增一列”计算结果，而不改变原表的行数和结构。
SELECT
  课程编号,
  课程名称,
  四分位,
  COUNT(*) AS 人数
FROM binned_scores
GROUP BY 课程编号, 课程名称, 四分位
ORDER BY 课程编号, 四分位;

```

> [!NOTE] 核心差异：新增列 vs 折叠行
> 假设原表有 **N** 行：
> ```mermaid
> graph LR
>     A["原始数据 <br> 100行"] --> B{"操作类型?"}
>     
>     B -- "窗口函数 <br> (NTILE, RANK)" --> C["结果表 <br> 100行 <br> (多了一列标签)"]
>     B -- "聚合函数 <br> (GROUP BY)" --> D["统计表 <br> 4行 <br> (明细丢失)"]
>     
>     C -- 优势 --> E["既知道'有多少人'<br>也知道'是谁'"]
>     D -- 优势 --> F["数据量小<br>适合做图表"]
> ```
### 题目 3：超过课程平均分的标注与差值
目标：为每条成绩标注其是否高于课程平均分，并计算差值（成绩 - 课程平均）。

示例 SQL：
```sql
WITH base AS (
  SELECT Sch.课程编号,
         C.课程名称,
         G.学号,
         G.成绩,
         AVG(G.成绩) OVER (PARTITION BY Sch.课程编号) AS 课程平均
  FROM grade    AS G
  JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN course   AS C   ON Sch.课程编号 = C.课程编号
  WHERE G.成绩 IS NOT NULL
)
SELECT 课程编号,
       课程名称,
       学号,
       成绩,
       课程平均,
       (成绩 - 课程平均) AS 高于平均_差值,
       CASE WHEN 成绩 > 课程平均 THEN '高于平均' ELSE '不高于平均' END AS 标注
FROM base
ORDER BY 课程编号, 高于平均_差值 DESC;
```

### 题目 4：学生画像（平均分/最高分/课程数/排名）
目标：汇总每位学生的核心指标并按平均分排名（含并列处理）。

示例 SQL：
```sql
WITH agg AS (
  SELECT S.学号,
         S.姓名,
         COUNT(DISTINCT Sch.课程编号) AS 修读课程数,
         AVG(G.成绩)                  AS 平均分,
         MAX(G.成绩)                  AS 最高分
  FROM student  AS S
  LEFT JOIN grade    AS G   ON G.学号     = S.学号
  LEFT JOIN schedule AS Sch ON Sch.课程ID = G.课程ID
  GROUP BY S.学号, S.姓名
), ranked AS (
  SELECT *,
         DENSE_RANK() OVER (ORDER BY 平均分 DESC) AS 平均分排名
  FROM agg
)
SELECT *
FROM ranked
ORDER BY 平均分排名, 学号
LIMIT 20;
```
注意：如果开启 ONLY_FULL_GROUP_BY，聚合列与非聚合列的处理需严格；上述写法已符合规范。

### 题目 5：分布度量（PERCENT_RANK / CUME_DIST）
目标：对每门课程的成绩计算百分位与累积分布，分析成绩的相对位置。

示例 SQL：
```sql
WITH base AS (
  SELECT Sch.课程编号,
         C.课程名称,
         G.学号,
         G.成绩
  FROM grade    AS G
  JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN course   AS C   ON Sch.课程编号 = C.课程编号
  WHERE G.成绩 IS NOT NULL
)
SELECT 课程编号,
       课程名称,
       学号,
       成绩,
       PERCENT_RANK() OVER (PARTITION BY 课程编号 ORDER BY 成绩) AS 百分位,
       CUME_DIST()    OVER (PARTITION BY 课程编号 ORDER BY 成绩) AS 累积分布
FROM base
ORDER BY 课程编号, 成绩, 学号;
```

---

## 2. 窗口函数与 CTE 通用模板

- 窗口函数结构：`func() OVER (PARTITION BY 分组列 ORDER BY 排序列 ROWS|RANGE ...)`；多数指标无需 `ROWS/RANGE`。
- 常见函数：RANK/DENSE_RANK/ROW_NUMBER、NTILE、LAG/LEAD、AVG/SUM/MAX/MIN OVER。
- CTE（WITH）用于分步骤构造查询，提升可读性与复用性；复杂多步可链式 CTE。

---

## 3. 与现有文档的关联引用

- 参考 `_learning_notes/SQL学习笔记模板.md` 的窗口与分组章节作为语法补充。
- 可与第 1 周题目 1/3/5 联动：在这些查询上加入窗口度量做更深入分析。

---

## 4. 下一步（第 3 周建议）

- 主题：数据建模与约束（规范化、星型维度建模、主外键/检查约束、索引策略）。
- 交付：`_learning_notes/SQL进阶训练计划-第3周-数据建模与约束.md`
- 内容：
  - 重建关键主键/外键并清洗重复值；
  - 星型模型的维表/事实表设计与 ETL；
  - CHECK/触发器保证数据质量；
  - 索引设计与 EXPLAIN 验证。

