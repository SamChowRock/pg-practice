# 第 12 章　INSERT 登记收货，处理重复输入

<a id="lesson-12"></a><a id="chapter-08"></a>

库房收到了四件杯子，手持机给这次收货分配了单号 R10。上午网络中断，下午又发来 R10。货物究竟多了四件，还是同一张单据发了两遍？写 `INSERT` 前要知道目标表的一行代表哪件事。本章约定一次扫描只收一种货，每张单有独立且稳定的单号。汇总实收件数时，一张单只能计算一次。稍后还要处理另一份数据，它记录每种货的最新补货下限，同一货号可以有新版本。两张表会对重复键作出不同处理。

**用唯一键识别重复收货，用 `RETURNING` 核对本次插入或更新了哪些行。**

在同一个 DBeaver SQL 编辑器或 psql 会话中从头执行到末尾。这里的表都是临时表，最后一次 `COMMIT` 会清理它们。若在中途想重来，可在这个练习连接执行 `ROLLBACK`，再从章首开始。

[本章 SQL](../../../labs/sql-statements/12-insert.sql) · [PostgreSQL 实际回显](../../../assets/evidence/sql-statements/12-insert.txt)

## 本章小节

1. [把第一张收货单对齐到列](01-把第一张收货单对齐到列.md)
2. [一次写三行，分别试默认值和空值](02-一次写三行-分别试默认值和空值.md)
3. [INSERT … SELECT 让查询提供输入](03-INSERT-SELECT-让查询提供输入.md)
4. [ON CONFLICT DO NOTHING 处理已登记的单号](04-ON-CONFLICT-DO-NOTHING-处理已登记的单号.md)
5. [ON CONFLICT DO UPDATE 用新版本替换补货下限](05-ON-CONFLICT-DO-UPDATE-用新版本替换补货下限.md)
6. [练习一　从三张来单中挑出真正的新单](06-练习一-从三张来单中挑出真正的新单.md)
7. [练习二　同一批里一个货号出现两次](07-练习二-同一批里一个货号出现两次.md)

---

[上一章　CREATE TABLE 与 ALTER TABLE 为门店价签定规则](../11-ddl/README.md) · [第一篇　SQL 语句详解](../README.md) · [全书目录](../../../OUTLINE.md)
