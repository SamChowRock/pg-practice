# 把每张订单交付为一行，明细装进 JSON 数组

<a id="lesson-06-s2"></a>

## 没有商品的卡片该返回什么

订单 44 有单号、没有明细，列表组件应收到 `items: []`。后端按 `order_id` 组装时，可以给每个订单先建空数组，只在明细有值时追加。如果改由数据库组装，左连接会为 44 保留一行，右侧各列为空。把这行直接收进数组，前端看到的 `items.length` 会是多少？PostgreSQL 可以用 `jsonb` 表示 JSON 值。下面先只查订单 44，用四列比较怎样才能给它一个空数组。

```sql
WITH orders(id) AS (VALUES (44)),
     items(order_id, sku_id) AS (VALUES (43, 101))
SELECT jsonb_agg(i.sku_id) AS raw_skus,
       jsonb_agg(jsonb_build_object('sku_id', i.sku_id)) AS raw_objects,
       jsonb_agg(i.sku_id) FILTER (WHERE i.order_id IS NOT NULL) AS filtered,
       COALESCE(jsonb_agg(i.sku_id) FILTER (WHERE i.order_id IS NOT NULL),
                '[]'::jsonb) AS as_array
FROM orders AS o
LEFT JOIN items AS i ON i.order_id = o.id
GROUP BY o.id;
```

| raw_skus | raw_objects | filtered | as_array |
| --- | --- | --- | --- |
| `[null]` | `[{"sku_id": null}]` | SQL `NULL` | `[]` |

![iTerm2 中同一张空订单分别得到含空元素的数组、含空字段的对象数组、SQL 空值和空数组](../../../assets/screenshots/join-empty-array.png)

订单 44 分到一组，里面只有一行。`jsonb_agg` 把每个输入值收进一个 JSON 数组，第一格收到了一个空值，数组长度为 1。`jsonb_build_object` 按“键、值”成对造对象，第二格甚至造出了一件货号为空的假商品。

`FILTER` 只让带真实明细键的行参加这个聚合。在课程表里，`order_items.order_id` 是主键的一部分，真实明细一定有值。补空行被挡住后，聚合的输入是零行，第三格为 SQL 的空值。`COALESCE` 取第一个非空参数，`'[]'::jsonb` 把文字转成一个空 JSON 数组。只加 `COALESCE` 会保留已成形的 `[null]`。若在 `GROUP BY` 前加上 `WHERE i.order_id IS NOT NULL`，输入里连 44 这一组也没有了，整张表变成零行。[PostgreSQL 18 聚合函数](https://www.postgresql.org/docs/18/functions-aggregate.html) · [JSON 构造函数](https://www.postgresql.org/docs/18/functions-json.html#FUNCTIONS-JSON-CREATION-TABLE)

## 一张订单占一行，下一页从哪里接

回到订单页，用 `GROUP BY` 将同一张订单展开的行收在一起。在聚合函数里写 `ORDER BY i.sku_id`，规定**同一数组内**商品的次序。外层仍照下单时间和单号排两张卡片。

```sql
WITH sample_orders(id, customer_id, created_at) AS (
    VALUES (41, 1, TIMESTAMPTZ '2026-03-01 09:00+08'),
           (42, 2, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (43, 1, TIMESTAMPTZ '2026-03-02 10:00+08'),
           (44, 1, TIMESTAMPTZ '2026-03-02 10:00+08')
), sample_items(order_id, sku_id, quantity) AS (
    VALUES (41, 101, 1), (42, 103, 2), (42, 102, 1), (43, 102, 1), (43, 101, 2)
), page AS (
    SELECT id, created_at FROM sample_orders
    ORDER BY created_at DESC, id DESC
    LIMIT 2
)
SELECT p.id::text AS order_id, p.created_at,
       COALESCE(
           jsonb_agg(jsonb_build_object('sku_id', i.sku_id::text, 'quantity', i.quantity)
                     ORDER BY i.sku_id) FILTER (WHERE i.order_id IS NOT NULL),
           '[]'::jsonb
       ) AS items
FROM page AS p
LEFT JOIN sample_items AS i ON i.order_id = p.id
GROUP BY p.id, p.created_at
ORDER BY p.created_at DESC, p.id DESC;
```

| order_id | created_at（上海时间） | items |
| --- | --- | --- |
| 44 | 2026-03-02 10:00:00+08 | `[]` |
| 43 | 2026-03-02 10:00:00+08 | `[{"sku_id":"101","quantity":2},{"sku_id":"102","quantity":1}]` |

卡片只展示商品，服务还得知道下一页从哪里开始。把最后交付的 43 号单连同创建时间一起留下来，这对值就标记了本次读到的位置，称为**游标**。三张订单都在十点创建，只带时间会失去它们之间的先后。下一页怎么用这对值，留给[仓库的翻页练习](07-练习一-同一时刻还有下一张单-把第二页交给仓库.md)。

核对数组先后及对象里的值，JSON 对象的键可以按不同次序显示。真实课程库的订单号、规格号是 `bigint`。这里用 `::text` 把标识符交成字符串，大编号也能原样送到 JavaScript。排序用数值列，件数仍是数字。若产品约定“此列表没有加载明细”，可以省去明细字段和这次连接。`[]` 在上表明确表示查过且有零条，前端据此可以显示“暂无明细”。

## 页面要发多少次查询

一页若有 20 张单，应用先查一次订单、再按单号逐张查商品，会发出 21 次业务查询，这就是 N+1。前面两种连接写法各只需一次业务查询。扁平结果便于应用按键组装，同一订单的头部字段会随商品重复传输。JSON 聚合在数据库里完成排序和组装，给应用的就是每单一个数组。

课程的 Node 服务先取一页订单头，再用这一页的所有单号批量查一次明细。一页 20 张单也是两次业务查询。它把两次查询放进同一笔只读、可重复读的事务，两次看到同一份数据快照。若别人恰好在两次读取之间补登明细，这一页仍按第一次读取时的版本组装。比较实现时，可以用 44 核对空数组、用 43 核对两条商品，再比较同一页实际传输的行数和数据量。[订单读取实现](../../../app/orders.js) · [Node.js 接口中的批量查询](../../node/README.md)

---

[上一节　页长为二，第二张单的滤纸去哪了](01-页长为二-第二张单的滤纸去哪了.md) · [第 09 章　后端列表、逐组取最新与历史匹配](README.md) · [下一节　每位客户最近一单，LIMIT 应该替谁数](03-每位客户最近一单-LIMIT-应该替谁数.md)
