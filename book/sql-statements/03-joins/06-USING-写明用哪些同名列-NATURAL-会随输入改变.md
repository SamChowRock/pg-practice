# USING 写明用哪些同名列，NATURAL 会随输入改变

<a id="lesson-03-s6"></a>

仓库导出的作业单和装箱单都有 `job_id`。作业单还写作业状态，装箱单写箱数。两边名称相同、含义也相同的列，可以用 `USING (job_id)` 做等值连接。这里特意用一次 `SELECT *`，直接看连接产生了哪些列。

```sql
SELECT *
FROM (VALUES (51, 'open'), (52, 'open')) AS w(job_id, status)
JOIN (VALUES (51, 2), (52, 1)) AS p(job_id, boxes) USING (job_id)
ORDER BY w.job_id;
```

列头从左到右是 `job_id, status, boxes`，两行是 `(51, open, 2)`、`(52, open, 1)`。把 `USING (job_id)` 改成 `ON p.job_id = w.job_id` 再运行，两次匹配都还在，`*` 却会展开为四列 `job_id, status, job_id, boxes`。`USING` 把列出的连接列合并为一列并放在前面，后面接左边、右边的剩余列。若两张表的共同键恰好叫 `order_id` 和 `sku_id`，写 `USING (order_id, sku_id)` 就要求这两项都相等。像价签里 `product_id` 对 `id` 这样名字不同的列，用 `ON` 就能说清楚。

还有一种写法叫 `NATURAL JOIN`，它把两个输入中**所有**同名列拿来做等值连接。用下面两次导出来看这种方便会发生什么变化。第一条只有同名的 `job_id`。

```sql
SELECT *
FROM (VALUES (51, 'open'), (52, 'open')) AS w(job_id, status)
NATURAL JOIN (VALUES (51, 2), (52, 1)) AS p(job_id, boxes)
ORDER BY w.job_id;
```

结果与刚才的 `USING` 相同。现在装箱单增加了自己的状态 `status`。51 已打包，52 仍待处理，仓库依然只想查每项作业装了几箱。

```sql
SELECT *
FROM (VALUES (51, 'open'), (52, 'open')) AS w(job_id, status)
NATURAL JOIN (VALUES (51, 2, 'packed'), (52, 1, 'open')) AS p(job_id, boxes, status)
ORDER BY w.job_id;
```

仍是那三个列头，却只剩 `(52, open, 1)`。此时配对要求号相等**并且**两边的状态相等，51 的 `open` 和 `packed` 把它挡在外面。对两份各自演进的导出，明确写 `USING (job_id)` 就能把 51 找回来。需要同时显示两种状态时，分别选 `w.status AS job_status` 和 `p.status AS packing_status` 即可。反过来，如果两份输入连一个同名列都没有，`NATURAL JOIN` 会形成笛卡尔积。[PostgreSQL 18 连接条件与输出列](https://www.postgresql.org/docs/18/queries-table-expressions.html#QUERIES-JOIN)

---

[上一节　两笔订单的咖啡豆，怎样找回各自的库存占用](05-两笔订单的咖啡豆-怎样找回各自的库存占用.md) · [第 03 章　JOIN 怎样配对，从键到结果行](README.md) · [下一节　练习　核对成交价、同单搭配和分箱](07-练习-核对成交价-同单搭配和分箱.md)
