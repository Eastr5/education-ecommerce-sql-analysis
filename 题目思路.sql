/*
 * Project: Business Analytics & Reporting Queries
 * Description: A collection of SQL solutions for business questions ranging from 
 *              basic filtering to complex window functions and reporting.
 * Author: Portfolio User
 * Date: 2025-03-02
 * Module: Analytics
 */

/* =========================================================
 * 模块: 基础查询 (问题1-2)
 * 知识要点:
 * - SELECT * 适合快速浏览整表。
 * - 指定列名可以避免冗余数据返回。
 * ========================================================= */

/*
 * 问题1: 查询所有课程信息。
 * 关键语法: SELECT * FROM Course;
 * 说明: 查看 Course 表的完整结构与样例数据。
 */
SELECT *
FROM Course;

/*
 * 问题2: 查询所有教师的姓名、性别、所属院系和职称。
 * 关键语法: SELECT 列A, 列B FROM 表;
 * 说明: 仅投影需要的列, 便于针对性展示信息。
 */
SELECT 姓名, 性别, 所属院系, 职称
FROM Teacher;

/* =========================================================
 * 模块: 条件筛选与比较 (问题3-5)
 * 知识要点:
 * - 使用 WHERE、IN、LIKE、BETWEEN 等条件运算符筛选记录。
 * - 模糊匹配可通过 LIKE 结合百分号通配符完成。
 * ========================================================= */

/*
 * 问题3: 查询属于财政学院或经济学院的教师信息。
 * 关键语法: WHERE 列 IN (...);
 * 说明: IN 比多个 OR 更简洁, 适合枚举型筛选。
 */
SELECT *
FROM Teacher
WHERE 所属院系 IN ('财政学院', '经济学院');

/*
 * 问题4: 查询姓名中包含“杨”字的教师信息。
 * 关键语法: LIKE '%字%';
 * 说明: 使用通配符百分号匹配任意长度字符串。
 */
SELECT *
FROM Teacher
WHERE 姓名 LIKE '%杨%';

/*
 * 问题5: 查询成绩在 60 到 90 分之间的学生学号和成绩。
 * 关键语法: BETWEEN 起始 AND 结束;
 * 说明: BETWEEN 默认包含边界值, 适合表达区间。
 */
SELECT 学号, 成绩
FROM Grade
WHERE 成绩 BETWEEN 60 AND 90;

/* =========================================================
 * 模块: 日期计算与结果排序 (问题6-8)
 * 知识要点:
 * - TIMESTAMPDIFF 与 CURDATE 组合可计算年龄等时间差。
 * - ORDER BY 支持多列排序并可混合升序、降序。
 * ========================================================= */

/*
 * 问题6: 查询所有学生的姓名、出生日期和年龄。
 * 关键语法: TIMESTAMPDIFF(YEAR, 出生日期, CURDATE());
 * 说明: 直接在 SELECT 中派生年龄字段。
 */
SELECT 姓名, 出生日期,
       TIMESTAMPDIFF(YEAR, 出生日期, CURDATE()) AS 年龄
FROM Student;

/*
 * 问题7: 查询所有非党员且年龄大于 40 岁的教师信息。
 * 关键语法: 复合 WHERE 条件;
 * 说明: 逻辑与 (AND) 同时约束布尔字段与计算字段。
 */
SELECT *
FROM Teacher
WHERE 是否党员 = FALSE
  AND TIMESTAMPDIFF(YEAR, 出生日期, CURDATE()) > 40;

/*
 * 问题8: 查询所有学生, 按所属院系升序, 同一院系内按性别降序。
 * 关键语法: ORDER BY 列1 ASC, 列2 DESC;
 * 说明: 多字段排序可提升结果的可读性。
 */
SELECT *
FROM Student
ORDER BY 所属院系 ASC, 性别 DESC;

/* =========================================================
 * 模块: 连接查询与派生列 (问题9-11)
 * 知识要点:
 * - INNER JOIN 将多表连接在一起, 以业务键合并数据。
 * - LEFT JOIN 可找到缺少关联记录的对象。
 * ========================================================= */

/*
 * 问题9: 显示财政学院教师的姓名及实发工资。
 * 关键语法: JOIN 并在 SELECT 中计算派生列;
 * 说明: 实发工资 = 岗位工资 + 基本工资 + 津贴 - 公积金。
 */
