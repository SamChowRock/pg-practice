# ON CONFLICT DO UPDATE 用新版本替换补货下限

<a id="lesson-12-s5"></a><a id="chapter-08-s5"></a>

采购组另有一张表，一行代表一种货当前采用的补货下限。总部会明确给出新下限及其版本，版本越大代表决定越晚。CUP 的老规则是低于 6 件要补货，现在改成 10 件。新货 TEA 首次订了 4 件的下限。因为输入给的是完整新值，两次决定都要按各自的版本解释。若只做这个规则实验，可在新的专用连接先执行 `BEGIN;`，再从下面建规则表起运行。按章顺读时直接沿用现有事务。

```sql
CREATE TEMP TABLE lesson08_rule (
    sku text PRIMARY KEY,
    min_qty integer NOT NULL CHECK (min_qty >= 0),
    revision integer NOT NULL CHECK (revision > 0)
) ON COMMIT DROP;

INSERT INTO lesson08_rule (sku, min_qty, revision) VALUES ('CUP', 6, 1);

INSERT INTO lesson08_rule AS kept (sku, min_qty, revision)
VALUES ('CUP', 10, 2), ('TEA', 4, 1)
ON CONFLICT (sku) DO UPDATE
SET min_qty = EXCLUDED.min_qty,
    revision = EXCLUDED.revision
WHERE EXCLUDED.revision > kept.revision
RETURNING sku, min_qty, revision;
```

按货号推演，CUP 找到已有行，`kept` 指向库里版本 1 的记录，`EXCLUDED` 指向刚才尝试插入的版本 2。条件成立，两列一起换成新值。TEA 还不存在，直接插入。回执包含 `CUP / 10 / 2` 和 `TEA / 4 / 1`。这个写法把“插入或处理唯一冲突”交给一条语句，在多个写入者可能同时报同一货号时，也由唯一键参与仲裁。[PostgreSQL 18 的 INSERT 与 ON CONFLICT](https://www.postgresql.org/docs/18/sql-insert.html)

```sql
INSERT INTO lesson08_rule AS kept (sku, min_qty, revision)
VALUES ('CUP', 30, 1), ('TEA', 4, 1)
ON CONFLICT (sku) DO UPDATE
SET min_qty = EXCLUDED.min_qty,
    revision = EXCLUDED.revision
WHERE EXCLUDED.revision > kept.revision
RETURNING sku, min_qty, revision;
```

这次回执为零行。CUP 的版本旧，虽然数值 30 较大，仍要保留版本 2 的 10 件。TEA 重发的是同一版本，也没有更新。此策略依赖总部给每种货的每个版本分配唯一内容。如果同一版本说过两个不同值，需要先核对原件，当前条件只会把晚到的同版本输入跳过。

---

[上一节　ON CONFLICT DO NOTHING 处理已登记的单号](04-ON-CONFLICT-DO-NOTHING-处理已登记的单号.md) · [第 12 章　INSERT 登记收货，处理重复输入](README.md) · [下一节　练习一　从三张来单中挑出真正的新单](06-练习一-从三张来单中挑出真正的新单.md)
