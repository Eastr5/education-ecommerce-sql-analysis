### SQL 执行流程图（速览）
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
  U --> I
  G2["SELECT（另一子查询）"]:::optional -.-> U

  classDef main fill:#3B82F6,color:#fff,stroke:#2563EB,stroke-width:2px,rx:6,ry:6;
  classDef optional fill:#F3F4F6,color:#111827,stroke:#E5E7EB,stroke-dasharray:3 3,rx:6,ry:6;
```

集合运算（两个 SELECT）
```mermaid
%%{init: { 'theme': 'neutral' } }%%
flowchart TD
  subgraph S1[子查询1]
    A1["FROM→JOIN→WHERE→GROUP/HAVING→SELECT"]
  end
  subgraph S2[子查询2]
    A2["FROM→JOIN→WHERE→GROUP/HAVING→SELECT"]
  end
  S1 --> U["UNION / UNION ALL"]
  S2 --> U
  U --> O["ORDER BY（整体）"]
  O --> L["LIMIT / OFFSET（整体）"]
```

- 两个 SELECT 独立完成管线后再通过 `UNION / UNION ALL` 合并。
- `UNION ALL` 不去重；`UNION` 对整体结果去重，性能更慢，除非确需去重。
- `ORDER BY / LIMIT` 作用于“合并后的整体结果”。
- 各 SELECT 的列数必须一致，类型尽量同构；最终列名取自第一个 SELECT。
- MySQL 原生不支持 `INTERSECT/EXCEPT`；交集可用 `JOIN/EXISTS`，差集可用 `NOT EXISTS/LEFT JOIN IS NULL`。

集合运算扩展：交集与差集（MySQL 等价写法）
```mermaid
flowchart TD
  A["子查询A：集合1"] --> J["INNER JOIN / EXISTS"]
  B["子查询B：集合2"] --> J
  J --> X["交集结果"]
  A --> N["NOT EXISTS / LEFT JOIN IS NULL"]
  B --> N
  N --> Y["差集结果（A 中有、B 中没有）"]
```

交集（INTERSECT 等价）：
```sql
-- 示例：成绩≥90 与 会计学院学生的交集（按学号）
SELECT A.学号
FROM (
  SELECT DISTINCT G.学号
  FROM grade AS G
  JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
  WHERE G.成绩 >= 90
) AS A
JOIN (
  SELECT DISTINCT S.学号
  FROM student AS S
  JOIN department AS D ON S.所属院系 = D.院系编号
  WHERE D.院系名称 = '会计学院'
) AS B
ON A.学号 = B.学号;

-- 等价 EXISTS 写法（更贴近“集合思维”）
SELECT S.学号, S.姓名
FROM student AS S
WHERE EXISTS (
  SELECT 1
  FROM grade AS G
  JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
  WHERE G.学号 = S.学号 AND G.成绩 >= 90
)
AND EXISTS (
  SELECT 1
  FROM department AS D
  WHERE D.院系编号 = S.所属院系 AND D.院系名称 = '会计学院'
);
```

差集（EXCEPT/MINUS 等价）：
```sql
-- 示例：会计学院学生中，未修任何课程的差集（按学号）
SELECT S.学号, S.姓名
FROM student AS S
JOIN department AS D ON S.所属院系 = D.院系编号
WHERE D.院系名称 = '会计学院'
  AND NOT EXISTS (
    SELECT 1
    FROM grade AS G
    WHERE G.学号 = S.学号
  );

-- 等价反连接写法
SELECT S.学号, S.姓名
FROM student AS S
JOIN department AS D ON S.所属院系 = D.院系编号
LEFT JOIN grade AS G ON G.学号 = S.学号
WHERE D.院系名称 = '会计学院'
  AND G.学号 IS NULL;
