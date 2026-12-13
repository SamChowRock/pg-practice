# 本地收件箱 · `delivery_receipts`

<a id="dictionary-12"></a>

用于检验消费者业务副作用的一行通知。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `id` | `bigint` | 否 | 标识序列 | 收件记录主键 |
| `consumer` | `text` | 否 | — | 消费者名称 |
| `event_id` | `bigint` | 否 | — | 所处理的发件箱事件号外键 |
| `message` | `text` | 否 | — | 模拟通知正文 |

**复核“买家收到了两封相同通知”。** 消费者成功登记处理标记后，才写入一行可见的本地收件记录。排查时按消费者和发件箱事件号归组，同一订单号可能同时出现在不同用途的通知正文里，单按正文相似程度去重会混淆业务效果。

```sql
SELECT consumer, event_id, count(*) AS visible_copies, min(message) AS sample_message
FROM delivery_receipts GROUP BY consumer, event_id ORDER BY consumer, event_id;
```

初始结果为空。第 40 章正常运行一次 worker 后，默认收件箱对应事件通常有一份可见内容，样例正文显示订单号及“已收款 3500 分”。同一消费者、同一事件若出现两份，已经发生可见重复，应沿消费事务查写入。聚合里的最小正文只是提供一条方便认读的样例。该表的主键是收件记录号，去重承诺来自处理标记与收件记录一起提交的写入路径。

---

[上一节　消费去重 · `processed_events`](11-消费去重-processed_events.md) · [交易系统数据字典](README.md) · [返回选读与查表](../README.md)
