# SQL 学习笔记（整理自 d:\2025\MySQL\题目思路.sql）
Hello SVG
本文将题库练习 SQL 全量整理为 Markdown，按模块与题目编号结构化记录：问题描述、关键语法、SQL 语句与注意事项，便于复盘与版本管理。

<a id="overview"></a>
## 总览：SQL 的逻辑执行顺序与数据流视角

将 SQL 看作“数据变换管线”：每个子句对行集做一步变换并输出给下一步。典型的逻辑执行顺序如下（优化器可能重排，但语义等价）：

1) FROM / CTE / 派生表：装载基础行集，解析 WITH 与子查询。
2) JOIN 与 ON：按连接条件为行成对，ON 仅用于配对阶段；外连接对未配对侧做 NULL 扩展。
3) WHERE：在“已连接行集”上进行布尔过滤；外连接下慎用，会过滤掉 NULL 扩展行使结果变窄。
4) GROUP BY：按键分桶并折叠行；聚合函数在每桶内计算。
5) HAVING：对“分组后的桶”进行布尔过滤，常与聚合结果比较。
6) 窗口函数（OVER ...）：在当前行集或分区上计算排名/移动统计，不折叠行。
7) SELECT：计算派生列（表达式、CASE、函数等）并投影所需列。
8) DISTINCT（如有）：对选择列表产物去重。
9) ORDER BY：排序结果，允许使用选择列表别名。
10) LIMIT/OFFSET：分页或截断。

<details>

<summary><strong>常见辨析与提醒</strong>（点击展开/收起）</summary>

- ON vs WHERE：ON 发生在配对阶段，WHERE 在配对后过滤整行；外连接中 WHERE 可能抹掉未匹配侧的 NULL 扩展。
- WHERE vs HAVING：WHERE 在分组前过滤单行；HAVING 在分组后过滤整组（可使用聚合结果）。
- 聚合 vs 窗口：聚合折叠为每组一行；窗口保留明细，仅计算跨行度量。
- 子查询：非相关子查询往往先求值；相关子查询按外层每行求值，可考虑改写为 JOIN 提升性能。

</details>

<details>
<summary><strong>示例速览</strong>（点击展开/收起）</summary>

- 多表连接（问题10）：FROM+JOIN→WHERE(无)→SELECT→ORDER BY。
- 分组聚合（问题12）：FROM+JOIN→WHERE 排除 NULL→GROUP BY→聚合→SELECT。
- 窗口排名（问题20）：FROM+JOIN→WHERE→窗口函数→SELECT→外层 WHERE 过滤名次。

</details>

<!-- 上述“示例速览”与下方思维导图和流程图信息重复，已移除以保持总览简洁 -->

### 可视化：SQL 执行流程图（Mermaid）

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

  classDef main fill:#3B82F6,color:#fff,stroke:#2563EB,stroke-width:2px,rx:6,ry:6;
  classDef optional fill:#F3F4F6,color:#111827,stroke:#E5E7EB,stroke-dasharray:3 3,rx:6,ry:6;
