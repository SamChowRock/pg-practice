# 第一篇　SQL 语句详解

<a id="sql-statements"></a>

收据上有两件商品，每件 3075 分。先算出这一行的小计。整张订单连上三次支付尝试，小计还会加对吗？这一篇先查明细、学会分组，再做跨表对账，最后处理一批可撤销的写入。每章都可以在课程库单独起步。

## 先查一行，再配对两张表

- [第 01 章　SELECT 从一个算式写到一份收据明细](01-select/README.md)
- [第 02 章　WHERE 筛选记录，ORDER BY 和 LIMIT 选出前几行](02-filter-sort/README.md)
- [第 03 章　JOIN 怎样配对，从键到结果行](03-joins/README.md)
- [第 04 章　外连接与存在性，留下谁、排除谁](04-join-outer/README.md)

## 分组、分步查询与窗口

- [第 05 章　GROUP BY 与聚合函数，给仓库写一张盘点表](05-aggregate/README.md)
- [第 06 章　子查询、WITH 与集合运算，把一个问题拆成几次查询](06-subqueries/README.md)
- [第 07 章　窗口函数，给每行加上名次、前值与累计数](07-windows/README.md)

## 用连接做对账、列表与计划分析

- [第 08 章　多张明细表怎样连出可信的金额](08-join-grain/README.md)
- [第 09 章　后端列表、逐组取最新与历史匹配](09-join-queries/README.md)
- [第 10 章　读 JOIN 执行计划，解释数据库怎样找到配对](10-join-plans/README.md)

## 建表与可撤销的写入

- [第 11 章　CREATE TABLE 与 ALTER TABLE 为门店价签定规则](11-ddl/README.md)
- [第 12 章　INSERT 登记收货，处理重复输入](12-insert/README.md)
- [第 13 章　UPDATE 与 DELETE 修改货位和配货单](13-mutations/README.md)

只想连读 JOIN 时，按[第 03 章](03-joins/README.md) → [第 04 章](04-join-outer/README.md) → [第 08 章](08-join-grain/README.md) → [第 09 章](09-join-queries/README.md) → [第 10 章](10-join-plans/README.md)阅读。对账时会用到分组、命名中间结果和为余数分配次序。第一次接触这些写法时，先按本篇目录顺读。

---

[全书目录](../../OUTLINE.md) · [回到开始](../../README.md)