SELECT T.姓名,
       (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资
FROM Teacher AS T
JOIN Salary AS S ON T.教师编号 = S.教师编号
WHERE T.所属院系 = '财政学院';

/*
 * 问题10: 查询学生的院系名称、学号、姓名、课程名称及成绩。
 * 关键语法: 多表 JOIN;
 * 说明: 通过学号、课程ID 与课程编号层层关联四张表。
 */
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

/*
 * 问题11: 查询尚未安排课程的教师信息。
 * 关键语法: LEFT JOIN ... WHERE 关联列 IS NULL;
 * 说明: 找出在 Teacher 中存在但在 Schedule 中缺失的教师。
 */
SELECT T.*
FROM Teacher AS T
LEFT JOIN Schedule AS Sch ON T.教师编号 = Sch.教师编号
WHERE Sch.课程ID IS NULL;

/* =========================================================
 * 模块: 分组聚合与统计分析 (问题12-14)
 * 知识要点:
 * - GROUP BY 与聚合函数可对每个分组做统计。
 * - HAVING 在聚合后筛选符合条件的组。
 * ========================================================= */

/*
 * 问题12: 统计各课程的平均分、最高分和最低分。
 * 关键语法: AVG, MAX, MIN 配合 GROUP BY;
 * 说明: 过滤掉 NULL 成绩, 确保统计准确。
 */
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

/*
 * 问题13: 统计各类职称的教师人数。
 * 关键语法: COUNT(*) 按职称分组;
 * 说明: 可结合 ORDER BY 观察人员分布。
 */
SELECT 职称, COUNT(*) AS 人数
FROM Teacher
GROUP BY 职称
ORDER BY 人数 DESC;

/*
 * 问题14: 查询教师人数少于 2 人的院系名称。
 * 关键语法: HAVING COUNT(*) < 2;
 * 说明: 聚合后筛选稀缺资源部门。
 */
SELECT 所属院系, COUNT(*) AS 教师数
FROM Teacher
GROUP BY 所属院系
HAVING COUNT(*) < 2;

/* =========================================================
 * 模块: 嵌套子查询与动态比较 (问题15-16)
 * 知识要点:
 * - IN 子查询可逐层定位目标记录。
 * - 标量子查询提供动态阈值与整体统计对比。
 * ========================================================= */

/*
 * 问题15: 查询选修西方经济学课程的学生信息。
 * 关键语法: 多层 IN 子查询;
 * 说明: 先找课程编号, 再定位课程ID, 最终回溯学生。
 */
SELECT *
FROM Student
WHERE 学号 IN (
    SELECT G.学号
    FROM Grade AS G
    JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
    JOIN Course AS C ON Sch.课程编号 = C.课程编号
    WHERE C.课程名称 = '西方经济学'
);

/*
 * 问题16: 查询实发工资高于全体平均实发工资的教师。
 * 关键语法: 子查询计算整体平均值;
 * 说明: 使用派生列重复计算以确保可读性。
 */
SELECT T.教师编号,
       T.姓名,
       (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资
FROM Teacher AS T
JOIN Salary AS S ON T.教师编号 = S.教师编号
WHERE (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) > (
    SELECT AVG(岗位工资 + 基本工资 + 津贴 - 公积金)
    FROM Salary
);

/* =========================================================
 * 模块: 数据更新、视图与 CASE 表达式 (问题17-19)
 * 知识要点:
 * - UPDATE 可结合 CASE 或 LEAST 完成条件更新。
 * - 视图封装复杂查询, CASE 帮助派生分类信息。
 * ========================================================= */

/*
 * 问题17: 将红楼梦选读课程的成绩增加 5 分 (上限 100 分)。
 * 关键语法: UPDATE + CASE/LEAST;
 * 说明: 建议先备份数据, 再执行更新。
 */
UPDATE Grade
SET 成绩 = LEAST(成绩 + 5, 100)
WHERE 课程ID IN (
    SELECT Sch.课程ID
    FROM Schedule AS Sch
    JOIN Course AS C ON Sch.课程编号 = C.课程编号
    WHERE C.课程名称 = '红楼梦选读'
);

/* 可选: 查看更新结果 */
-- SELECT * FROM Grade WHERE 课程ID IN (SELECT 课程ID FROM Schedule WHERE 课程编号 = '0002');

/*
 * 问题18: 创建视图 V_FailingGrades 显示所有不及格成绩记录。
 * 关键语法: CREATE VIEW ... AS;
 * 说明: 视图可重复使用, 注意先删除已存在的同名视图。
 */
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

-- SELECT * FROM V_FailingGrades;

/*
 * 问题19: 按教师实发工资划分等级。
 * 关键语法: CASE WHEN ... THEN ... ELSE ... END;
 * 说明: 根据自定义阈值给工资打标签。
 */
SELECT T.姓名,
       (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) AS 实发工资,
       CASE
           WHEN (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) >= 4000 THEN '高'
           WHEN (S.岗位工资 + S.基本工资 + S.津贴 - S.公积金) >= 3000 THEN '中'
           ELSE '低'
       END AS 工资等级
FROM Teacher AS T
JOIN Salary AS S ON T.教师编号 = S.教师编号;

/* =========================================================
 * 模块: 高级 SQL 技巧 (问题20-23)
 * 知识要点:
 * - 公共表表达式和窗口函数可处理分区排名。
 * - 相关子查询、UNION ALL 与派生表删除是进阶用法。
 * ========================================================= */

/*
 * 问题20: 查询每门课程成绩排名前两名的学生。
 * 关键语法: 窗口函数 RANK() OVER (PARTITION BY ... ORDER BY ...);
 * 说明: 使用 CTE 提升可读性, 过滤排名小于等于 2 的记录。
 */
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

/*
 * 问题21: 查询成绩高于所在课程平均分的学生。
 * 关键语法: 相关子查询比较行内与分组平均值。
 * 说明: 内层查询按课程ID计算平均成绩。
 */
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

/*
 * 问题22: 合并教授和会计学院学生的名单。
 * 关键语法: UNION ALL;
 * 说明: 通过 Department 反查院系名称以锁定会计学院。
 */
SELECT 姓名, '教师' AS 身份
FROM Teacher
WHERE 职称 = '教授'
UNION ALL
SELECT S.姓名, '学生' AS 身份
FROM Student AS S
JOIN Department AS D ON S.所属院系 = D.院系编号
WHERE D.院系名称 = '会计学院';

/*
 * 问题23: 删除所有选修数据库原理与应用课程的成绩记录。
 * 关键语法: DELETE + 派生子查询;
 * 说明: MySQL 避免 1093 错误的常用写法是再包一层派生表。
 */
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

/* =========================================================
 * 模块: 漏斗分析与转化率 (Funnel Analysis) [新增模块]
 * 知识要点:
 * - 漏斗模型 (Funnel Model): 衡量用户从起点到终点各阶段的转化率。
 * - 核心指标: 绝对转化率 (Overall Conversion) 与 相对转化率 (Step-by-step Conversion)。
 * - 常见场景: 电商下单流程 (浏览->加购->支付), 教育选课流程 (入学->选课->及格->优秀)。
 * ========================================================= */

/*
 * 问题24: [电商场景] 用户下单转化漏斗 (基于 sandbox_ecommerce 库)
 * 场景: 统计 注册用户 -> 下单用户 -> 购买iPhone用户 的转化情况。
 * 说明: 使用 LEFT JOIN 确保保留上一层级的所有用户，通过 COUNT(DISTINCT) 计算转化。
 */
-- 假设当前连接的是 sandbox_ecommerce 库 (需先运行 Week3 建表脚本)
/*
SELECT
    COUNT(DISTINCT U.id) AS 注册用户数,
    COUNT(DISTINCT O.user_id) AS 下单用户数,
    COUNT(DISTINCT CASE WHEN P.name LIKE '%iPhone%' THEN O.user_id END) AS 购买iPhone用户数,
    -- 计算转化率
    CONCAT(ROUND(COUNT(DISTINCT O.user_id) / COUNT(DISTINCT U.id) * 100, 1), '%') AS 下单转化率,
    CONCAT(ROUND(COUNT(DISTINCT CASE WHEN P.name LIKE '%iPhone%' THEN O.user_id END) / COUNT(DISTINCT O.user_id) * 100, 1), '%') AS iPhone购买占比
FROM users AS U
LEFT JOIN orders AS O ON U.id = O.user_id AND O.status = 'PAID'
LEFT JOIN order_items AS OI ON O.order_id = OI.order_id
LEFT JOIN products AS P ON OI.sku_id = P.sku_id;
*/

/*
 * 问题25: [教育场景] 课程学习深度漏斗 (基于 sql学习 库)
 * 场景: 统计 全校学生 -> 选修[西方经济学] -> 参加考试 -> 获得优秀(>85分) 的转化路径。
 * 关键语法: 多层 CASE WHEN 嵌套统计。
 */
SELECT
    '西方经济学' AS 课程名称,
    -- 第1层: 全校学生基数
    (SELECT COUNT(*) FROM Student) AS 全校学生数,
    
    -- 第2层: 选课学生数 (JOIN Schedule)
    COUNT(DISTINCT G.学号) AS 选课人数,
    
    -- 第3层: 参试人数 (成绩不为空)
    COUNT(CASE WHEN G.成绩 IS NOT NULL THEN 1 END) AS 参试人数,
    
    -- 第4层: 优秀人数 (>85)
    COUNT(CASE WHEN G.成绩 > 85 THEN 1 END) AS 优秀人数,
    
    -- 核心转化率指标
    CONCAT(ROUND(COUNT(DISTINCT G.学号) / (SELECT COUNT(*) FROM Student) * 100, 1), '%') AS 选课渗透率,
    CONCAT(ROUND(COUNT(CASE WHEN G.成绩 > 85 THEN 1 END) / COUNT(CASE WHEN G.成绩 IS NOT NULL THEN 1 END) * 100, 1), '%') AS 优生率
FROM Grade AS G
JOIN Schedule AS Sch ON G.课程ID = Sch.课程ID
JOIN Course AS C ON Sch.课程编号 = C.课程编号
WHERE C.课程名称 = '西方经济学';
