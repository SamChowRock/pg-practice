# 用 WHERE 把数量条件放进写入

<a id="lesson-13-s1"></a><a id="chapter-09-s1"></a>

一号货位有 5 件，二号只有 1 件。每个足量货位各领 2 件，哪一行能扣，扣完还剩多少？在课程库新开一个专用连接。先建一张临时表，写入两个货位的起始数并提交。这张表未指定 `ON COMMIT DROP`，在当前连接里跨提交保留，接下来的几次事务都可以使用它。关闭连接后要从这段重建。

```sql
BEGIN;
CREATE TEMP TABLE pick_bin (
    bin_id integer PRIMARY KEY,
    remaining integer NOT NULL CHECK (remaining >= 0)
);
INSERT INTO pick_bin VALUES (1, 5), (2, 1);
COMMIT;

SELECT bin_id, remaining, remaining >= 2 AS can_pick,
       remaining - 2 AS after_if_picked
FROM pick_bin
ORDER BY bin_id;
```

先读这次预览。一号的两格是 `true / 3`，二号是 `false / -1`。最后一列只是算式，表中仍是 5 和 1。`UPDATE 表 SET 列 = 表达式` 会对每个选中的行计算新值，`WHERE` 决定哪些行参加。这里许可的操作是“有两件才取”，所以把 `remaining >= 2` 放在更新语句里。即使事先查过余量，共享表也可能在读和写之间发生变化。写入带上相关条件，服务器才会按写入时适用的行状态处理。

在 DBeaver 先执行下面的 `BEGIN`，再单独执行完整的 `UPDATE … RETURNING` 一次，观察这次扣减的回执。

```sql
BEGIN;
UPDATE pick_bin
SET remaining = remaining - 2
WHERE remaining >= 2
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;
```

![DBeaver 中货位 1 的 RETURNING 结果，扣减前 5 件、扣减后 3 件](../../../assets/screenshots/sql-09-returning.png)

结果网格应只有 `1 / 5 / 3`。看图中三列，一号被选中，旧数是 5，新数是 3。该回执在事务中已经可读，稍后还要撤销这一笔。PostgreSQL 18 允许在 `RETURNING` 中用 `old`、`new` 引用修改前和修改后的值。只写 `RETURNING remaining` 时，更新默认返回新值。

若真正需求是“只从一号取两件”，还要加 `bin_id = 1`。把二号初始量想成 4 就能看出区别，两处都足量时现有 SQL 会从两处各取两件。[PostgreSQL 18 的 RETURNING](https://www.postgresql.org/docs/18/dml-returning.html)

```sql
UPDATE pick_bin
SET remaining = remaining - 2
WHERE bin_id = 2 AND remaining >= 2
RETURNING bin_id, remaining;

UPDATE pick_bin SET remaining = remaining
WHERE bin_id = 2
RETURNING bin_id, old.remaining AS before_qty, new.remaining AS after_qty;

ROLLBACK;
SELECT bin_id, remaining FROM pick_bin ORDER BY bin_id;
```

第一条返回零行，说明没有货位同时满足“号码为 2”和“至少两件”。这是正常执行，应用可以据此拒绝配货。若号码根本不存在，也会得到零行，光看这个数无法区分“无此货位”和“余量不足”。第二条故意赋回原值，在这张没有触发器的表上仍然更新了一行，回执是 `2 / 1 / 1`。因此 `UPDATE 1` 表示服务器处理了一行，用新旧值才能断言数值真的变化了多少。最后撤销本轮尝试，两行恢复为 `1 / 5`、`2 / 1`。若在撤销前再执行一次扣减两件的语句，一号还会从 3 变成 1，读结果时须分清这是第几次写入。

---

[第 13 章　UPDATE 与 DELETE 修改货位和配货单](README.md) · [下一节　一张盘点单，怎样保留写对的第一步](02-一张盘点单-怎样保留写对的第一步.md)
