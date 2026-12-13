# 支付通知 · `payment_events`

<a id="dictionary-9"></a>

第 39 章引入。渠道及事件号是复合主键。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `provider` | `text` | 否 | — | 渠道标识，复合主键第一列 |
| `event_id` | `text` | 否 | — | 通知事件号，复合主键第二列 |
| `order_id` | `bigint` | 否 | — | 通知关联的订单外键 |
| `provider_ref` | `text` | 否 | — | 通知声称的渠道交易号 |
| `provider_status` | `text` | 否 | — | 本次通知报告的渠道状态 |
| `amount_cents` | `bigint` | 否 | — | 本次通知声称的金额，人民币分 |
| `received_at` | `timestamptz` | 否 | now() | 本地收到通知的时刻 |

**数清同一笔钱涉及多少份不同通知。** HTTP 回调带来事件号和交易号。支付处理函数按渠道和事件号登记，一份内容一致的通知重放时沿用已存记录。查事件表能复核各个身份不同的通知曾报告过什么，本机收到多少次 HTTP 请求还应看接口日志。

```sql
SELECT provider, provider_ref, count(*) AS distinct_events,
       count(DISTINCT provider_status) AS reported_states
FROM payment_events GROUP BY provider, provider_ref ORDER BY provider, provider_ref;
```

初始为空，因为订单 1001 的三笔尝试由种子直接导入。完成第 39 章的五次模拟投递后，交易 ch21-t1 有三条不同事件、两种状态，ch21-t2 有一条事件、一种状态。晚到的失败可以与较早的成功都留在事件表，最后一次收到的状态不能直接覆盖交易表里已经确认的成功。

---

[上一节　支付尝试 · `payment_attempts`](08-支付尝试-payment_attempts.md) · [交易系统数据字典](README.md) · [下一节　事务发件箱 · `outbox_events`](10-事务发件箱-outbox_events.md)
