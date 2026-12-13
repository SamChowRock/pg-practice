# LAG 看上一笔，SUM 重建每次变动后的余额

<a id="lesson-10-s5"></a><a id="chapter-06-s5"></a>

回到仓库，把每种规格的流水按发生时间排列。同一时刻有多笔时，本例约定按流水主键 `id` 决定先后。仓管要两列，一列是上一笔的增减量，用来和本次对照，另一列是从期初到这一笔为止的余额。可以共用顺序，让累计的那一列另加逐行框架。

```sql
SELECT sku_id, reason, order_id, delta,
       lag(delta) OVER history AS previous_change,
       sum(delta) OVER (history ROWS UNBOUNDED PRECEDING) AS balance_after
FROM public.stock_movements
WHERE sku_id IN (101, 102)
WINDOW history AS (PARTITION BY sku_id ORDER BY created_at, id)
ORDER BY sku_id, created_at, id;
```

规格 101 的 `(本次, 上一笔, 余额)` 依次为 `(10, NULL, 10)`、`(-2, 10, 8)`、`(-1, -2, 7)`。刚进入 102 时，上一笔重新为空，四条流水的余额依次是 5、4、3、4。`LAG(delta)` 取分区内排在当前行前一行的值，第一行没有上一行，默认返回空。即使前后两笔相隔三天，它找的也仍是上一条已记录的流水。框架限制这里 `SUM` 看哪些行，`LAG` 则按分区里的行位置寻找前值。[PostgreSQL 18 窗口函数定义](https://www.postgresql.org/docs/18/functions-window.html)

仓管只想打印三月的流水。试把上面查询的 `WHERE` 换成 `WHERE sku_id = 101 AND created_at >= TIMESTAMPTZ '2026-03-01 00:00+08' AND created_at < TIMESTAMPTZ '2026-04-01 00:00+08'`。期初的 10 件记在二月，窗口只看得到三月的两笔负数，累计列会出现 -2、-3。这能回答“三月以来累计变动多少”，但仓管需要看到的余额分别是 8、7。以下保留期初参与计算，等余额已经产生再筛要打印的日期。

```sql
WITH ledger AS (
    SELECT id, order_id, created_at, delta,
           sum(delta) OVER (PARTITION BY sku_id ORDER BY created_at, id
                            ROWS UNBOUNDED PRECEDING) AS balance_after
    FROM public.stock_movements
    WHERE sku_id = 101
)
SELECT order_id, delta, balance_after
FROM ledger
WHERE created_at >= TIMESTAMPTZ '2026-03-01 00:00+08'
  AND created_at < TIMESTAMPTZ '2026-04-01 00:00+08'
ORDER BY created_at, id;
```

输出 `(1001, -2, 8)`、`(1002, -1, 7)`。内层限定 `sku_id = 101` 可以保留，它一次选中整个规格分区，该规格的期初和每笔变动都还在。日期条件若与它挤在同一层，就只会选出分区中的一段。要判断筛选放哪里，可先问“这条被隐藏的记录是否仍应影响后来一行的计算”。

---

[上一节　同价的两张小票为什么一步跳到 600 分](04-同价的两张小票为什么一步跳到-600-分.md) · [第 07 章　窗口函数，给每行加上名次、前值与累计数](README.md) · [下一节　练习一　找出每种规格最高下单价对应的所有明细](06-练习一-找出每种规格最高下单价对应的所有明细.md)
