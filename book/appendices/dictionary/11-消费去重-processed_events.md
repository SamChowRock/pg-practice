# 消费去重 · `processed_events`

<a id="dictionary-11"></a>

每个消费者独立去重，消费者和发件箱事件号构成复合主键。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `consumer` | `text` | 否 | — | 消费者名称 |
| `event_id` | `bigint` | 否 | — | 发件箱事件号外键 |
| `processed_at` | `timestamptz` | 否 | now() | 该消费者处理事件的时刻 |

**判断某个消费者有没有处理记录。** 默认消费者名叫 inbox，它在写收件内容的同一事务里占据去重键。键里的数字来自本地发件箱，而渠道给原始支付通知的事件号是文本。要查消费者进度，可先按订单找到发件箱，再从这个稳定编号向下查。

```sql
SELECT e.id AS outbox_id, p.consumer, p.processed_at
FROM outbox_events e JOIN orders o ON o.id=e.order_id
LEFT JOIN processed_events p ON p.event_id=e.id
WHERE o.customer_id=1 AND o.checkout_key='book-17-a'
ORDER BY e.id, p.consumer;
```

新库没有事件，结果零行。完成付款但还未投递时，结果有一行，发件箱号已知，消费者为空。正常投递后同一行能读出 inbox 和处理时刻。如果另一个明确名为 audit 的消费者也处理同一事件，结果会多一行，这两个处理标记属于不同的消费方。[消费者登记处理标记](../../../app/worker.js)

---

[上一节　事务发件箱 · `outbox_events`](10-事务发件箱-outbox_events.md) · [交易系统数据字典](README.md) · [下一节　本地收件箱 · `delivery_receipts`](12-本地收件箱-delivery_receipts.md)
