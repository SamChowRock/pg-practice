# NOT IN 遇到一个空单号，为什么漏掉两张订单

<a id="lesson-09-s4"></a><a id="chapter-05-s4"></a>

仓管想找没有发生过库存返还的订单。库存流水里所有增加可售件数的记录包括三笔期初入库和 1003 的一笔释放。前三笔没有订单号。先把两种否定条件都打印出来，在结果网格里直接观察它们的真假。配套 psql 回显用 `t` 和 `f` 表示真和假，并将空值明确打印为 `NULL`。

```sql
SELECT o.id,
       o.id NOT IN (
           SELECT m.order_id FROM public.stock_movements AS m WHERE m.delta > 0
       ) AS absent_from_list,
       NOT EXISTS (
           SELECT 1 FROM public.stock_movements AS m
           WHERE m.delta > 0 AND m.order_id = o.id
       ) AS no_return
FROM public.orders AS o
ORDER BY o.id;
```

| id | absent_from_list | no_return |
| ---: | --- | --- |
| 1001 | NULL | true |
| 1002 | NULL | true |
| 1003 | false | false |

读 1001 那行。要证明一个数 `NOT IN` 名单，得证明它与名单内每一项都不同。1001 与 1003 不同，可“1001 和空单号是否不同”只能得到未知。把这一列的表达式移到 `WHERE`，过滤器只接纳 `true`，于是本应保留的 1001 和 1002 都会消失。对于 1003，已经有一个明确的相等项，`NOT IN` 直接为假。若右侧子查询保证排除空号，并且候选订单号像这里一样是非空主键，名单写法也能回答这道题。

`NOT EXISTS` 让内层逐项寻找**能与这张订单匹配**的正向流水。空单号与任何真实单号的等式都无法为真，因此前三笔期初记录对每张订单都不构成匹配。在本表的约束下，有单号的正向流水来自释放。将 `no_return` 所用的整个 `NOT EXISTS (...)` 条件放到外层 `WHERE`，会留下 1001、1002。若实际问题要求核查单号缺失的来历，应单独用 `IS NULL` 找这些记录，直接从“谁还没有匹配”的结果推不出缺的是哪个单号。[PostgreSQL 18 子查询表达式](https://www.postgresql.org/docs/18/functions-subquery.html)

---

[上一节　只判断有没有，保留外层原有的行](03-只判断有没有-保留外层原有的行.md) · [第 06 章　子查询、WITH 与集合运算，把一个问题拆成几次查询](README.md) · [下一节　用 WITH 检查“已付最低价”从哪来](05-用-WITH-检查-已付最低价-从哪来.md)