```

小结：
- 交集倾向用 `JOIN` 或双 `EXISTS`；差集倾向用 `NOT EXISTS` 或 `LEFT JOIN ... IS NULL`（两者语义等价，选择可读性更好的写法）。
- 与 `UNION/ALL` 不同，交集/差集属于“单查询管线内的匹配/过滤策略”，不要求列数一致。

# SQL 进阶训练计划（第 1 周：查询能力）

目标与范围：
- 针对你的练习库 `sql学习`，在“查询能力”上做系统强化：多表连接/反连接、聚合与分组、集合运算、可读性与兼容性（ONLY_FULL_GROUP_BY），并形成可复用的查询模板。
- 所有示例以你当前库的实际表结构为准（teacher、student、department、course、schedule、grade、salary）。

项目目录与命名约定（与现有项目保持一致）：
- 文档目录：`_learning_notes/`
  - 规划文件按周与主题命名：`SQL进阶训练计划-第X周-主题.md`
  - 参考文档：`SQL学习笔记模板.md`（已存在，作为语法与题目参考）
  - 参考文档：`SQL学习笔记模板.md`（已存在，作为语法与题目参考）
- 代码脚本：`题目思路.sql`（已存在，保留为练习语句集合）
- 数据脚本：`建表数据导入.sql`（已存在，已改为 `USE sql学习;`）

目录
- 1. 本周训练清单（5 个核心题目）
- 2. 通用查询模板与注意事项
- 3. 与现有文档的关联引用
- 4. 下一步（第 2 周建议）

---

## 1. 本周训练清单（5 个核心题目）

说明：每题包含“目标”“示例 SQL”“验证与扩展”。示例以 `sql学习` 为默认库名；Workbench 或 MCP 执行时无需显式 `USE`（已在连接中选库）。

### 题目 1：课程成绩分段统计与占比
目标：按课程统计不及格（<60）、及格（60-74）、良好（75-89）、优秀（90-100）的人数与占比，排除 NULL 成绩。

示例 SQL（窗口 + 分桶）：
```sql
WITH 成绩宽表 AS (
  SELECT
    C.课程编号,
    C.课程名称,
    G.成绩,
    CASE
      WHEN G.成绩 IS NULL THEN '未评分'
      WHEN G.成绩 < 60 THEN '不及格'
      WHEN G.成绩 BETWEEN 60 AND 74 THEN '及格'
      WHEN G.成绩 BETWEEN 75 AND 89 THEN '良好'
      WHEN G.成绩 BETWEEN 90 AND 100 THEN '优秀'
      ELSE '异常'
    END AS 成绩状况,
    COUNT(G.成绩) OVER (PARTITION BY C.课程编号) AS 计分人数
  FROM grade AS G
  JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN course   AS C   ON Sch.课程编号 = C.课程编号
)
SELECT
  课程编号,
  课程名称,
  成绩状况,
  COUNT(*) AS 人数,
  ROUND(COUNT(*) / NULLIF(MAX(计分人数), 0), 4) AS 占比
FROM 成绩宽表
WHERE 成绩状况 <> '未评分'
GROUP BY 课程编号, 课程名称, 成绩状况
ORDER BY 课程编号, FIELD(成绩状况, '不及格', '及格', '良好', '优秀');
```

流程导图（Mermaid）：
```mermaid
flowchart TD
    A[grade] -->|课程ID| B[schedule]
    B -->|课程编号| C[course]
    A --> D[JOIN 宽表]
    B --> D
    C --> D
    D --> E[CASE 成绩状况]
    D --> F["窗口 COUNT(成绩) OVER(PARTITION BY 课程编号)"]
    E --> G{过滤}
    G -->|排除 未评分| H["GROUP BY 课程编号, 课程名称, 成绩状况"]
    F --> H
    H --> I["COUNT(*) 人数"]
    H --> J["比例 = COUNT(*) / 计分人数"]
    J --> K["排序: 课程编号 + 档位顺序"]
