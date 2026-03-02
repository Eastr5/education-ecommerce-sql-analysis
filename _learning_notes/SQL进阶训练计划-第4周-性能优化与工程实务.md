目标与范围：
- 将前 3 周的查询与建模成果落到工程层面：索引调优、执行计划分析、视图与权限管理、备份恢复、事务与锁控制。
- 环境：MySQL 8.0.43、Workbench/MCP；库：`sql学习`（必要时在沙箱库演练）。

项目目录与命名约定：
- 文档目录：`_learning_notes/`
  - 本周文件：`SQL进阶训练计划-第4周-性能优化与工程实务.md`
- 练习脚本：建议新增 `Week4_engineering.sql`（或继续维护 `题目思路.sql`）。

目录
- 1. 本周训练清单（5 个核心题目）
- 2. EXPLAIN 读法与优化模板
- 3. 运维与工程模板（权限/备份/事务）
- 4. 与现有文档的关联引用与收尾交付

---

## 1. 本周训练清单（5 个核心题目）

### 题目 1：基于 EXPLAIN 的查询调优（前后对比）
目标：选取第 1/2 周中的任一复杂查询，完成“调优前/调优后”的 EXPLAIN 对比（含索引调整）。

示例流程：
```sql
-- 1) 原查询执行计划
EXPLAIN
SELECT T.教师编号, T.姓名,
       COUNT(DISTINCT Sch.课程编号) AS 课程数,
       COUNT(DISTINCT G.学号)      AS 覆盖学生数
FROM teacher  AS T
LEFT JOIN schedule AS Sch ON Sch.教师编号 = T.教师编号
LEFT JOIN grade    AS G   ON G.课程ID     = Sch.课程ID
GROUP BY T.教师编号, T.姓名;

-- 2) 添加索引（示例）
CREATE INDEX idx_schedule_teacher_course ON schedule(教师编号, 课程编号);
CREATE INDEX idx_grade_course_student   ON grade(课程ID, 学号);

-- 3) 再次 EXPLAIN 比较 type/key/rows/filtered/Extra
EXPLAIN ... 同上 ...;
```
观察：是否出现更优的连接类型（如 `ref`/`range`），`rows` 更小，`Extra` 出现 `Using index`/`Using where` 的合理组合。

### 题目 2：索引覆盖与联合索引设计
目标：针对固定过滤与排序场景设计联合索引，实现索引覆盖或减少回表。

示例 DDL 与验证：
```sql
-- 查询常按 课程ID 过滤、按 成绩 降序排序，可考虑：
CREATE INDEX idx_grade_course_score_student ON grade(课程ID, 成绩 DESC, 学号);

-- 验证：
EXPLAIN SELECT 学号, 成绩 FROM grade WHERE 课程ID = ? ORDER BY 成绩 DESC;
```
注意：选择性高的列放前；排序方向可在索引中指定（InnoDB 支持升降序存储表达）。

### 题目 3：视图与只读账号管理
目标：为常用分析聚合创建只读视图，并为数据分析账号授予只读权限。

示例 DDL：
```sql
CREATE OR REPLACE VIEW v_course_grade_stats AS
SELECT C.课程编号,
       C.课程名称,
       COUNT(G.成绩)                                                   AS 计分人数,
       ROUND(AVG(G.成绩), 2)                                          AS 平均分,
       SUM(CASE WHEN G.成绩 IS NOT NULL AND G.成绩 < 60 THEN 1 ELSE 0 END) AS 不及格人数
FROM grade    AS G
JOIN schedule AS Sch ON G.课程ID = Sch.课程ID
JOIN course   AS C   ON Sch.课程编号 = C.课程编号
GROUP BY C.课程编号, C.课程名称;

-- 只读账号（本机示例）
CREATE USER IF NOT EXISTS 'analyst'@'localhost' IDENTIFIED BY 'Analyst@2025';
GRANT SELECT ON `sql学习`.* TO 'analyst'@'localhost';
FLUSH PRIVILEGES;
```
验证：使用 analyst 账号连接，仅能查询视图与表，不能修改数据。

### 题目 4：备份与恢复（命令行与 Workbench）
目标：掌握导出/导入流程，形成可重复的备份策略（含字符集与触发器/例程）。

命令行示例（PowerShell）：
```bash
# 导出（包含触发器/例程）：
mysqldump -h 127.0.0.1 -P 3306 -u root -p --routines --triggers --databases sql学习 > D:\2025\MySQL\backup_sql学习_周练.sql

# 导入：
mysql -h 127.0.0.1 -P 3306 -u root -p < D:\2025\MySQL\backup_sql学习_周练.sql
```
Workbench：使用 Data Export / Data Import 面板选择库与对象，确认字符集为 utf8mb4。

### 题目 5：事务与锁（隔离级别演示）
目标：在测试表上演示事务提交与回滚、隔离级别对并发读写的影响。

示例流程：
```sql
-- 查看隔离级别
SELECT @@transaction_isolation;

-- 设置为 READ COMMITTED（会话级）
SET SESSION TRANSACTION ISOLATION LEVEL READ COMMITTED;

START TRANSACTION;
UPDATE grade SET 成绩 = 60 WHERE 学号 = 'S0001' AND 课程ID = 1;
-- 在另一个会话观察读到的值差异
ROLLBACK;  -- 或 COMMIT 观察持久化效果
```
注意：在生产环境中谨慎更新成绩。建议在沙箱库或测试表上进行演示。

---

## 2. EXPLAIN 读法与优化模板

- 关键字段：id/select_type/table/type/possible_keys/key/key_len/ref/rows/filtered/Extra。
- 优化目标：更优的 `type`（如 `ref`/`range` 优于 `ALL`）、更精确的 `key` 命中、更小的 `rows`、合理的 `Extra`（避免 `Using filesort`/`Using temporary`）。
- 方法：索引设计、SQL 重写（减少函数包裹、拆子查询）、统计信息刷新（ANALYZE TABLE）。

---

## 3. 运维与工程模板（权限/备份/事务）

- 权限：最小权限原则，分析场景多用只读账号；复杂场景用角色聚合权限。
- 备份：全库/单库/按表导出，含例程与触发器；定期与按需结合。
- 事务：隔离级别影响并发读写；在写操作多的环境下观察锁等待并调整策略。

---

## 4. 与现有文档的关联引用与收尾交付

- 与第 1/2/3 周联动：选择一至两条查询贯穿全流程（索引→EXPLAIN→视图→权限→备份）。
- 收尾交付建议：
  - `_learning_notes/WeekX总结.md` 汇总本月训练收获与截图（可由我后续生成）。
  - `reports/` 目录存放关键结果的导出 CSV 与说明。

