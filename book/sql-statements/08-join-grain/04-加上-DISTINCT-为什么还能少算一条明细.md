# 加上 DISTINCT，为什么还能少算一条明细

<a id="lesson-05-s4"></a>

有人试着把商品额改成 `SUM(DISTINCT 行小计)`。在 1001 的六行里只留下不同的数值 6000、4000，与手算一致。假设试算收据里新增了 SKU 103 的杯子，小计也是 4000 分。三个不同规格应该合计 14000 分。再算一遍，还能得到正确结果吗？

`VALUES` 在语句里列出小表的各行。`WITH` 给这份输入起名为 `trial_items`，括号里依次指定列名，名字只在这条语句有效。下面沿用 1001 的三次尝试，**故意保留错误的连接和金额去重**，只测试算法对同额明细的反应。

```sql
WITH trial_items(order_id, sku_id, line_cents) AS (
    VALUES (1001, 101, 6000), (1001, 102, 4000), (1001, 103, 4000)
)
SELECT COUNT(*) AS pairs, SUM(i.line_cents) AS plain_sum,
       SUM(DISTINCT i.line_cents) AS distinct_sum,
       COUNT(DISTINCT p.id) AS distinct_attempts
FROM trial_items AS i
JOIN public.payment_attempts AS p ON p.order_id = i.order_id;
```

结果为 `9 | 42000 | 10000 | 3`。原样相加会多算，按金额去重又吞掉了第三个规格的 4000 分。`COUNT(DISTINCT p.id)` 却确实回答了“有几个不同的尝试”，因为编号能标识一次尝试。金额相等只说明两个小计值相同。换成一张每个小计都恰好不同的收据，金额去重就会再次显得正确。[PostgreSQL 18 聚合表达式与 DISTINCT](https://www.postgresql.org/docs/18/sql-expressions.html#SYNTAX-AGGREGATES)

---

[上一节　在网格里找出哪一步放大了行数](03-在网格里找出哪一步放大了行数.md) · [第 08 章　多张明细表怎样连出可信的金额](README.md) · [下一节　先分别按订单汇总，再连接两份结果](05-先分别按订单汇总-再连接两份结果.md)
