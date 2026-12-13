# 成交明细 · `order_items`

<a id="dictionary-6"></a>

订单号与规格号构成复合主键。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `order_id` | `bigint` | 否 | — | 订单外键、复合主键的第一列 |
| `sku_id` | `bigint` | 否 | — | 所购规格外键、复合主键的第二列 |
| `quantity` | `integer` | 否 | — | 这一规格本单成交的正整数件数 |
| `unit_price_cents` | `bigint` | 否 | — | 成交时的一件单价，人民币分 |

**查发票上的行金额如何得到。** 下单函数先把同一规格的购买数量合并，然后为每种规格保存一个单价和一个数量。报价单位是每件，若直接把价格列相加，买两件的那一行会少算一件。核对时可以保留全部行，再用高精度数值求各行金额。

```sql
SELECT sku_id, quantity, unit_price_cents,
       quantity * unit_price_cents::numeric AS line_cents
FROM order_items WHERE order_id=1001 ORDER BY sku_id;
```

规格 101 为 2 件乘 3000 分，行金额 6000 分。规格 102 为 1 件乘 4000 分，行金额 4000 分。这两行相加才能与头部的 10000 分比较。若调价后重新打印历史明细，取这里的成交单价便能复现原价。若要回答“这一行现在能按什么价格再买”，才需要查当前规格价。

---

[上一节　订单 · `orders`](05-订单-orders.md) · [交易系统数据字典](README.md) · [下一节　库存流水 · `stock_movements`](07-库存流水-stock_movements.md)
