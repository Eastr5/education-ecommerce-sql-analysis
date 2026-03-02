# SQL 知识点速查与逻辑记忆导图

目的：将分散在题目与笔记中的关键语法点集中整理，按“数据流与操作时序”组织结构，配合图像辅助记忆，并在末尾给出与题目对应的索引。

## 1. 执行顺序与数据流（含集合运算位置）

```mermaid
%%{init: { 'theme': 'neutral', 'themeVariables': {
  'primaryColor': '#3B82F6',
  'lineColor': '#2563EB',
  'textColor': '#111827',
  'fontFamily': 'Segoe UI, Microsoft YaHei, Inter, Arial'
}, 'flowchart': { 'curve': 'basis', 'nodeSpacing': 50, 'rankSpacing': 60 } }}%%
flowchart TD
  subgraph Source[来源阶段]
    A[FROM / CTE / 派生表]:::main --> B[JOIN / ON]:::main
  end
  subgraph Filter[筛选阶段]
    B --> C[WHERE]:::main
  end
  subgraph Derive[派生与聚合]
    C --> D[GROUP BY]:::main
    D --> E[HAVING]:::optional
    C --> F[窗口函数 OVER]:::optional
  end
  subgraph Output[结果输出与排序]
    E --> G[SELECT]:::main
    F --> G
    G --> H[DISTINCT]:::optional
    H --> I[ORDER BY]:::main
    I --> J[LIMIT / OFFSET]:::main
  end

  %% 集合运算（两个或多个 SELECT）
  G -.-> U["UNION / UNION ALL（合并多个 SELECT）"]:::optional
  G2["SELECT（另一子查询）"]:::optional -.-> U
  U --> I

  classDef main fill:#3B82F6,color:#fff,stroke:#2563EB,stroke-width:2px,rx:6,ry:6;
  classDef optional fill:#F3F4F6,color:#111827,stroke:#E5E7EB,stroke-dasharray:3 3,rx:6,ry:6;
```

- 关键时序：FROM→JOIN/ON→WHERE→GROUP BY→HAVING→窗口→SELECT→DISTINCT→ORDER BY→LIMIT。
- 集合运算位置：每个子查询先独立完成，再 `UNION / UNION ALL` 合并，之后做整体 `ORDER BY / LIMIT`。

## 2. 连接与筛选（ON vs WHERE；外连接的行扩展；反连接）

- ON 与 WHERE 的职责：
  - `ON` 用于连接阶段的“行配对”；
  - `WHERE` 在配对后的整行上过滤；外连接下的 `WHERE` 可能抹掉右侧 NULL 扩展行。
- 左连接的行扩展：左表未匹配行在右表以 NULL 扩展保留，适用于“保留主体、补充明细”。
- 反连接的两种等价写法：
  - `LEFT JOIN ... WHERE 右表列 IS NULL`
  - `NOT EXISTS (子查询)`
  - 选择更可读的写法并用 `EXPLAIN` 验证。

可视化（表格演变）：
```mermaid
flowchart TD
  A["教师集合（行数=教师数）"] --> B["教师 ⟕ 排课：未排课右表为 NULL"]
  B --> C["上一结果 ⟕ 成绩：无成绩右表为 NULL"]
  C --> D["过滤：右表为 NULL → 未安排/未评分集合"]
```

## 3. 分组与聚合（GROUP BY；ONLY_FULL_GROUP_BY；条件聚合）

- 标准规则：选择列表中的非聚合列需出现在 `GROUP BY`。
- MySQL 现实规则（默认开启 ONLY_FULL_GROUP_BY）：如果某列函数依赖于分组键（如主键唯一决定名称），可只按主键分组并在选择列表保留依赖列。
- 消除歧义的方式：
  - 将依赖列用聚合包裹（如 `MAX(课程名称)`）
  - 或使用 `ANY_VALUE(课程名称)`。
- 条件聚合常用式：
  - `SUM(条件布尔表达式)`
  - `COUNT(CASE WHEN 条件 THEN 1 END)`
  - `COUNT(DISTINCT 列)` 防重统计。

## 4. 窗口函数（与聚合区别；常用窗口）

- 窗口函数不折叠行，面向明细或分区上的跨行度量；聚合会折叠为每桶一行。
- 常用：`RANK/DENSE_RANK` 排名、`NTILE(n)` 分位分箱、`COUNT/AVG/SUM OVER(PARTITION BY ...)` 组内计数与均值、移动窗口统计。
- 过滤名次时机：排名后可在外层查询做 `WHERE` 或 `QUALIFY`（MySQL 无 `QUALIFY`，用外层 `WHERE`）。

### 窗口排名三件套（ROW_NUMBER / RANK / DENSE_RANK）

- 定义与并列处理差异：
  - `ROW_NUMBER()`：每组内按排序给每行唯一序号；不保留并列，序号连续且唯一。
  - `RANK()`：并列同名次，下一名次跳号（有空档）。
  - `DENSE_RANK()`：并列同名次，下一名次不跳号（无空档）。

- 适用场景：
  - `ROW_NUMBER()`：每组 Top-1、去重取首、分页定位唯一一行。
  - `RANK()`：Top-K 含并列的完整集合。
  - `DENSE_RANK()`：按得分档或名次档统计，要求名次连续。

- 稳定排序建议：在 `ORDER BY` 中加入确定性的次序键（如学号、时间）避免不稳定排名。

