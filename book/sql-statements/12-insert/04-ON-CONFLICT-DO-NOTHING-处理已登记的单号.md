# ON CONFLICT DO NOTHING 处理已登记的单号

<a id="lesson-12-s4"></a><a id="chapter-08-s4"></a>

刚刚入库的晚班清单又发来一次。上一步已经把 R14、R16 登记过，R15 还在待验。重收相同清单，应该增加几件货？在同一连接执行下面这条，把冲突处理限定在收货单号。若在新连接单独读到这里，先从本章的 R10 开始录入，做到晚班汇总显示 CUP 12 件、TEA 9 件。

```sql
INSERT INTO lesson08_receipt (receipt_no, sku, units, pack_kind)
SELECT receipt_no, sku, units, pack_kind
FROM lesson08_inbox
WHERE verified
ON CONFLICT (receipt_no) DO NOTHING
RETURNING receipt_no;
```

现在回执是零行。冲突目标 `(receipt_no)` 对应已建好的主键，数据库能据此判定是哪张单已经存在。`DO NOTHING` 让那些候选行跳过写入，成功重发不会再抬高总件数。括号里换成没有唯一约束或相应唯一索引的普通列，服务器无法据此仲裁。件数为零等违反检查约束的输入也要照常处理，不能靠这个分支当作有效收货。

有一个容易漏掉的反例。设备除了重发，还可能真的把同号的货量改了。让它递交已有的 R10（这次声称 99 件）和新号 R17（茶叶 2 件），观察哪一个单号会出现。

```sql
INSERT INTO lesson08_receipt (receipt_no, sku, units, pack_kind)
VALUES ('R10', 'CUP', 99, '整箱'), ('R17', 'TEA', 2, '整箱')
ON CONFLICT (receipt_no) DO NOTHING
RETURNING receipt_no, units;

SELECT receipt_no, units
FROM lesson08_receipt
WHERE receipt_no IN ('R10', 'R17')
ORDER BY receipt_no;
```

回执只有 `R17 / 2`。随后能查到 `R10 / 4` 和 `R17 / 2`。R10 的 99 并没有被拿来和 4 比较，单看“语句成功”会把一张金额或件数有争议的单据误判成正常重发。若业务要求同号同内容才能视为重试，就要核对稳定的业务字段，同号不同内容留给订正流程。也不能按单号做“已有件数加来单件数”，否则同一张 4 件的单发送两遍就会累计成 8 件。

单号在一份文件内部也可能重复。设下列四行的货号与包装相同，验货员只需要先查出件数有无分歧。这份输入先用 `VALUES` 摆在查询里，计算完不会进入收货表。

```sql
SELECT receipt_no, count(*) AS reports, count(DISTINCT units) AS quantities
FROM (VALUES ('R19', 5), ('R19', 8), ('R20', 3), ('R20', 3)) AS s(receipt_no, units)
GROUP BY receipt_no
ORDER BY receipt_no;
```

两张单都上报两次，R19 却有两个件数，R20 只有一个。如果 R19 原先不存在，直接对这两行用 `DO NOTHING`，一行能入库，另一行会被跳过。从写入成功或写入顺序都推不出 5 和 8 哪个符合实际。来源有争议时，先把两个数交回验货员，才能避免把其中一个猜测登记成事实。

---

[上一节　INSERT … SELECT 让查询提供输入](03-INSERT-SELECT-让查询提供输入.md) · [第 12 章　INSERT 登记收货，处理重复输入](README.md) · [下一节　ON CONFLICT DO UPDATE 用新版本替换补货下限](05-ON-CONFLICT-DO-UPDATE-用新版本替换补货下限.md)