```

验证与扩展：
- 验证窗口计分人数（每课程）与各档人数之和是否一致，确认已排除 NULL。
- ONLY_FULL_GROUP_BY 开启时建议保留 `GROUP BY 课程编号, 课程名称, 成绩状况` 的标准写法。
- 扩展：保留“未评分”桶（移除 WHERE 过滤），观察评分覆盖率；或改用条件聚合得到“每课程一行”的列式报表。

### 题目 2：未安排课程的教师（两种反连接写法）
目标：找出在 `teacher` 表存在但在 `schedule` 中无记录的教师；分别用 LEFT JOIN … IS NULL 与 NOT EXISTS 实现。

写法 A（LEFT JOIN 反连接）：
```sql
SELECT T.*
FROM teacher AS T
LEFT JOIN schedule AS Sch ON T.教师编号 = Sch.教师编号
WHERE Sch.课程ID IS NULL;
```

写法 B（NOT EXISTS）：
```sql
SELECT T.*
FROM teacher AS T
WHERE NOT EXISTS (
  SELECT 1
  FROM schedule AS Sch
  WHERE Sch.教师编号 = T.教师编号
);
```

验证与扩展：
- 两种结果应一致。用 `EXPLAIN` 比较执行计划（MCP 或 Workbench 中执行），观察 rows/filtered/type/key。
- 扩展：查找“未评分课程的排课记录”（在 grade 中不存在课程ID 的 schedule）。

### 题目 3：教师授课负载（课程数与覆盖学生数）
目标：统计每位教师开设的不同课程数、覆盖到的不同学生数，按课程数/学生数降序。

示例 SQL：
```sql
SELECT T.教师编号,
       T.姓名,
       COUNT(DISTINCT Sch.课程编号) AS 课程数,
       COUNT(DISTINCT G.学号)      AS 覆盖学生数
FROM teacher  AS T
LEFT JOIN schedule AS Sch ON Sch.教师编号 = T.教师编号
LEFT JOIN grade    AS G   ON G.课程ID     = Sch.课程ID
GROUP BY T.教师编号, T.姓名
ORDER BY 课程数 DESC, 覆盖学生数 DESC, T.教师编号;
```

表格演变（Mermaid）：
```mermaid
flowchart TD
    A["阶段1：教师集合（行数 = 教师数）"] --> B["阶段2：教师 ⟕ 排课（每教师复制为排课数；无排课保留 1 行 NULL）"]
    B --> C["阶段3：上一结果 ⟕ 成绩（每排课复制为成绩数；无成绩保留 1 行 NULL）"]
    C --> D["指标计算：课程数 = COUNT(DISTINCT 课程编号)，覆盖学生数 = COUNT(DISTINCT 学号)"]
```

示例展开（一位教师 T1）：
```mermaid
flowchart TD
    T["教师 T1"] --> S1["排课 S1"]
    T --> S2["排课 S2"]
    S1 --> G1["成绩 G1"]
    S1 --> G2["成绩 G2"]
    S2 --> G3["成绩 G3"]

    G1 --> R1["行：T1 × S1 × G1"]
    G2 --> R2["行：T1 × S1 × G2"]
    G3 --> R3["行：T1 × S2 × G3"]

    R1 --> D1["贡献课程数：课程编号(S1)；贡献学生数：学号(G1)"]
    R2 --> D2["贡献课程数：课程编号(S1)；贡献学生数：学号(G2)"]
    R3 --> D3["贡献课程数：课程编号(S2)；贡献学生数：学号(G3)"]
```

验证与扩展：
- 验证是否正确处理没有排课或没有成绩的情况（LEFT JOIN 保留教师）。
- 扩展：增加“授课课程明细列表”（GROUP_CONCAT 课程编号/课程名称）用于画像。

### 题目 4：学生课程覆盖率（Top-10）
目标：统计每位学生修读的不同课程数（按 `schedule.课程编号`），输出 Top-10。

示例 SQL：
```sql
SELECT S.学号,
       S.姓名,
       COUNT(DISTINCT Sch.课程编号) AS 修读课程数
FROM student  AS S
LEFT JOIN grade    AS G   ON G.学号     = S.学号
LEFT JOIN schedule AS Sch ON Sch.课程ID = G.课程ID
GROUP BY S.学号, S.姓名
ORDER BY 修读课程数 DESC, S.学号
LIMIT 10;
```

思路导图（Mermaid）：
```mermaid
flowchart TD
    S["student"] -->|学号| G["grade"]
    G -->|课程ID| Sch["schedule"]
    S --> W["JOIN 宽表"]
    G --> W
    Sch --> W
    W --> GB["GROUP BY 学号, 姓名"]
    W --> CNT["COUNT(DISTINCT 课程编号) → 修读课程数"]
    GB --> ORD["ORDER BY 修读课程数 DESC, 学号"]
    ORD --> LIM["LIMIT 10"]
