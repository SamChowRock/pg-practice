# 支付尝试 · `payment_attempts`

<a id="dictionary-8"></a>

渠道与渠道交易号组合唯一。部分唯一索引限制每张订单最多一笔本地入账。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `id` | `bigint` | 否 | 标识序列 | 本地支付尝试主键 |
| `order_id` | `bigint` | 否 | — | 订单外键 |
| `provider` | `text` | 否 | — | 渠道标识，课程使用本地模拟器 |
| `provider_ref` | `text` | 否 | — | 同一渠道内的交易号，不同于通知事件号 |
| `provider_status` | `text` | 否 | — | 渠道报告的 pending、failed 或 succeeded |
| `amount_cents` | `bigint` | 否 | — | 渠道这笔交易的金额，人民币分 |
| `applied_at` | `timestamptz` | 是 | — | 本地接受该笔入账的时刻，空表示尚未入本单 |

**复核一张单到底收了多少钱。** 交易号和渠道状态来自模拟支付渠道，本地支付处理函数负责在满足订单状态与金额规则后设置入账时间。失败尝试也能带有完整金额，把所有尝试金额相加会把没有收到的钱算进去。可以同时看尝试笔数、报告成功的笔数和本地入账合计。

```sql
SELECT count(*) AS attempts,
       count(*) FILTER (WHERE provider_status='succeeded') AS succeeded,
       coalesce(sum(amount_cents) FILTER (WHERE applied_at IS NOT NULL),0) AS applied_cents
FROM payment_attempts WHERE order_id=1001;
```

种子返回 3、1、10000。两次失败各对应一笔尝试，只有第三笔进入这张订单。把订单号换成未发生支付的 1002，聚合仍返回一行，三列全为零。若未来出现两笔报告成功而只有一笔入账，要按各自的渠道交易号向渠道核实第二笔资金的处置。[支付处理实现](../../../app/orders.js)

---

[上一节　库存流水 · `stock_movements`](07-库存流水-stock_movements.md) · [交易系统数据字典](README.md) · [下一节　支付通知 · `payment_events`](09-支付通知-payment_events.md)
