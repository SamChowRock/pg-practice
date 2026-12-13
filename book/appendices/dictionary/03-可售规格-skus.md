# 可售规格 · `skus`

<a id="dictionary-3"></a>

一行是一种能定价、下单和盘点的规格。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `id` | `bigint` | 否 | 标识序列 | 规格主键 |
| `product_id` | `bigint` | 否 | — | 指向商品的外键 |
| `sku_code` | `text` | 否 | — | 业务系统使用的唯一规格编码 |
| `current_price_cents` | `bigint` | 否 | — | 当前单价，人民币分，非负 |

**回答“同一规格为什么有两种成交价”。** 目录给出下单时可复制的当前价格。下单函数用规格主键读取这一列并写入成交明细，调目录价不会替客户重算历史订单。运营给出的是业务编码时，可以先在规格表定位，再看实际售出过哪些单价。

```sql
SELECT s.sku_code, s.current_price_cents, i.order_id, i.unit_price_cents
FROM skus s LEFT JOIN order_items i ON i.sku_id=s.id
WHERE s.sku_code='BEAN-250' ORDER BY i.order_id;
```

种子中两行的目录价都是 3500 分，订单 1001 的成交价是 3000 分，订单 1002 的成交价是 3500 分。这个结果能说明两笔保存的价格不同。要证明差异来自哪次调价或促销，还需要当时的定价记录，本例的规格表只保留当前值。[下单时复制价格](../../../app/orders.js)

---

[上一节　商品 · `products`](02-商品-products.md) · [交易系统数据字典](README.md) · [下一节　库存余额 · `inventory`](04-库存余额-inventory.md)
