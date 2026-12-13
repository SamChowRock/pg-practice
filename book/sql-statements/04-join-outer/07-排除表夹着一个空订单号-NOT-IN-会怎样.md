# 排除表夹着一个空订单号，NOT IN 会怎样

<a id="lesson-04-s7"></a>

渠道发来一份异常清单，已确认的是 1001，另一条记录的订单号待补。客服想找“没有匹配到已知异常记录”的订单。把 `NOT IN` 和 `NOT EXISTS` 的答案先写到两列，留在眼前逐行看。

```sql
WITH blocked(order_id) AS (VALUES (1001), (NULL::integer))
SELECT o.id,
       o.id NOT IN (SELECT b.order_id FROM blocked AS b) AS outside_list,
       NOT EXISTS (SELECT 1 FROM blocked AS b WHERE b.order_id = o.id) AS no_known_hit
FROM public.orders AS o
WHERE o.id IN (1001, 1002, 1003)
ORDER BY o.id;
```

| id | outside_list | no_known_hit |
| ---: | --- | --- |
| 1001 | false | false |
| 1002 | NULL | true |
| 1003 | NULL | true |

对 1002，`NOT IN` 需要“与 1001 不同，并且与另一个编号也不同”。第一项为真，第二项未知，整句为未知。`NOT EXISTS` 只检查是否有一条能让 `b.order_id = 1002` 为真的记录，答案是没有。现在真把排除条件放进 `WHERE`，可以看到成功执行的查询返回零行。

```sql
WITH blocked(order_id) AS (VALUES (1001), (NULL::integer))
SELECT o.id
FROM public.orders AS o
WHERE o.id IN (1001, 1002, 1003)
  AND o.id NOT IN (SELECT b.order_id FROM blocked AS b)
ORDER BY o.id;
```

把末尾的判断换成前一条查询的 `NOT EXISTS (SELECT 1 FROM blocked AS b WHERE b.order_id = o.id)`，就能交出 1002、1003。在这个例子中，外层主键必填。如果业务约定跳过清单上的空号，也可以在 `NOT IN` 的子查询内加 `WHERE b.order_id IS NOT NULL`，此时供排除的只有 1001。若业务要求等渠道补全号码才能放行，应另行处理那条待补记录。[PostgreSQL 18 的 NOT IN](https://www.postgresql.org/docs/18/functions-subquery.html#FUNCTIONS-SUBQUERY-NOTIN)

---

[上一节　只为发生过失败的订单开一个档](06-只为发生过失败的订单开一个档.md) · [第 04 章　外连接与存在性，留下谁、排除谁](README.md) · [下一节　练习　找出漏记的流水与盘点差异](08-练习-找出漏记的流水与盘点差异.md)