```

验证与扩展：
- 扩展：统计“修读课程数=0”的学生（未修任何课程）。
- 扩展：增加按院系统计“平均修读课程数”。

### 题目 5：集合运算（UNION ALL vs UNION）
目标：在“教授 + 会计学院学生”的合并查询中，对比 `UNION ALL` 与 `UNION` 的差异；并解释为什么一般选择 `ALL`。

示例 SQL（UNION ALL）：
```sql
SELECT 姓名, '教师' AS 身份
FROM teacher
WHERE 职称 = '教授'
UNION ALL
SELECT S.姓名, '学生' AS 身份
FROM student AS S
JOIN department AS D ON S.所属院系 = D.院系编号
WHERE D.院系名称 = '会计学院';
```

示例 SQL（UNION 去重）：
```sql
SELECT 姓名, '教师' AS 身份
FROM teacher
WHERE 职称 = '教授'
UNION
SELECT S.姓名, '学生' AS 身份
FROM student AS S
JOIN department AS D ON S.所属院系 = D.院系编号
WHERE D.院系名称 = '会计学院';
```

验证与扩展：
- 若两个集合没有重名，`UNION` 与 `UNION ALL` 结果行数相同；
- 一般选择 `UNION ALL`（不做去重）性能更好，除非确实需要去重；可用 `COUNT(*)` 对比行数。
- 扩展：在结果中加入稳定排序（如身份在前、姓名次之）。

#### 题目 5.1：来源占比（UNION ALL + 聚合）
目标：合并“教授 + 会计学院学生”后，按 `身份` 统计人数与占比，并降序排序。

思路导图（Mermaid）：
```mermaid
flowchart TD
  A["SELECT 教授"] --> U["UNION ALL"]
  B["SELECT 会计学院学生"] --> U
  U --> G["GROUP BY 身份"]
  G --> M["COUNT(*) → 人数"]
  G --> W["SUM(COUNT(*)) OVER () → 总人数"]
  M --> O["ORDER BY 人数 DESC, 身份"]
```

示例 SQL：
```sql
SELECT 身份,
       COUNT(*)                                              AS 人数,
       ROUND(COUNT(*) / NULLIF(SUM(COUNT(*)) OVER (), 0), 4) AS 占比
FROM (
  SELECT 姓名, '教师' AS 身份
  FROM teacher
  WHERE 职称 = '教授'
  UNION ALL
  SELECT S.姓名, '学生' AS 身份
  FROM student AS S
  JOIN department AS D ON S.所属院系 = D.院系编号
  WHERE D.院系名称 = '会计学院'
) AS X
GROUP BY 身份
ORDER BY 人数 DESC, 身份;
```

#### 题目 5.2：子查询去重/截断再合并（派生表 + UNION ALL）
目标：各子查询先 `DISTINCT / LIMIT` 控制数据规模，再 `UNION ALL` 合并并统一排序。

思路导图（Mermaid）：
```mermaid
flowchart TD
  A["教授：SELECT → DISTINCT → LIMIT"] --> U["UNION ALL"]
  B["学生：SELECT → DISTINCT → LIMIT"] --> U
  U --> O["ORDER BY 身份, 姓名"]
```

示例 SQL：
```sql
SELECT 姓名, 身份
FROM (
  SELECT DISTINCT 姓名, '教师' AS 身份
  FROM teacher
  WHERE 职称 = '教授'
  LIMIT 100
) AS A
UNION ALL
SELECT 姓名, 身份
FROM (
  SELECT DISTINCT S.姓名, '学生' AS 身份
  FROM student AS S
  JOIN department AS D ON S.所属院系 = D.院系编号
  WHERE D.院系名称 = '会计学院'
  LIMIT 100
) AS B
ORDER BY 身份, 姓名;
```

#### 题目 5.3：交集与差集（JOIN/EXISTS/NOT EXISTS）
目标：将 INTERSECT/EXCEPT 思维在 MySQL 中落地，练习交集与差集的等价写法。

思路导图（Mermaid）：
```mermaid
flowchart TD
  A["集合A：成绩≥90（按学号）"] --> J["JOIN 键=学号 → 交集"]
  B["集合B：会计学院学生（按学号）"] --> J
  J --> X["交集结果"]
  A --> N["NOT EXISTS(B) → 差集 A-B"]
  N --> Y["差集结果"]
