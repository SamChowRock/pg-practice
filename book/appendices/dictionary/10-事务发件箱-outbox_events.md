# 事务发件箱 · `outbox_events`

<a id="dictionary-10"></a>

第 40 章引入。订单和事件种类的组合唯一。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `id` | `bigint` | 否 | 标识序列 | 发件箱事件主键，也是消费者去重使用的稳定编号 |
| `order_id` | `bigint` | 否 | — | 关联订单外键 |
| `kind` | `text` | 否 | — | 事件种类，本案例为 order.paid |
| `payload` | `jsonb` | 否 | — | 投递用数据快照，金额和业务 ID 表示为字符串 |
| `created_at` | `timestamptz` | 否 | now() | 事件写入时刻 |
| `lease_token` | `uuid` | 是 | — | 当前认领的 UUID，防止旧工作进程确认新领取 |
| `lease_until` | `timestamptz` | 是 | — | 这次领取的有效期限 |
| `attempts` | `integer` | 否 | 0 | 已领取的次数 |
| `sent_at` | `timestamptz` | 是 | — | 成功确认投递的时刻，空表示尚未确认 |

**核对准备发出的金额与编号。** 本地成功入账的事务写入事件种类和投递内容，后台工作进程接手后只更新领取与确认信息。交付给收件方的是事件中的快照。单独查一个订单的事件，可以确认订单号在 JSON 中使用了什么类型，以及通知当时承诺的分值。

```sql
SELECT e.id, e.kind, jsonb_typeof(e.payload->'order_id') AS id_type,
       e.payload->>'amount_cents' AS message_cents, e.sent_at
FROM outbox_events e JOIN orders o ON o.id=e.order_id
WHERE o.customer_id=1 AND o.checkout_key='book-17-a';
```

新库没有这一行。完成第 35 章下单和第 39 章全额付款后，返回一行 order.paid，订单号类型为 string，金额文本为 3500。此时即使尚未运行投递器也能读到这些值，确认时间应为空。正常投递后确认时间有值，发件箱 ID 和消息内容仍与原事件相同。[付款时写事件](../../../app/orders.js) · [后台确认](../../../app/worker.js)

---

[上一节　支付通知 · `payment_events`](09-支付通知-payment_events.md) · [交易系统数据字典](README.md) · [下一节　消费去重 · `processed_events`](11-消费去重-processed_events.md)
