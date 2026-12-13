# DELETE 删除哪一张草稿

<a id="lesson-13-s4"></a><a id="chapter-09-s4"></a>

配货台有三张纸单，501 和 503 是不同货位的草稿，502 已发单。现在只撤回 501，草稿尚未扣减库存。这三张配货单通过外键引用一号和二号货位，所以仍在建有 `pick_bin` 的连接中操作。若只做本节，在新连接先执行本章首节建表、录入两个货位并提交的那一段即可。下面先预览“按一号货位查”的结果，再决定删除条件应包含哪两项。

```sql
BEGIN;
CREATE TEMP TABLE lesson09_slip (
    slip_no integer PRIMARY KEY,
    bin_id integer NOT NULL REFERENCES pick_bin (bin_id),
    requested integer NOT NULL CHECK (requested > 0),
    state text NOT NULL CHECK (state IN ('draft', 'issued'))
) ON COMMIT DROP;

INSERT INTO lesson09_slip (slip_no, bin_id, requested, state)
VALUES (501, 1, 2, 'draft'), (502, 1, 1, 'issued'), (503, 2, 3, 'draft');

SELECT slip_no, state FROM lesson09_slip WHERE bin_id = 1 ORDER BY slip_no;
```

查询同时选中了 501 和 502。若把同一条件交给 `DELETE`，会误删已经发出的单。若只写 `state = 'draft'`，又会碰到二号货位的 503。单号确定对象，状态决定这张单此刻是否允许撤回。

```sql
DELETE FROM lesson09_slip
WHERE slip_no = 501 AND state = 'draft'
RETURNING slip_no, bin_id, requested, state;

DELETE FROM lesson09_slip
WHERE slip_no = 501 AND state = 'draft'
RETURNING slip_no;

SELECT slip_no, state FROM lesson09_slip ORDER BY slip_no;
COMMIT;
```

第一次回执为 `501 / 1 / 2 / draft`。`DELETE` 的 `RETURNING` 默认给出删除前的实际内容，之后再查就没有这一行了。紧接着重复撤回会返回零行。提交前的检查应只看到 `502 / issued`、`503 / draft`。若不写 `WHERE`，全表配货单都会进入删除范围。需要“撤回后还能查处理人及原因”时，应给记录增加作废状态和相关信息，物理删行会移走这些可查询的数据。[PostgreSQL 18 的 DELETE](https://www.postgresql.org/docs/18/sql-delete.html)

---

[上一节　UPDATE … FROM 补货，先数每个货位能匹配几张单](03-UPDATE-FROM-补货-先数每个货位能匹配几张单.md) · [第 13 章　UPDATE 与 DELETE 修改货位和配货单](README.md) · [下一节　练习一　两步调拨，不能只增加目的货位](05-练习一-两步调拨-不能只增加目的货位.md)
