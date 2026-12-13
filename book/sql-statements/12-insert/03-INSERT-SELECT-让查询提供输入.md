# INSERT … SELECT 让查询提供输入

<a id="lesson-12-s3"></a><a id="chapter-08-s3"></a>

晚班送来一份验收清单。已经验货的行可以登记，待验的行留在清单里。原连接的收货表此刻有 R10–R13 四张。另建一个临时表放三张晚班来单，先独立运行将要提供给 `INSERT` 的 `SELECT`，看看目标表究竟会收到哪几行。

<details>
<summary>换过连接？恢复本节的实验数据</summary>

本节接着使用前面步骤留下的会话和实验数据。打开[整章 SQL](../../../labs/sql-statements/12-insert.sql)，从文件开头执行到“INSERT … SELECT 让查询提供输入”这行注释之前，再在同一连接继续。

</details>

```sql
CREATE TEMP TABLE lesson08_inbox (
    line_no integer PRIMARY KEY,
    receipt_no text NOT NULL,
    sku text NOT NULL,
    units integer NOT NULL,
    pack_kind text,
    verified boolean NOT NULL
) ON COMMIT DROP;

INSERT INTO lesson08_inbox (line_no, receipt_no, sku, units, pack_kind, verified)
VALUES
    (1, 'R14', 'CUP', 5, '整箱', true),
    (2, 'R15', 'CUP', 8, '整箱', false),
    (3, 'R16', 'TEA', 6, NULL,   true);

SELECT receipt_no, sku, units, pack_kind
FROM lesson08_inbox
WHERE verified
ORDER BY line_no;
```

来源有三行，筛选后只剩 R14 的 5 件杯子和 R16 的 6 件茶叶。将这条查询放到目标列清单后面，写入形状就从“括号中的几组值”变成“查询产生的几行”。写入时照样逐列按位置对应。第四列传过来的是源行的实际值，R16 的包装会保持空值。

```sql
INSERT INTO lesson08_receipt (receipt_no, sku, units, pack_kind)
SELECT receipt_no, sku, units, pack_kind
FROM lesson08_inbox
WHERE verified
RETURNING receipt_no, units;

SELECT sku, count(*) AS receipts, sum(units) AS received
FROM lesson08_receipt
GROUP BY sku
ORDER BY sku;
```

回执的集合是 `(R14, 5)`、`(R16, 6)`。汇总结果是 CUP 三张 12 件、TEA 三张 9 件。R15 的 8 件仍在来源表中。若一条源行也没通过筛选，这条语句会成功写入零行。反过来，同一份已验清单直接重跑，两个单号都会撞上目标主键，普通插入会报唯一冲突，错误码为 23505。是否接受重发，是接下来的业务决定。

---

[上一节　一次写三行，分别试默认值和空值](02-一次写三行-分别试默认值和空值.md) · [第 12 章　INSERT 登记收货，处理重复输入](README.md) · [下一节　ON CONFLICT DO NOTHING 处理已登记的单号](04-ON-CONFLICT-DO-NOTHING-处理已登记的单号.md)
