# 用 WITH 检查“已付最低价”从哪来

<a id="lesson-09-s5"></a><a id="chapter-05-s5"></a>

采购要在每个目录规格旁边填上已付款的件数和最低成交价。103 号杯子还没人买，目录也要留它一行。先圈出所有已付的明细，再让相同规格合到一起，最后勾回完整目录。前面曾用 `WITH` 给两份 `VALUES` 清单命名，这次同一写法也能给一段 `SELECT` 的结果取名。第二段可以直接读第一段的结果，末段再把结果接回目录。

```sql
WITH paid_lines AS (
    SELECT i.order_id, i.sku_id, i.quantity, i.unit_price_cents
    FROM public.order_items AS i
    JOIN public.orders AS o ON o.id = i.order_id
    WHERE o.status = 'paid'
), paid_by_sku AS (
    SELECT sku_id, sum(quantity) AS paid_units, min(unit_price_cents) AS low_cents
    FROM paid_lines
    GROUP BY sku_id
)
SELECT s.id AS sku_id, s.current_price_cents, coalesce(p.paid_units, 0) AS paid_units,
       p.low_cents, s.current_price_cents - p.low_cents AS gap_cents
FROM public.skus AS s
LEFT JOIN paid_by_sku AS p ON p.sku_id = s.id
ORDER BY s.id;
```

| sku_id | current_price_cents | paid_units | low_cents | gap_cents |
| ---: | ---: | ---: | ---: | ---: |
| 101 | 3500 | 2 | 3000 | 500 |
| 102 | 4000 | 1 | 4000 | 0 |
| 103 | 2500 | 0 | NULL | NULL |

在 DBeaver 把包含整个 `WITH` 的语句复制一份。保留两个名字的定义，将最后从 `SELECT s.id` 到分号的部分替换成 `SELECT * FROM paid_lines ORDER BY order_id, sku_id;`，应该只出现 1001 的两条明细，件数是 2 和 1。再换为 `SELECT * FROM paid_by_sku ORDER BY sku_id;`，两行的键此时变为 101、102，每个规格至多一行。最后恢复原来的末段，从目录出发补回第三种规格。若某一步多出一行，可以就在那一步核对连接键和状态条件。

由 `WITH` 定义的这类命名查询叫**公用表表达式**（CTE）。名字只在这条语句内有效。选中末段单独执行时，数据库找不到只在前面定义的 `paid_by_sku`。这些步骤给人提供阅读和验证的顺序，优化器仍可能把符合条件的 CTE 合并进主查询计划。[PostgreSQL 18 的 WITH 查询](https://www.postgresql.org/docs/18/queries-with.html)

---

[上一节　NOT IN 遇到一个空单号，为什么漏掉两张订单](04-NOT-IN-遇到一个空单号-为什么漏掉两张订单.md) · [第 06 章　子查询、WITH 与集合运算，把一个问题拆成几次查询](README.md) · [下一节　两份拣货清单，差了哪种货、几件货](06-两份拣货清单-差了哪种货-几件货.md)
