# 商品 · `products`

<a id="dictionary-2"></a>

一行是一种商品，规格另存在 skus。

| 字段 | PostgreSQL 类型 | 可空 | 默认值 | 含义 |
| --- | --- | --- | --- | --- |
| `id` | `bigint` | 否 | 标识序列 | 商品主键 |
| `name` | `text` | 否 | — | 当前商品名称 |

**从货架名称追到可买规格。** 样本目录由种子脚本录入，商品保存当前名称，售价和可售数量分别属于规格和库存。展示“咖啡豆”只说明找到了商品，将购买按钮绑定到这个商品号会缺少实际要占用的规格。先找出这一商品旗下的规格编码。

```sql
SELECT p.id AS product_id, p.name, s.id AS sku_id, s.sku_code
FROM products p LEFT JOIN skus s ON s.product_id=p.id
WHERE p.id=10 ORDER BY s.id;
```

初始得到商品 10“咖啡豆”、规格 101、编码 BEAN-250。若日后增加另一种包装，同一个商品号会出现两次，各行有自己的可售规格。使用左连接时，一个尚未建立规格的商品仍能显示名称，右侧规格号为空，这和商品本身不存在可以从结果行数区分。

---

[上一节　客户 · `customers`](01-客户-customers.md) · [交易系统数据字典](README.md) · [下一节　可售规格 · `skus`](03-可售规格-skus.md)