```



### 数据模型 ER 图（示意）

```mermaid
%%{init: {'theme': 'neutral', 'themeVariables': {
  'primaryColor': '#3B82F6',
  'lineColor': '#3B82F6',
  'textColor': '#111827',
  'fontFamily': 'Segoe UI, Microsoft YaHei, Inter, Arial'
}}}%%
erDiagram
  STUDENT {
    int 学号 PK
    int 所属院系
    string 姓名
    date 出生日期
  }
  TEACHER {
    int 教师编号 PK
    int 所属院系
    string 姓名
    string 职称
    boolean 是否党员
    date 出生日期
  }
  DEPARTMENT {
    int 院系编号 PK
    string 院系名称
  }
  COURSE {
    int 课程编号 PK
    string 课程名称
  }
  SCHEDULE {
    int 课程ID PK
    int 教师编号 FK
    int 课程编号 FK
    string 学期
    string 时间段
    string 教室
  }
  GRADE {
    int 学号 FK
    int 课程ID FK
    float 成绩
  }
  SALARY {
    int 教师编号 FK
    float 岗位工资
    float 基本工资
    float 津贴
    float 公积金
    string 年月
  }

  STUDENT }o--|| DEPARTMENT : 属于
  TEACHER }o--|| DEPARTMENT : 属于
  TEACHER ||--o{ SCHEDULE : 授课
  COURSE ||--o{ SCHEDULE : 开设
  STUDENT ||--o{ GRADE : 修读
  SCHEDULE ||--o{ GRADE : 成绩源于排课
  TEACHER ||--o{ SALARY : 薪酬
```

> 备注（命名与约束建议）：
- 课程ID 为排课ID（每次具体上课安排的唯一标识）；避免与 Course.课程编号 混淆。
- SCHEDULE 建议增加唯一约束：`(课程编号, 教师编号, 学期, 时间段, 教室)`，防止重复排课。
- GRADE 建议唯一约束：`(学号, 课程ID)`；如一个学生同一课程多次修读，可另加 `修读次数/学期` 字段。
- SALARY 如为按月统计，建议唯一约束：`(教师编号, 年月)`；并对所有 FK 建索引以提升连接性能。

<!-- 注：为保持统一风格，已移除 SVG 测试块，继续使用 Mermaid 渲染。 -->

<a id="toc"></a>
## 目录
<!-- TOC depthFrom:2 depthTo:3 orderedList:false -->
- 总览与数据流视角 [跳转](#overview)
- 模块 1: 基础查询 (问题1-2) [跳转](#module-1)
  - 问题1 [跳转](#q1)
  - 问题2 [跳转](#q2)
- 模块 2: 条件筛选与比较 (问题3-5) [跳转](#module-2)
  - 问题3 [跳转](#q3)
  - 问题4 [跳转](#q4)
  - 问题5 [跳转](#q5)
- 模块 3: 日期计算与结果排序 (问题6-8) [跳转](#module-3)
  - 问题6 [跳转](#q6)
  - 问题7 [跳转](#q7)
  - 问题8 [跳转](#q8)
- 模块 4: 连接查询与派生列 (问题9-11) [跳转](#module-4)
  - 问题9 [跳转](#q9)
  - 问题10 [跳转](#q10)
  - 问题11 [跳转](#q11)
- 模块 5: 分组聚合与统计分析 (问题12-14) [跳转](#module-5)
  - 问题12 [跳转](#q12)
  - 问题13 [跳转](#q13)
  - 问题14 [跳转](#q14)
- 模块 6: 嵌套子查询与动态比较 (问题15-16) [跳转](#module-6)
  - 问题15 [跳转](#q15)
  - 问题16 [跳转](#q16)
- 模块 7: 数据更新、视图与 CASE 表达式 (问题17-19) [跳转](#module-7)
  - 问题17 [跳转](#q17)
  - 问题18 [跳转](#q18)
  - 问题19 [跳转](#q19)
- 模块 8: 高级 SQL 技巧 (问题20-23) [跳转](#module-8)
  - 问题20 [跳转](#q20)
  - 问题21 [跳转](#q21)
  - 问题22 [跳转](#q22)
  - 问题23 [跳转](#q23)
<!-- /TOC -->

---

<a id="module-1"></a>
## 模块: 基础查询 (问题1-2)

<a id="q1"></a>
### 问题1: 查询所有课程信息
- 关键语法: `SELECT * FROM Course;`
- 说明: 查看 Course 表的完整结构与样例数据。
- SQL 语句:
```sql
SELECT *
FROM Course;
```
- 注意事项: `SELECT *` 适合快速浏览，正式查询建议明确列名以减少冗余。

<a id="q2"></a>
### 问题2: 查询所有教师的姓名、性别、所属院系和职称
- 关键语法: `SELECT 列A, 列B FROM 表;`
- 说明: 仅投影需要的列，便于针对性展示信息。
- SQL 语句:
```sql
SELECT 姓名, 性别, 所属院系, 职称
FROM Teacher;
```
- 注意事项: 当存在同名列或多表查询时，建议使用别名或限定表名。

模块导航：［返回目录］(#toc) | ［下一模块］(#module-2)

---

<a id="module-2"></a>
## 模块: 条件筛选与比较 (问题3-5)

<a id="q3"></a>
### 问题3: 查询属于财政学院或经济学院的教师信息
- 关键语法: `WHERE 列 IN (...);`
- 说明: `IN` 比多个 `OR` 更简洁，适合枚举型筛选。
- SQL 语句:
```sql
SELECT *
FROM Teacher
WHERE 所属院系 IN ('财政学院', '经济学院');
```
- 注意事项: 字符串匹配需确保数据中的院系名称一致且无空格/大小写差异。

<a id="q4"></a>
### 问题4: 查询姓名中包含“杨”字的教师信息
- 关键语法: `LIKE '%字%'`
- 说明: 使用通配符百分号匹配任意长度字符串。
- SQL 语句:
```sql
SELECT *
FROM Teacher
WHERE 姓名 LIKE '%杨%';
```
- 注意事项: `LIKE` 默认大小写不敏感取决于排序规则（collation）；必要时使用 `BINARY` 或调整 collation。

<a id="q5"></a>
### 问题5: 查询成绩在 60 到 90 分之间的学生学号和成绩
- 关键语法: `BETWEEN 起始 AND 结束;`
- 说明: `BETWEEN` 默认包含边界值，适合表达区间。
- SQL 语句:
```sql
SELECT 学号, 成绩
FROM Grade
WHERE 成绩 BETWEEN 60 AND 90;
```
- 注意事项: `BETWEEN` 包含 60 与 90；对 NULL 成绩行需另行排除（本题不含 NULL 条件）。

模块导航：［返回目录］(#toc) | ［上一模块］(#module-1) | ［下一模块］(#module-3)

---

<a id="module-3"></a>
## 模块: 日期计算与结果排序 (问题6-8)

<a id="q6"></a>
### 问题6: 查询所有学生的姓名、出生日期和年龄
- 关键语法: `TIMESTAMPDIFF(YEAR, 出生日期, CURDATE());`
- 说明: 直接在 `SELECT` 中派生年龄字段。
- SQL 语句:
```sql
SELECT 姓名, 出生日期,
       TIMESTAMPDIFF(YEAR, 出生日期, CURDATE()) AS 年龄
FROM Student;
```
- 注意事项: `TIMESTAMPDIFF(YEAR, ...)` 的年差为完整年份，生日未到不计入当年。

<a id="q7"></a>
### 问题7: 查询所有非党员且年龄大于 40 岁的教师信息
- 关键语法: 复合 `WHERE` 条件。
- 说明: 逻辑与（`AND`）同时约束布尔字段与计算字段。
- SQL 语句:
```sql
SELECT *
FROM Teacher
WHERE 是否党员 = FALSE
  AND TIMESTAMPDIFF(YEAR, 出生日期, CURDATE()) > 40;
```
- 注意事项: 布尔字段在 MySQL 中常以 `TINYINT(1)` 存储，确保值与语义一致。

<a id="q8"></a>
### 问题8: 查询所有学生，按所属院系升序，同一院系内按性别降序
- 关键语法: `ORDER BY 列1 ASC, 列2 DESC;`
- 说明: 多字段排序提升结果可读性。
- SQL 语句:
```sql
SELECT *
FROM Student
ORDER BY 所属院系 ASC, 性别 DESC;
```
- 注意事项: `性别` 为字符型排序时，实际顺序取决于编码与具体值（如 '男'/'女' 字典序）。

模块导航：［返回目录］(#toc) | ［上一模块］(#module-2) | ［下一模块］(#module-4)

---

<a id="module-4"></a>
## 模块: 连接查询与派生列 (问题9-11)

<a id="q9"></a>
### 问题9: 显示财政学院教师的姓名及实发工资
- 关键语法: `JOIN` 并在 `SELECT` 中计算派生列。
- 说明: 实发工资 = 岗位工资 + 基本工资 + 津贴 - 公积金。
- SQL 语句:
```sql
SELECT T.姓名,
       (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资
FROM Teacher AS T
JOIN Salary AS S ON T.教师编号 = S.教师编号
WHERE T.所属院系 = '财政学院';
```
- 注意事项: 若存在同名列，使用表别名限定；派生列可在 `ORDER BY` 或 `WHERE` 中复用需注意语法位置。
 - 注意事项: 若存在同名列，使用表别名限定；派生列别名可在 `ORDER BY` 使用，但在 `WHERE` 阶段不可引用（逻辑上发生在 `SELECT` 之前）。如需按派生列过滤，使用 `HAVING` 或将表达式重复/改写为子查询或 CTE。

#### 数据流视角拆解（第9题）
- FROM：载入 Teacher（T）、Salary（S）。
- JOIN+ON：按教师编号配对，得到“教师-工资”成对行。
- WHERE：保留所属院系为“财政学院”的行。
- GROUP BY/HAVING：无。
- SELECT：计算派生列“实发工资”并投影姓名与该派生列。
- ORDER BY/LIMIT：无。

#### “AS” 的语义与执行阶段（第9题）
- `Teacher AS T`、`Salary AS S`：表别名。作用域从 FROM/JOIN 阶段开始，在 ON、WHERE、SELECT 中均可用，用于简化引用与避免歧义。
- `(S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资`：列别名。仅在 SELECT 阶段产生；在 `ORDER BY` 与 `HAVING` 中可用，但在 `WHERE` 中不可用（因逻辑顺序）。

扩展：按“实发工资”做筛选的正确写法示例
```sql
-- 方式一：直接在 WHERE 重写表达式
SELECT T.姓名,
       (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资
FROM Teacher AS T
JOIN Salary AS S ON T.教师编号 = S.教师编号
WHERE T.所属院系 = '财政学院'
  AND (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) > 3000;

-- 方式二：使用 HAVING 引用列别名（MySQL 支持无分组的 HAVING）
SELECT T.姓名,
       (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资
FROM Teacher AS T
JOIN Salary AS S ON T.教师编号 = S.教师编号
WHERE T.所属院系 = '财政学院'
HAVING 实发工资 > 3000;

-- 方式三：CTE/子查询先命名，再外层过滤
WITH Pay AS (
  SELECT T.姓名,
         (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资
  FROM Teacher AS T
  JOIN Salary AS S ON T.教师编号 = S.教师编号
  WHERE T.所属院系 = '财政学院'
)
SELECT * FROM Pay
WHERE 实发工资 > 3000;
```

<a id="q10"></a>
### 问题10: 查询学生的院系名称、学号、姓名、课程名称及成绩
- 关键语法: 多表 `JOIN`。
- 说明: 通过学号、课程ID 与课程编号层层关联四张表。
- SQL 语句:
```sql
SELECT D.院系名称,
       S.学号,
       S.姓名,
       C.课程名称,
       G.成绩
FROM Student AS S
JOIN Department AS D ON S.所属院系 = D.院系编号
JOIN Grade AS G ON S.学号 = G.学号
JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
JOIN Course AS C ON Sch.课程编号 = C.课程编号
ORDER BY D.院系编号, S.学号;
```
- 注意事项: 连接顺序不影响语义但影响可读性；`ORDER BY` 中建议明确排序键以稳定结果。

<a id="q11"></a>
### 问题11: 查询尚未安排课程的教师信息
- 关键语法: `LEFT JOIN ... WHERE 关联列 IS NULL`
- 说明: 找出在 Teacher 中存在但在 Schedule 中缺失的教师。
- SQL 语句:
```sql
SELECT T.*
FROM Teacher AS T
LEFT JOIN Schedule AS Sch ON T.教师编号 = Sch.教师编号
WHERE Sch.课程ID IS NULL;
```
- 注意事项: `IS NULL` 必须作用在右表的连接列上；避免在 `WHERE` 中写右表条件导致将左连接变成内连接。

#### 数据流视角拆解（第11题：找出未安排课程的教师）
- 业务含义：在 Teacher 表中存在，但在 Schedule 中没有任何对应记录（即“未开课/未排课”的教师）。
- FROM+LEFT JOIN：
  - 先装载 Teacher（左表）和 Schedule（右表）。
  - 按教师编号进行左连接：所有教师都会出现；有排课的教师在右侧配到具体课程ID；没有排课的教师在右侧扩展为 NULL。
- WHERE：保留右表为 NULL 的行，即 `Sch.课程ID IS NULL`，这正是“未安排课程”的标志。
- SELECT：输出教师的完整信息。

图示（逻辑行集）：
- 匹配成功：T.教师编号=Sch.教师编号 → 右侧非 NULL（有课）
- 匹配失败：不存在 Sch 记录 → 右侧被 NULL 扩展（无课）
- 目标：只保留“匹配失败”的行 → `WHERE Sch.课程ID IS NULL`

#### 常见误用与正确写法
- 误用1：在 WHERE 中写右表非空或具体值条件（例如 `WHERE Sch.课程ID IS NOT NULL`）。
  - 结果：会把右侧为 NULL 的扩展行全部过滤掉，使左连接退化为内连接，从而只能得到“有课”的教师。
  - 正确：要找“无课”的教师，应写 `WHERE Sch.课程ID IS NULL`。

- 误用2：把 `Sch.课程ID IS NULL` 写到 ON 里（如 `ON T.教师编号 = Sch.教师编号 AND Sch.课程ID IS NULL`）。
  - 结果：连接阶段只允许匹配右表中课程ID为 NULL 的记录（通常不存在），几乎所有行都成为“未匹配”，随后如果再 `WHERE Sch.课程ID IS NULL`，会把所有教师都当成“无课”，与事实不符。
  - 正确：将“是否有课”的判断留在 WHERE 阶段，用 NULL 扩展的事实来区分。

- 等价写法（更直观）：使用 NOT EXISTS。
```sql
SELECT T.*
FROM Teacher AS T
WHERE NOT EXISTS (
    SELECT 1
    FROM Schedule AS Sch
    WHERE Sch.教师编号 = T.教师编号
);
```
说明：NOT EXISTS 语义是“对于这个教师，不存在任何排课记录”，与左连接找 NULL 完全等价，且语义更清晰。

模块导航：［返回目录］(#toc) | ［上一模块］(#module-3) | ［下一模块］(#module-5)

---

<a id="module-5"></a>
## 模块: 分组聚合与统计分析 (问题12-14)

<a id="q12"></a>
### 问题12: 统计各课程的平均分、最高分和最低分
- 关键语法: `AVG`, `MAX`, `MIN` 配合 `GROUP BY`
- 说明: 过滤掉 `NULL` 成绩，确保统计准确。
- SQL 语句:
```sql
SELECT C.课程编号,
       C.课程名称,
       AVG(G.成绩) AS 平均分,
       MAX(G.成绩) AS 最高分,
       MIN(G.成绩) AS 最低分
FROM Grade AS G
JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
JOIN Course AS C ON Sch.课程编号 = C.课程编号
WHERE G.成绩 IS NOT NULL
GROUP BY C.课程编号, C.课程名称;
```
- 注意事项: 聚合前先排除 `NULL`；`GROUP BY` 列需覆盖未聚合的选择列。

#### 为什么 GROUP BY 同时写编号和名称？可以只按课程编号分组吗？
- 标准 SQL 要求：选择列表中所有“非聚合列”都需要出现在 `GROUP BY` 中。因此写 `GROUP BY C.课程编号, C.课程名称` 是最稳妥、跨数据库兼容的做法。
- MySQL 的现实规则（ONLY_FULL_GROUP_BY 开启，5.7+ 默认）：如果某列“函数依赖”于分组键（例如课程编号是主键，唯一决定课程名称），则可以只按 `C.课程编号` 分组，同时在选择列表中保留 `C.课程名称`，查询仍然合法。
- 业务背景：在本数据模型中，`Course` 表以 `课程编号` 为主键，唯一映射到 `课程名称`，因此逻辑上“只按课程编号分组”是成立的。

可选写法对比：
```sql
-- A) 跨库兼容、最稳妥（标准 SQL）：显式把所有非聚合列都写到 GROUP BY
SELECT C.课程编号, C.课程名称,
       AVG(G.成绩) AS 平均分, MAX(G.成绩) AS 最高分, MIN(G.成绩) AS 最低分
FROM Grade AS G
JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
JOIN Course AS C ON Sch.课程编号 = C.课程编号
WHERE G.成绩 IS NOT NULL
GROUP BY C.课程编号, C.课程名称;

-- B) 依赖函数依赖（MySQL 5.7+ 默认可行）：只按课程编号分组
SELECT C.课程编号, C.课程名称,
       AVG(G.成绩) AS 平均分, MAX(G.成绩) AS 最高分, MIN(G.成绩) AS 最低分
FROM Grade AS G
JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
JOIN Course AS C ON Sch.课程编号 = C.课程编号
WHERE G.成绩 IS NOT NULL
GROUP BY C.课程编号;  -- 若 C.课程编号 是主键/唯一键，C.课程名称函数依赖于它

-- C) 明确聚合或使用 ANY_VALUE（MySQL 特有）：
-- 当你只按编号分组，但希望避免 ONLY_FULL_GROUP_BY 的歧义，可用聚合/ANY_VALUE 包裹名称
SELECT C.课程编号,
       MAX(C.课程名称) AS 课程名称,  -- 由于编号唯一决定名称，MAX/MIN等价且安全
       AVG(G.成绩) AS 平均分, MAX(G.成绩) AS 最高分, MIN(G.成绩) AS 最低分
FROM Grade AS G
JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
JOIN Course AS C ON Sch.课程编号 = C.课程编号
WHERE G.成绩 IS NOT NULL
GROUP BY C.课程编号;

-- 或者
SELECT C.课程编号,
       ANY_VALUE(C.课程名称) AS 课程名称,
       AVG(G.成绩) AS 平均分, MAX(G.成绩) AS 最高分, MIN(G.成绩) AS 最低分
FROM Grade AS G
JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
JOIN Course AS C ON Sch.课程编号 = C.课程编号
WHERE G.成绩 IS NOT NULL
GROUP BY C.课程编号;
```

结论与建议：
- 如果你的目标是“跨数据库、跨设置都稳定”，使用 A 写法最保险（把非聚合列全部放进 GROUP BY）。
- 在明确“分组键是主键或唯一键，其他列函数依赖于它”的场景下，B 写法逻辑正确且更简洁。
- 当数据库配置或工具提示 ONLY_FULL_GROUP_BY 相关告警时，C 写法能消除歧义，同时保持只按主键分组的风格。

<a id="q13"></a>
### 问题13: 统计各类职称的教师人数
- 关键语法: `COUNT(*)` 按职称分组。
- 说明: 可结合 `ORDER BY` 观察人员分布。
- SQL 语句:
```sql
SELECT 职称, COUNT(*) AS 人数
FROM Teacher
GROUP BY 职称
ORDER BY 人数 DESC;
```
- 注意事项: 分组字段中的 `NULL` 会归为一个组；必要时可过滤掉未知职称。

<!-- 已根据要求移除饼图示例可视化，保留 SQL 与解释 -->

#### 进一步说明：GROUP BY 是否“自动去重”？必须搭配聚合函数吗？
- 本质：`GROUP BY` 会按照指定列把行“归为一组”，结果集是“每组一行”。当选择列表只包含分组键时，输出效果等同于“对这些键去重”，因此看起来像“自动去重”。
- 不必须搭配聚合函数：你可以只选分组键，不做聚合。例如第13题，如果不需要人数统计，可以写：
```sql
-- 仅列出每一种职称（去重效果）
SELECT 职称
FROM Teacher
GROUP BY 职称;
```
 这与 `SELECT DISTINCT 职称 FROM Teacher;` 等价，二者都能得到“每种职称一条”的结果。
- 何时需要聚合函数：当选择列表中除了分组键，还需要“组内汇总指标”（如人数、平均值、最大值等）时，必须使用聚合函数（例如 `COUNT(*)`、`AVG()`）。没有聚合函数，就只能输出分组键本身，无法得到汇总指标。
- 标准 SQL 与 MySQL 的差异：
  - 标准 SQL 要求选择列表中的“非聚合列”必须都出现在 `GROUP BY` 中，否则报错。
  - MySQL 在未启用 `ONLY_FULL_GROUP_BY` 的旧配置下，允许选择列表出现不在 `GROUP BY` 中、也未聚合的列，但这些列的值在组内是不确定的（语义不清晰，不推荐）。
  - MySQL 5.7+ 默认启用 `ONLY_FULL_GROUP_BY` 后，会强制遵循标准/函数依赖规则：仅当该列由分组键函数依赖（如主键唯一决定名称）时，才能不把它写进 `GROUP BY`。

对比示例：
```sql
-- 1) 只看每种职称（不需要聚合）
SELECT DISTINCT 职称 FROM Teacher;
-- 等价于
SELECT 职称 FROM Teacher GROUP BY 职称;

-- 2) 统计每种职称的人数（需要聚合）
SELECT 职称, COUNT(*) AS 人数
FROM Teacher
GROUP BY 职称
ORDER BY 人数 DESC;

-- 3) 错误/不推荐（在标准 SQL 下报错；旧版 MySQL 语义不确定）：
-- SELECT 职称, 姓名 FROM Teacher GROUP BY 职称;  -- 姓名不是分组键，也未聚合
-- 正确的替代要么把非分组列聚合，要么仅输出分组键：
SELECT 职称, GROUP_CONCAT(姓名 ORDER BY 姓名) AS 该职称包含的教师名单
FROM Teacher
GROUP BY 职称;
```

实践建议：
- 若只想“去重某列”，用 `DISTINCT` 更直观简洁；或用 `GROUP BY` 但仅选择分组键。
- 若要做“分组统计”，必须在选择列表中使用聚合函数（并确保非聚合列是分组键或函数依赖于分组键）。
- 为了跨数据库兼容与语义清晰，遵循“选择列表的非聚合列都包含在 GROUP BY 中”的规范；在 MySQL 下若依赖函数依赖规则，需要确认约束（主键/唯一键）存在。

<a id="q14"></a>
### 问题14: 查询教师人数少于 2 人的院系名称
- 关键语法: `HAVING COUNT(*) < 2`
- 说明: 聚合后筛选稀缺资源部门。
- SQL 语句:
```sql
SELECT 所属院系, COUNT(*) AS 教师数
FROM Teacher
GROUP BY 所属院系
HAVING COUNT(*) < 2;
```
- 注意事项: `HAVING` 用于聚合后筛选；与 `WHERE` 作用阶段不同。

模块导航：［返回目录］(#toc) | ［上一模块］(#module-4) | ［下一模块］(#module-6)

---

<a id="module-6"></a>
## 模块: 嵌套子查询与动态比较 (问题15-16)

<a id="q15"></a>
### 问题15: 查询选修西方经济学课程的学生信息
- 关键语法: 多层 `IN` 子查询。
- 说明: 先找课程编号，再定位课程ID，最终回溯学生。
- 主示例（每学生-课程编号一行，去重）：
```sql
SELECT S.学号,
       D.课程编号,
       S.姓名 AS 学生姓名,
       D.课程名称
FROM Student AS S
JOIN (
  SELECT G.学号,
         Sch.课程编号,
         MAX(C.课程名称) AS 课程名称  -- 课程编号唯一决定课程名称，用聚合确保分组语义一致
  FROM Grade AS G
  JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN Course   AS C   ON Sch.课程编号 = C.课程编号
  WHERE C.课程名称 = '西方经济学'
  GROUP BY G.学号, Sch.课程编号
) AS D ON D.学号 = S.学号;
```
- 注意事项: 也可改用 `EXISTS` 提升语义清晰与潜在性能；确保课程名称唯一。

#### 解题思路（自顶向下）：先明确目标表，再拆阶段
目标输出（可选字段）：学生编号、课程ID/课程编号、学生姓名、课程名称、以及学生的其他信息。
整体思路：
- 阶段1（构造“西方经济学选课临时表”D）：在成绩/排课/课程三表中，筛出“课程名称=西方经济学”的选课记录，得到包含“学号、课程ID、课程编号、课程名称”的集合。
- 阶段2（回连学生 S）：将 D 与 Student 表按学号连接，补齐学生姓名及其他信息，得到目标输出。

CTE 写法（可读性强，按“每学生-课程编号一行”去重）：
```sql
WITH 西经选课 AS (
  SELECT G.学号,
         Sch.课程编号,
         MAX(C.课程名称) AS 课程名称
  FROM Grade AS G
  JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN Course   AS C   ON Sch.课程编号 = C.课程编号
  WHERE C.课程名称 = '西方经济学'
  GROUP BY G.学号, Sch.课程编号
)
SELECT S.学号,
       西.课程编号,
       S.姓名 AS 学生姓名,
       西.课程名称
       -- 以及你想补充的学生信息列，如 S.性别, S.出生日期, S.所属院系 等
FROM Student AS S
JOIN 西经选课 AS 西 ON 西.学号 = S.学号;
```

派生表写法（不使用 CTE，按“每学生-课程编号一行”去重）：
```sql
SELECT S.学号,
       D.课程编号,
       S.姓名 AS 学生姓名,
       D.课程名称
FROM Student AS S
JOIN (
  SELECT G.学号,
         Sch.课程编号,
         MAX(C.课程名称) AS 课程名称
  FROM Grade AS G
  JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN Course   AS C   ON Sch.课程编号 = C.课程编号
  WHERE C.课程名称 = '西方经济学'
  GROUP BY G.学号, Sch.课程编号
) AS D ON D.学号 = S.学号;
```

EXISTS（半连接）写法：当只需要“学生信息”，不需要课程列时更简洁、天然去重
```sql
SELECT S.*
FROM Student AS S
WHERE EXISTS (
  SELECT 1
  FROM Grade AS G
  JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN Course   AS C   ON Sch.课程编号 = C.课程编号
  WHERE C.课程名称 = '西方经济学'
    AND G.学号 = S.学号
);
```

数据流视角拆解：
- 输入1：Student（学生维度）
- 输入2：由 Grade→Schedule→Course 过滤出的“西方经济学”选课事实（可能一名学生对应多条记录，如不同班次/学期）
- 连接：按学号把事实集与学生维度对齐，输出的行数等于“有选课事实的学生数”（若一个学生有多条选课事实，行数会是多倍）
- 去重策略：
  - 若目标是“每个学生一行”，使用 EXISTS 或在最终 SELECT 前加 DISTINCT S.学号,S.姓名（仅学生维度）。
  - 若目标是“每个学生-课程ID一行”，保留课程ID即可；如需“每个学生-课程编号一行”，但存在同一课程编号的多个班次，需要在事实层做择一（如 MIN(课程ID)）或按学期补充唯一性。

潜在重复与唯一性：
- 同一课程名称可能对应多个课程编号（不同院系或历史变更），需保证课程名称唯一或改用精确课程编号过滤。
- 同一课程编号可能开设多个班次/学期（多个课程ID），根据需求决定是否合并或保留明细。

索引与性能建议：
- Course(课程名称) 建索引（或使用 课程编号 精确过滤替代名称匹配）。
- Schedule(课程编号) 与 Grade(课程ID, 学号) 建索引有助于连接与过滤。
- 当只取学生维度时优先 EXISTS，数据库可短路匹配，更少中间行。

命名与可读性：
- 统一使用 S/G/Sch/C 别名，或在 CTE 中用有语义的中文名称（如“西经选课”），便于阅读与维护。


<a id="q16"></a>
### 问题16: 查询实发工资高于全体平均实发工资的教师
- 关键语法: 子查询计算整体平均值。
- 说明: 使用派生列重复计算以确保可读性。
- SQL 语句:
```sql
SELECT T.教师编号,
       T.姓名,
       (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资
FROM Teacher AS T
JOIN Salary AS S ON T.教师编号 = S.教师编号
WHERE (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) > (
    SELECT AVG(岗位工资 + 基本工资 + 津贴 - 公积金)
    FROM Salary
);
```
- 注意事项: 计算表达式可在外层 `SELECT` 中复用，避免重复书写可使用子查询或 CTE。

#### 进一步说明：为何不能在同一层的 WHERE 里直接写 AVG()？
- 逻辑顺序：`WHERE` 发生在分组/聚合之前（参考“总览：SQL 的逻辑执行顺序”），因此在同一查询层的 `WHERE` 子句中不能直接引用聚合函数（如 `AVG`）。
- 正确做法是先把“全局平均值”算出来，再在外层进行比较；常见的三种方式如下。

可用的三种正确写法：
1) 标量子查询（本题主方案，最通用）
```sql
SELECT T.教师编号,
       T.姓名,
       (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资
FROM Teacher AS T
JOIN Salary  AS S ON T.教师编号 = S.教师编号
WHERE (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) > (
  SELECT AVG(岗位工资 + 基本工资 + 津贴 - 公积金) FROM Salary
);
```

2) 连接一个“平均值”派生表（或 CROSS JOIN）
```sql
SELECT T.教师编号,
       T.姓名,
       (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资
FROM Teacher AS T
JOIN Salary  AS S ON T.教师编号 = S.教师编号
JOIN (SELECT AVG(岗位工资 + 基本工资 + 津贴 - 公积金) AS 全局平均 FROM Salary) AS A
WHERE (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) > A.全局平均;
```
说明：`(SELECT AVG(...))` 返回一行一列，作为常数表参与连接；用 `CROSS JOIN` 也可以：`CROSS JOIN (SELECT AVG(...) AS 全局平均) A`。

3) MySQL 8.0+ 的窗口函数（需外层过滤）
```sql
-- 窗口函数不能直接放在 WHERE 中（计算顺序限制），需要包一层：
SELECT *
FROM (
  SELECT T.教师编号,
         T.姓名,
         (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资,
         AVG(S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) OVER () AS 全局平均
  FROM Teacher AS T
  JOIN Salary  AS S ON T.教师编号 = S.教师编号
)
AS X
WHERE X.实发工资 > X.全局平均;
```
说明：`OVER ()` 表示对整个结果集窗口求平均；由于窗口函数通常不允许直接出现在 `WHERE`，因此需要在外层对子查询结果再过滤。

补充：如果你的目标是“按院系（或其它维度）比较本院系的实发工资是否高于本院系平均值”，则需要把平均值按维度分组（窗口或派生表分组），例如：
```sql
-- 维度平均值（以院系为例）
SELECT *
FROM (
  SELECT T.所属院系,
         T.姓名,
         (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资,
         AVG(S.岗位工资 + S.基本工资 + S.津贴 - S.公积金)
           OVER (PARTITION BY T.所属院系) AS 本院系平均
  FROM Teacher AS T
  JOIN Salary  AS S ON T.教师编号 = S.教师编号
)
AS X
WHERE X.实发工资 > X.本院系平均;
```

实践建议：
- 想比较“每行值 vs 全局平均值”，优先用标量子查询或连接平均值派生表；这是跨版本最稳定的做法。
- 若使用窗口函数，记得包一层再过滤；并确认 MySQL 版本为 8.0+。
- 不要在同一层 `WHERE` 里直接写 `AVG()` 等聚合函数；如果需要组后筛选，请用 `HAVING`（它发生在聚合之后）。

#### 术语解释：标量子查询（Scalar Subquery）
- 定义：返回“一行一列”的子查询，结果可作为一个标量值参与表达式计算。它可以出现在 `SELECT` 列表、`WHERE`、`HAVING`、`ORDER BY`、`SET` 等允许表达式的地方。
- 返回行数约束：必须最多返回一行。如果返回多行，MySQL 会报错 “Subquery returns more than 1 row”。如果返回零行，结果为 `NULL`。
- 常见用途：
  1) 与单值比较：`薪资表达式 > (SELECT AVG(...) FROM Salary)`（本题示例）。
  2) 列内补充属性（查维度）：
     ```sql
     SELECT T.教师编号,
            (SELECT D.院系名称 FROM Dept AS D WHERE D.院系ID = T.所属院系ID) AS 院系名称
     FROM Teacher AS T;
     ```
     上例中标量子查询充当“按主键取名称”的内联查找，功能上类似一次 LEFT JOIN，但写法更局部。
  3) 相关子查询（correlated）：子查询引用外层列，实现“按维度”计算：
     ```sql
     SELECT T.教师编号, T.姓名,
            (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资
     FROM Teacher AS T
     JOIN Salary  AS S ON T.教师编号 = S.教师编号
     WHERE (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) > (
       SELECT AVG(S2.岗位工资 + S2.基本工资 + S2.津贴 - S2.公积金)
       FROM Salary AS S2
       JOIN Teacher AS T2 ON S2.教师编号 = T2.教师编号
       WHERE T2.所属院系 = T.所属院系  -- 相关引用：按院系比较本院系平均
     );
     ```
- 与 `IN/EXISTS` 的区别：标量子查询返回单个值，用于 `=`、`>`、`<` 等比较；`IN/EXISTS` 子查询返回集合/存在性，用于集合包含或存在性判断。比如“选修某课的学生”适合 `EXISTS`，而“与全局平均比较”适合标量子查询。
- 空值行为：若标量子查询返回 `NULL`，与其的比较（如 `> NULL`）结果为未知（`NULL`），在 `WHERE` 中相当于不匹配。可用 `COALESCE(子查询结果, 0)` 等方式设定默认值。
- 性能注意：
  - 非相关标量子查询（不引用外层列）通常只计算一次，优化器可把它视为常量（尤其作为派生表连接时）。
  - 相关标量子查询可能“每行计算一次”，需保证子查询路径上有合适索引；当出现性能瓶颈时，可改写为 JOIN + 分组/窗口函数。


模块导航：［返回目录］(#toc) | ［上一模块］(#module-5) | ［下一模块］(#module-7)

---

<a id="module-7"></a>
## 模块: 数据更新、视图与 CASE 表达式 (问题17-19)

<a id="q17"></a>
### 问题17: 将红楼梦选读课程的成绩增加 5 分（上限 100 分）
- 关键语法: `UPDATE + CASE/LEAST`
- 说明: 建议先备份数据，再执行更新。
- SQL 语句:
```sql
UPDATE Grade
SET 成绩 = LEAST(成绩 + 5, 100)
WHERE 课程ID IN (
    SELECT Sch.课程ID
    FROM Schedule AS Sch
    JOIN Course AS C ON Sch.课程编号 = C.课程编号
    WHERE C.课程名称 = '红楼梦选读'
);
```
- 注意事项: `LEAST` 防止超过 100；对 `NULL` 成绩行会产生 `NULL + 5 = NULL`，无需特别处理。

#### 进一步说明：UPDATE 的逻辑执行顺序与数据流
- 逻辑阶段（简化视角）：
  1) 选定目标行：用 `FROM/JOIN/WHERE`（或子查询/EXISTS/IN）先筛出需要更新的行。
  2) 计算新值：对每个被选中的行，按 `SET` 子句计算新值（表达式可引用当前行的列、常量、函数、甚至子查询）。
  3) 写入与约束：把新值持久化到表，触发约束/触发器，参与事务提交/回滚。
- 与你的直觉一致：更新发生在“查询筛选出目标行”之后。数据库不一定会物化一个“中间查询结果表”，但逻辑上确实是“先选谁，再改谁”。

针对本题的数据流：
- 输入：Grade 表（事实行），辅以 Schedule 和 Course（通过子查询筛选课程ID）。
- WHERE：`课程ID IN (子查询)` 选出“红楼梦选读”的成绩行。
- SET：对每个被选中行计算 `LEAST(成绩 + 5, 100)` 并写入。

MySQL 细节与常见写法：
- SET 多列赋值的求值顺序是“从左到右”，后面的表达式可见前面刚更新的列新值：
  ```sql
  UPDATE t SET a = a + 1, b = a;  -- b 会看到更新后的 a
  ```
- JOIN 版 UPDATE（避免 IN 子查询，语义更直观）：
  ```sql
  UPDATE Grade AS G
  JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN Course   AS C   ON Sch.课程编号 = C.课程编号
  SET G.成绩 = LEAST(G.成绩 + 5, 100)
  WHERE C.课程名称 = '红楼梦选读';
  ```
- EXISTS 版 UPDATE（半连接筛选目标行）：
  ```sql
  UPDATE Grade AS G
  SET G.成绩 = LEAST(G.成绩 + 5, 100)
  WHERE EXISTS (
    SELECT 1
    FROM Schedule AS Sch
    JOIN Course   AS C ON Sch.课程编号 = C.课程编号
    WHERE Sch.课程ID = G.课程ID
      AND C.课程名称 = '红楼梦选读'
  );
  ```

NULL 与安全更新：
- 若希望把 `NULL` 当 0 加分，可写：`SET 成绩 = LEAST(COALESCE(成绩, 0) + 5, 100)`。
- MySQL 的 safe-updates 模式可能要求 WHERE 使用索引列或加 `LIMIT`，以避免全表更新；建议在测试环境先 SELECT 预览：
  ```sql
  SELECT COUNT(*)
  FROM Grade AS G
  JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN Course   AS C   ON Sch.课程编号 = C.课程编号
  WHERE C.课程名称 = '红楼梦选读';  -- 预估影响行数
  ```

事务与回滚：
- 在重要数据上执行 UPDATE 前，建议：
  - BEGIN 事务；
  - 先用同样的筛选条件做 SELECT 预览；
  - 执行 UPDATE；
  - 再次 SELECT 校验；
  - 满意后 COMMIT；如需撤销，ROLLBACK。


<a id="q18"></a>
### 问题18: 创建视图 V_FailingGrades 显示所有不及格成绩记录
- 关键语法: `CREATE VIEW ... AS`
- 说明: 视图可重复使用，注意先删除已存在的同名视图。
- SQL 语句:
```sql
DROP VIEW IF EXISTS V_FailingGrades;
CREATE VIEW V_FailingGrades AS
SELECT S.姓名,
       C.课程名称,
       G.成绩
FROM Grade AS G
JOIN Student AS S ON G.学号 = S.学号
JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
JOIN Course AS C ON Sch.课程编号 = C.课程编号
WHERE G.成绩 < 60;
```
- 注意事项: 视图定义中的表与列需具备稳定性；必要时为视图结果添加索引的物化替代方案（如表）。

#### 可选写法：CTE 与 EXISTS（以及何时用标量子查询）
- CTE 写法（MySQL 8.0+ 支持）：
```sql
WITH 不及格 AS (
  SELECT S.姓名,
         C.课程名称,
         G.成绩
  FROM Grade AS G
  JOIN Student AS S ON G.学号 = S.学号
  JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN Course   AS C   ON Sch.课程编号 = C.课程编号
  WHERE G.成绩 < 60
)
SELECT *
FROM 不及格;
```
说明：CTE 是“语句级的临时命名子查询”，仅在本条 SQL 内有效，适合把复杂逻辑分解成多个阶段。

- EXISTS（当只需要学生维度时更简洁）：
```sql
SELECT S.姓名
FROM Student AS S
WHERE EXISTS (
  SELECT 1
  FROM Grade AS G
  JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
  JOIN Course   AS C   ON Sch.课程编号 = C.课程编号
  WHERE G.成绩 < 60
    AND G.学号 = S.学号
);
```
说明：EXISTS 判断“是否存在不及格记录”，适合只返回学生信息场景；如果需要课程与成绩明细，仍需 JOIN 取出相应列。

- 标量子查询在该题的适用场景：
  本题核心是产生“不及格多行明细”，标量子查询不适合直接产出多行数据，但可用于：
  1) 动态阈值：`WHERE G.成绩 < COALESCE((SELECT 值 FROM 参数 WHERE 键='及格线'), 60)`
  2) 为每行补充单值属性：在 SELECT 列表中用子查询按主键取某个单值（不过更推荐 JOIN）。

#### 视图 vs CTE vs 标量子查询：区别与选择
- 视图（View）：
  - 持久的数据库对象：把查询逻辑命名并保存，供后续复用（可被其他查询再 JOIN/过滤）。
  - 权限与安全：可以对视图授予权限，隐藏底层表的敏感列（Definer/Invoker 安全模型）。
  - 非物化：MySQL 视图默认不物化，查询时会展开为底层 SELECT；无法对视图本身建索引，依赖底层表索引与优化器的推导。
  - 适用：逻辑可复用、需要统一口径或权限隔离。

- CTE（WITH 子句）：
  - 语句级、一次性：只在当前查询有效，不会保存为对象；适合把复杂查询拆阶段，提升可读性与维护性。
  - 版本要求：MySQL 8.0+ 支持；MySQL 5.7 不支持 WITH，可用派生表替代。
  - 性能：优化器可能将 CTE 内联或物化，具体看查询结构；用 EXPLAIN 检查执行计划。
  - 适用：一次性查询、需要分步构造或多次复用中间结果（同一语句内）。

- 标量子查询（Scalar Subquery）：
  - 返回一行一列的单值，出现在 SELECT/WHERE/HAVING/ORDER BY 等表达式位置。
  - 适用：比较/补充单值（如全局阈值、配置项、派生标量）；不适合产出多行明细。

选择建议：
- 若“不及格明细”会被反复使用或被其它查询复用，优先创建视图（V_FailingGrades）。
- 仅在单条查询里分步处理，使用 CTE（或派生表）更清晰；当只判断存在性时，用 EXISTS 更高效且语义清晰。
- 阈值或单值配置用标量子查询即可；若该值会频繁使用，考虑专门的配置表 + 视图统一暴露。

#### 深入：EXISTS 的语义、价值与与 IN/JOIN 的选择
- EXISTS 的本质：
  - 它是一个“存在性测试”，返回布尔值（存在/不存在），与内层子查询返回的具体内容无关。
  - 优化器通常将其实现为半连接（semi-join），对每一行外层记录，检查是否能在内层找出至少一条匹配行；一旦命中即可“短路”。
- 与 JOIN 的区别：
  - JOIN 是“行扩展”，匹配到几条就产生几条结果；如果只需要判断是否存在匹配，JOIN 会带来重复行，需要 DISTINCT 或分组去重，语义与成本都更重。
  - EXISTS 不会把内层行带到结果集中，天然避免多重匹配造成的“行数膨胀”。这在第15题“只需要学生维度”时尤其合适。
- 与 IN 的区别：
  - IN 是“集合包含”比较，尤其适合非相关子查询返回“单列值集合”的场景；但当集合很大、且每行都需要比对时，存在内存/物化成本。
  - NULL 陷阱：`NOT IN (子查询)` 如果集合里存在 NULL，将导致逻辑不符合预期（比较结果变成未知）。`NOT EXISTS` 在语义上更健壮，常用于“反连接”（anti-join）。
  - 多列条件：EXISTS 可以在子查询里书写任意复杂的连接条件（等值/范围/复合判断），IN 通常仅用于单列集合匹配。
- 性能与优化：
  - 对选择性高的存在性判断（内层快速命中），EXISTS 的短路优势明显；配合恰当索引（内层谓词涉及的列）更佳。
  - 许多数据库会在简单场景下将 `IN` 和 `EXISTS` 互相改写，性能差距不一定显著；在可读性与正确性上优先选择更清晰的写法。
- 反直觉的来源与正确心智模型：
  - 反直觉：EXISTS 的子查询看起来“没有返回列”，却能影响结果；其实它只是负责回答“有没有匹配”，而不是“返回什么”。
  - 心智模型：把 EXISTS 看作“布尔探针”，它的价值在于避免不必要的数据带出与重复行，并正确表达“存在/不存在”的业务语义。
- 选择建议（速查）：
  - 只需要外层行、按存在性筛选：选 EXISTS（语义清晰、避免行膨胀）。
  - 需要返回内层列或明细：选 JOIN（或 CTE/派生表）产出所需列。
  - 单列集合包含、无 NULL、非相关：`IN (子查询)` 简洁可读。
  - 反连接（找“不存在匹配”的外层行）：`NOT EXISTS` 更健壮，优于 `NOT IN`。
- 示例对比：
  - 问题11：找“没有排课记录的教师”——`LEFT JOIN ... WHERE 右表列 IS NULL` 与 `NOT EXISTS` 等价，但 `NOT EXISTS` 更难误用（不会因为 WHERE 写了右表条件而把 LEFT JOIN 变成 INNER JOIN）。
  - 问题15：当只需要学生名单时，用 `EXISTS` 比 `JOIN` 更直观且避免重复；当需要课程明细，就改用 `JOIN` 并明确输出粒度（如“每学生-课程编号一行”）。



<a id="q19"></a>
### 问题19: 按教师实发工资划分等级
- 关键语法: `CASE WHEN ... THEN ... ELSE ... END`
- 说明: 根据自定义阈值给工资打标签。
- SQL 语句:
```sql
SELECT T.姓名,
       (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资,
       CASE
           WHEN (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) >= 4000 THEN '高'
           WHEN (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) >= 3000 THEN '中'
           ELSE '低'
       END AS 工资等级
FROM Teacher AS T
JOIN Salary AS S ON T.教师编号 = S.教师编号;
```
- 注意事项: `CASE` 分支从上到下匹配，注意阈值顺序避免覆盖逻辑错误。

模块导航：［返回目录］(#toc) | ［上一模块］(#module-6) | ［下一模块］(#module-8)

---

<a id="module-8"></a>
## 模块: 高级 SQL 技巧 (问题20-23)

<a id="q20"></a>
### 问题20: 查询每门课程成绩排名前两名的学生
- 关键语法: 窗口函数 `RANK() OVER (PARTITION BY ... ORDER BY ...)`
- 说明: 使用 CTE 提升可读性，过滤排名小于等于 2 的记录。
- SQL 语句:
```sql
WITH RankedGrades AS (
    SELECT S.姓名,
           C.课程名称,
           G.成绩,
           RANK() OVER (PARTITION BY C.课程名称 ORDER BY G.成绩 DESC) AS 成绩排名
    FROM Grade AS G
    JOIN Student AS S ON S.学号 = G.学号
    JOIN Schedule AS Sch ON Sch.课程ID = G.课程ID
    JOIN Course AS C ON Sch.课程编号 = C.课程编号
    WHERE G.成绩 IS NOT NULL
)
SELECT *
FROM RankedGrades
WHERE 成绩排名 <= 2;
```
- 注意事项: 需 MySQL 8.0+ 支持窗口函数；`RANK` 会产生并列名次，若需严格前 N 可用 `DENSE_RANK` 或限制数量的 `ROW_NUMBER`。

<a id="q21"></a>
### 问题21: 查询成绩高于所在课程平均分的学生
- 关键语法: 相关子查询比较行内与分组平均值。
- 说明: 内层查询按课程ID计算平均成绩。
- SQL 语句:
```sql
SELECT S.姓名,
       C.课程名称,
       G1.成绩
FROM Grade AS G1
JOIN Student AS S ON S.学号 = G1.学号
JOIN Schedule AS Sch ON Sch.课程ID = G1.课程ID
JOIN Course AS C ON Sch.课程编号 = C.课程编号
WHERE G1.成绩 > (
    SELECT AVG(G2.成绩)
    FROM Grade AS G2
    WHERE G2.课程ID = G1.课程ID
);
```
- 注意事项: 对 `NULL` 成绩的处理将影响平均值；必要时在子查询中排除 `NULL`。

<a id="q22"></a>
### 问题22: 合并教授和会计学院学生的名单
- 关键语法: `UNION ALL`
- 说明: 通过 Department 反查院系名称以锁定会计学院。
- SQL 语句:
```sql
SELECT 姓名, '教师' AS 身份
FROM Teacher
WHERE 职称 = '教授'
UNION ALL
SELECT S.姓名, '学生' AS 身份
FROM Student AS S
JOIN Department AS D ON S.所属院系 = D.院系编号
WHERE D.院系名称 = '会计学院';
```
- 注意事项: `UNION ALL` 不去重；若需去重使用 `UNION`（代价更高）。

<a id="q23"></a>
### 问题23: 删除所有选修数据库原理与应用课程的成绩记录
- 关键语法: `DELETE + 派生子查询`
- 说明: MySQL 避免 1093 错误的常用写法是再包一层派生表。
- SQL 语句:
```sql
DELETE FROM Grade
WHERE 学号 IN (
    SELECT 学号 FROM (
        SELECT G.学号
        FROM Grade AS G
        JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
        JOIN Course AS C ON Sch.课程编号 = C.课程编号
        WHERE C.课程名称 = '数据库原理与应用'
    ) AS temp
);
```
- 注意事项: 删除操作不可逆，建议先 `SELECT` 验证目标集；或在事务中执行以支持回滚。

模块导航：［返回目录］(#toc) | ［上一模块］(#module-7)

---

最后更新日期: 2025-11-04
