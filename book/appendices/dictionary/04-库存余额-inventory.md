# 库存余额 · `inventory`

<a id="dictionary-4"></a>

启售的规格有一行余额，SKU 主键也指向规格表。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `sku_id` | `bigint` | 否 | — | 规格主键兼外键 |
| `available_qty` | `integer` | 否 | — | 可继续售出的件数，非负 |

**核对能否一次购买两件。** 初始余额由种子建立。下单事务占用库存，待付款订单取消时释放，确认付款沿用此前的占用。可售量因而能反映待付款订单已经占去的件数，不能用“历史上卖出且付清了多少”简单反推。

```sql
SELECT sku_id, available_qty, available_qty >= 2 AS enough_for_two
FROM inventory WHERE sku_id IN (101,103) ORDER BY sku_id;
```

初始时 101 有 7 件，条件成立。103 有 1 件，即使它还有可售余额，也满足不了两件的请求。若某个规格完全没有返回，先回规格表检查它是否存在，再看库存是否已经建账。查询结果只反映读取时刻，结账会在实际更新库存时再次检查数量。[库存写入路径](../../../app/orders.js)

---

[上一节　可售规格 · `skus`](03-可售规格-skus.md) · [交易系统数据字典](README.md) · [下一节　订单 · `orders`](05-订单-orders.md)