```

示例 SQL（交集）：
```sql
SELECT A.学号
FROM (
  SELECT DISTINCT G.学号
  FROM grade AS G
  JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
  WHERE G.成绩 >= 90
) AS A
JOIN (
  SELECT DISTINCT S.学号
  FROM student AS S
  JOIN department AS D ON S.所属院系 = D.院系编号
  WHERE D.院系名称 = '会计学院'
) AS B
ON A.学号 = B.学号;
```

示例 SQL（差集）：
```sql
SELECT S.学号, S.姓名
FROM student AS S
JOIN department AS D ON S.所属院系 = D.院系编号
WHERE D.院系名称 = '会计学院'
  AND NOT EXISTS (
    SELECT 1
    FROM grade AS G
    WHERE G.学号 = S.学号
  );
```

#### 题目 5.4：合并后统一排序与分页（整体 ORDER BY/LIMIT）
目标：多个子查询合并后，统一按身份/姓名排序，并分页输出 Top-N。

思路导图（Mermaid）：
```mermaid
flowchart TD
  A["SELECT 教授"] --> U["UNION ALL"]
  B["SELECT 会计学院学生"] --> U
  U --> O["ORDER BY 身份, 姓名"]
  O --> L["LIMIT N"]
```

示例 SQL：
```sql
SELECT 姓名, 身份
FROM (
  SELECT 姓名, '教师' AS 身份
  FROM teacher
  WHERE 职称 = '教授'
  UNION ALL
  SELECT S.姓名, '学生' AS 身份
  FROM student AS S
  JOIN department AS D ON S.所属院系 = D.院系编号
  WHERE D.院系名称 = '会计学院'
) AS X
ORDER BY 身份, 姓名
LIMIT 20;
```

---

## 2. 通用查询模板与注意事项

- 连接链条：`student → grade → schedule → course` 与 `teacher → schedule` 是两条常用链；遇到业务问题先画出链条。
- WHERE 与 HAVING 的时序：派生列别名不能用于 WHERE；需要在 HAVING 或重复表达式，或使用 CTE/子查询。
- ONLY_FULL_GROUP_BY：标准写法是将所有非聚合列放进 GROUP BY；或用聚合函数/ANY_VALUE 包裹；或依赖函数依赖（主键唯一决定其他列）。
- 反连接套路：`LEFT JOIN ... IS NULL` 与 `NOT EXISTS` 在语义上等价，执行计划可能不同；优先可读性更好的写法并用 EXPLAIN 验证。

---

## 3. 与现有文档的关联引用

- 参考 `_learning_notes/SQL学习笔记模板.md` 的模块划分与示例（基础查询、连接、分组与窗口等），作为语法与思路补充。
- 参考 `题目思路.sql` 的相关题目：
  - 第 11 题（未安排课程的教师）对应本周题目 2；
  - 第 12 题（分组聚合）可作为题目 1 的参考；
  - 第 20/21 题（窗口与相关子查询）建议在第 2 周继续深化。

---

## 4. 下一步（第 2 周建议）

- 主题：统计与窗口函数（排名、分箱、移动统计、对比平均）。
- 交付：`_learning_notes/SQL进阶训练计划-第2周-统计与窗口函数.md`
- 内容：
  - RANK/DENSE_RANK 前 K 名（含并列处理）；
  - NTILE 分位分箱（四分位/十分位）；
  - 超过课程平均分并标注差值；
  - 学生画像（平均分/最高分/课程数/排名）。

---

附：执行建议
- 在 Workbench 中使用 `EXPLAIN` 检查关键查询；必要时为连接列与过滤列建索引（如 teacher(职称)、student(所属院系)、grade(课程ID, 成绩)、schedule(课程编号, 教师编号)）。
- 若需复盘结果，建议将关键查询与结果截图或导出 CSV，保存到 `_learning_notes/` 或 `reports/`（如需我可后续创建）。
