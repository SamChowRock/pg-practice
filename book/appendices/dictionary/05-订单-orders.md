# 订单 · `orders`

<a id="dictionary-5"></a>

一行是一张订单，客户号加结账键唯一。状态与入账时间有一致性检查。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `id` | `bigint` | 否 | 标识序列 | 订单内部主键 |
| `customer_id` | `bigint` | 否 | — | 下单客户的外键 |
| `checkout_key` | `text` | 否 | — | 客户端为一次结账生成的幂等键 |
| `request_hash` | `text` | 否 | — | 对规范化的 SKU 与数量计算的请求摘要，用于识别同键改内容 |
| `status` | `text` | 否 | 'pending_payment'::text | pending_payment、paid 或 cancelled |
| `total_cents` | `bigint` | 否 | 0 | 成交明细合计，人民币分 |
| `created_at` | `timestamptz` | 否 | now() | 创建订单的时间点，参与游标排序 |
| `paid_at` | `timestamptz` | 是 | — | 本地确认入账时间，仅已付订单有值 |

**按一次结账还原订单身份。** 客户端提供结账键，服务端计算规范化购买内容的摘要，数据库分配订单号。找到一单后，可以把这三者连同本地付款状态一起核对。种子是导入的数据，脚本给摘要列放了显式的导入标记，观察服务生成的真实摘要应使用自己通过接口创建的订单。

```sql
SELECT id, checkout_key, request_hash, status, paid_at IS NOT NULL AS has_paid_at
FROM orders WHERE customer_id=1 AND checkout_key IN ('seed-1','seed-2')
ORDER BY id;
```

种子 1001 的摘要显示 import-1，状态是已付，付款时间有值。1002 的摘要为 import-2，状态为待付款，付款时间为空。两笔都已有创建时间和订单总额，所以只看这两列无法判断钱是否入账。人工定位结账键时要同时带客户号，唯一约束允许不同客户分别使用同一段键值。

---

[上一节　库存余额 · `inventory`](04-库存余额-inventory.md) · [交易系统数据字典](README.md) · [下一节　成交明细 · `order_items`](06-成交明细-order_items.md)
