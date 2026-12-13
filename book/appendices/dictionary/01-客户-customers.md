# 客户 · `customers`

<a id="dictionary-1"></a>

一行是一名客户。姓名可以重复。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `id` | `bigint` | 否 | 标识序列 | 客户内部主键 |
| `display_name` | `text` | 否 | — | 用于当前展示的姓名 |

**核对“查不到订单”的客户。** 种子脚本写入三名客户，订单接口用客户主键归属订单。名单里的姓名是展示资料，同名或改名都不能作为合并客户订单的依据。下面从客户一侧发起查询，把“账号存在”和“名下有单”放在同一行观察。

```sql
SELECT c.id, c.display_name,
       EXISTS (SELECT 1 FROM orders o WHERE o.customer_id=c.id) AS has_orders
FROM customers c WHERE c.id IN (2,3) ORDER BY c.id;
```

初始结果中，客户 2 陈禾有一张已取消的订单，所以结果为真。客户 3 周宁的结果为假，仍有一行客户资料。如果完全没有该客户号，查询中连这行资料也不存在。若客服要查“付过款”，应在子查询里增加已付状态的条件，陈禾就会从真变成假。

---

[交易系统数据字典](README.md) · [下一节　商品 · `products`](02-商品-products.md)