示例：同时输出三种名次（按课程内成绩降序，学号次序）
```sql
SELECT
  C.课程编号,
  C.课程名称,
  G.学号,
  G.成绩,
  ROW_NUMBER() OVER (
    PARTITION BY C.课程编号
    ORDER BY G.成绩 DESC, G.学号
  ) AS row_num,
  RANK() OVER (
    PARTITION BY C.课程编号
    ORDER BY G.成绩 DESC, G.学号
  ) AS rnk,
  DENSE_RANK() OVER (
    PARTITION BY C.课程编号
    ORDER BY G.成绩 DESC, G.学号
  ) AS drnk
FROM grade AS G
JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
JOIN course   AS C   ON Sch.课程编号 = C.课程编号;
```

示例：每课程内取前 3 名（含并列）
```sql
SELECT *
FROM (
  SELECT
    C.课程编号,
    C.课程名称,
    G.学号,
    G.成绩,
    RANK() OVER (
      PARTITION BY C.课程编号
      ORDER BY G.成绩 DESC, G.学号
    ) AS rnk
  FROM grade AS G
  JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN course   AS C   ON Sch.课程编号 = C.课程编号
) AS T
WHERE T.rnk <= 3
ORDER BY 课程编号, rnk, 成绩 DESC, 学号;
```

可视化（概念对比）：
```mermaid
flowchart TD
  S["同分并列场景"] --> RN["ROW_NUMBER：不保留并列，序号唯一"]
  S --> RK["RANK：保留并列，下一名次跳号"]
  S --> DR["DENSE_RANK：保留并列，名次连续"]
```

## 5. 集合运算（UNION ALL vs UNION；交集/差集等价）

集合并集（两个或多个 SELECT）：
```mermaid
flowchart TD
  S1["子查询1：完成管线"] --> U["UNION / UNION ALL"]
  S2["子查询2：完成管线"] --> U
  U --> O["ORDER BY（整体）"]
  O --> L["LIMIT / OFFSET（整体）"]
```

- `UNION ALL` 不去重、性能更好；`UNION` 对整体去重，仅在确需时使用。
- 列规则：各子查询列数一致、类型尽量同构；最终列名取自第一个 `SELECT`。
- 排序分页：只能作用于合并后的整体结果；子查询如需独立排序需包装为派生表。

交集与差集（MySQL 等价写法）：
```mermaid
flowchart TD
  A["集合A"] --> J["JOIN / EXISTS → 交集"]
  B["集合B"] --> J
  J --> X["交集结果"]
  A --> N["NOT EXISTS(B) / LEFT JOIN IS NULL → 差集"]
  N --> Y["差集结果"]
```

- 交集倾向 `JOIN` 或双 `EXISTS`；差集倾向 `NOT EXISTS` 或 `LEFT JOIN ... IS NULL`。
- 与并集不同，交集/差集属于单查询管线内的匹配/过滤策略，不要求列数一致。

## 6. 分箱与比例（CASE 分桶 + 窗口计分人数）

思路：JOIN 宽表 → CASE 生成“成绩状况” → `COUNT(成绩) OVER(PARTITION BY 课程编号)` 得到计分人数 → 分组聚合各桶人数 → 比例 = 桶人数 / 计分人数 → 稳定排序。

流程导图：
```mermaid
flowchart TD
  G["grade"] -->|课程ID| Sch["schedule"]
  Sch -->|课程编号| C["course"]
  G --> W["JOIN 宽表"]
  Sch --> W
  C --> W
  W --> B["CASE → 成绩状况"]
  W --> N["窗口 COUNT(成绩) OVER(PARTITION BY 课程编号) → 计分人数"]
  B --> F{过滤}
  F -->|排除 未评分| GB["GROUP BY 课程编号, 课程名称, 成绩状况"]
  N --> GB
  GB --> K1["COUNT(*) → 人数"]
  GB --> K2["比例 = 人数 / 计分人数"]
```

## 7. 知识点 → 题目索引（含文档定位）

- 分箱与比例（题目 1）：`_learning_notes/SQL进阶训练计划-第1周-查询能力.md:160-190`
- 反连接与未安排课程（题目 2）：`_learning_notes/SQL进阶训练计划-第1周-查询能力.md:218-235`
- 左连接行扩展与去重计数（题目 3）：`_learning_notes/SQL进阶训练计划-第1周-查询能力.md:246-255, 257-263`
- 学生修读课程 Top-10（题目 4）：`_learning_notes/SQL进阶训练计划-第1周-查询能力.md:292-301, 303-315`
- 集合运算并集（题目 5 主）：`_learning_notes/SQL进阶训练计划-第1周-查询能力.md:324-346`
- 集合运算扩展 5.1-5.4：`_learning_notes/SQL进阶训练计划-第1周-查询能力.md:353-489`
- 窗口排名主题（第 2 周计划入口）：`_learning_notes/SQL进阶训练计划-第1周-查询能力.md:514-520`
- GROUP BY 与 ONLY_FULL_GROUP_BY 说明：`_learning_notes/SQL学习笔记模板.md:456-507`
- 执行顺序主流程图：
  - 周计划文档：`_learning_notes/SQL进阶训练计划-第1周-查询能力.md:9-36`
  - 模板文档：`_learning_notes/SQL学习笔记模板.md:51-73`

## 8. 练习建议（巩固记忆）

- 用并集表达与单查询表达对比：`UNION ALL` vs `WHERE OR`，观察行数与 `EXPLAIN`。
- 交集与差集两种写法对照：`JOIN/EXISTS` vs `NOT EXISTS/LEFT JOIN IS NULL`，记录可读性与性能。
- 在分箱题中加入“未评分桶”，观察覆盖率与比例变化；尝试条件聚合的列式报表写法。

> 建议把你的验证结论（行数、耗时、EXPLAIN 关键指标）追加到 `_learning_notes/`，形成个人的“知识点-题目-结论”闭环笔记。

