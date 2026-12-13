# 第四篇　用 SQL 回答业务问题

<a id="part-02"></a>

客服要打几通回访电话，财务要核几笔入账，网页要显示几张订单卡片？这里始终用同一批订单回答。表没有换，结果的一行却会从一位客户变成一笔尝试，或变成一张订单上的一种商品。每次动手前，先写下一行该代表什么。

在课程库的 SQL 编辑器执行 `SET TIME ZONE 'Asia/Shanghai';`。起点是第 22 章的三张订单 1001、1002、1003，以及没有下过单的客户周宁。重新开连接也能读到这些记录；若样本已变，可按第 20 章末尾的方法另开练习库。表格中的“空”表示 SQL 的 NULL。项目根目录载入课程环境后，可以用 `psql -X -f labs/02-queries.sql` 重放基础例题，用 `psql -X -f labs/01-10-deep.sql` 跟做进阶实验。

## 本篇章节

- [第 24 章　多表连接与一条订单变成多行的原因](24-customer-orders/README.md)
- [第 25 章　聚合与报表口径](25-report-totals/README.md)
- [第 26 章　子查询、集合与分步查询](26-reconciliation/README.md)
- [第 27 章　窗口函数与时间序列](27-time-series/README.md)
- [第 28 章　列表、详情与稳定翻页](28-pagination/README.md)

---

[全书目录](../../OUTLINE.md) · [回到开始](../../README.md)
