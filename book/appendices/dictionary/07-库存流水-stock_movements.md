# 库存流水 · `stock_movements`

<a id="dictionary-7"></a>

每行是一笔库存变动。有关联订单的流水按订单、规格和原因唯一。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `id` | `bigint` | 否 | 标识序列 | 流水主键 |
| `sku_id` | `bigint` | 否 | — | 库存变动的规格外键 |
| `order_id` | `bigint` | 是 | — | 下单占用与取消释放所属的订单，与 sku_id 一起引用对应明细 |
| `delta` | `integer` | 否 | — | 带符号的库存增减件数 |
| `reason` | `text` | 否 | — | opening 期初、restock 补货、reserve 占用、release 释放 |
| `created_at` | `timestamptz` | 否 | now() | 变动记录时间，按时间和 ID 重放 |

**追踪一次取消是否真的归还了库存。** 下单与取消各自在修改余额的事务中留下带符号的流水。单独观察今天的余额会混入别的买家，先用订单号缩小到本单，再按规格、发生时间和流水号阅读。时间相同也仍有明确的展示顺序。

```sql
SELECT sku_id, reason, delta
FROM stock_movements WHERE order_id=1003
ORDER BY sku_id, created_at, id;
```

订单 1003 的规格 102 先有占用 −1，再有释放 +1，这单对该规格的净占用归零。同时看到两种原因及对应件数，才能确认这次取消归还了一件。若查询只给出合计零，也可能是从未占用过。查某规格的完整库存历史时要去掉订单号筛选，期初和补货本来就没有所属订单。[流水来源和符号约束](../../../sql/01-schema.sql)

---

[上一节　成交明细 · `order_items`](06-成交明细-order_items.md) · [交易系统数据字典](README.md) · [下一节　支付尝试 · `payment_attempts`](08-支付尝试-payment_attempts.md)
