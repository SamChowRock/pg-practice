# 每位客户最近一单，LIMIT 应该替谁数

<a id="lesson-06-s3"></a>

回访名单要保留林舟（1）、陈禾（2）、周宁（3）。在这四张局部样本单中，林舟有 41、43、44，陈禾有 42，周宁还没下单。先看一种确实会返回三位客户的写法。格子里有空值时，能据此说那个人没有下过单吗？

```sql
WITH sample_orders(id, customer_id, created_at) AS (
    VALUES (41, 1, TIMESTAMPTZ '2026-03-01 09:00+08'),
           (42, 2, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (43, 1, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (44, 1, TIMESTAMPTZ '2026-03-02 10:00+08')
)
SELECT c.id AS customer_id, latest.id AS order_id
FROM public.customers AS c
LEFT JOIN (
    SELECT id, customer_id FROM sample_orders
    ORDER BY created_at DESC, id DESC
    LIMIT 1
) AS latest ON latest.customer_id = c.id
WHERE c.id IN (1, 2, 3)
ORDER BY c.id;
```

输出是 `(1, 44)`、`(2, NULL)`、`(3, NULL)`。括号里看不到当前是哪位客户，先在四张单里挑出全站第一名 44。右边从始至终只有这一行。陈禾的 42 在与客户配对之前已经失去了入选资格。

`LATERAL` 使右边的子查询可以引用左边已经出现的列。这里把左行的 `c.id` 代入右边的 `WHERE`，让内层只排这一位客户的订单。先想象把 1、2、3 三个值依次代入，再读结果。

```sql
WITH sample_orders(id, customer_id, created_at) AS (
    VALUES (41, 1, TIMESTAMPTZ '2026-03-01 09:00+08'),
           (42, 2, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (43, 1, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (44, 1, TIMESTAMPTZ '2026-03-02 10:00+08')
)
SELECT c.id AS customer_id, latest.id AS order_id
FROM public.customers AS c
LEFT JOIN LATERAL (
    SELECT o.id, o.created_at
    FROM sample_orders AS o
    WHERE o.customer_id = c.id
    ORDER BY o.created_at DESC, o.id DESC
    LIMIT 1
) AS latest ON true
WHERE c.id IN (1, 2, 3)
ORDER BY c.id, latest.created_at DESC, latest.id DESC;
```

| 左行给出的客户号 | 内层按约定排好的单号 | 最终的 order_id |
| ---: | --- | ---: |
| 1 | 44、43、41 | 44 |
| 2 | 42 | 42 |
| 3 | 零行 | NULL |

`ON true` 表示接纳内层选出的每一行。用哪位客户、哪些订单竞争这一个名额，都已写在内层。`LEFT JOIN` 还会在内层给出零行时保留周宁。若删掉 `WHERE o.customer_id = c.id` 而仍用 `ON true`，三个人旁边都会出现 44。这个改动能看出 `LATERAL` 给了内层引用左列的能力，具体关联到谁仍由查询写出。[PostgreSQL 18 的 LATERAL 子查询](https://www.postgresql.org/docs/18/queries-table-expressions.html#QUERIES-LATERAL)

把内层的 `LIMIT 1` 改成 `LIMIT 2`，最终得到 `(1, 44)`、`(1, 43)`、`(2, 42)`、`(3, NULL)`。客户 1 的两张单同一时刻创建，约定用唯一的订单号打破平局，才知道应先展示 44。若只求每位客户的最大创建时间再按时间接回订单，林舟在这个时刻会配到两张。要取“最近一张已付单”，付款条件也得在这位客户的候选单中先起作用，然后再排序取第一张。

---

[上一节　把每张订单交付为一行，明细装进 JSON 数组](02-把每张订单交付为一行-明细装进-JSON-数组.md) · [第 09 章　后端列表、逐组取最新与历史匹配](README.md) · [下一节　用同一条查询接受一批客户号](04-用同一条查询接受一批客户号.md)
