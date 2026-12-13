# 第三篇　在交易库检验连接、约束与事务

<a id="part-01"></a>

上篇的售后表随实验回滚。现在客服要在今天的编辑器查一张单，财务明天从另一个连接也要查到它。课程库的 `public.orders` 保存三张固定订单，后面几篇都用它们核对结果。第 20 章确认两个客户端能读到同一份数据，第 22 章据此找出唯一该催款的顾客。需要试错的提货单和盘点记录仍用临时表，第 21、23 章会试几次错误输入，再查哪些修改确实留了下来。

跟做时在数据库客户端执行正文中的 SQL。要一次重放脚本，可在项目根目录的终端运行 `source scripts/env.sh`，再运行 `psql -X -f labs/01-foundations.sql` 或 `psql -X -f labs/01-10-deep.sql`。后一份还包括第 24–28 章的练习。[基础实验](../../labs/01-foundations.sql) · [进阶实验](../../labs/01-10-deep.sql)

## 本篇章节

- [第 20 章　连接 PostgreSQL，核对会话与练习库](20-connection/README.md)
- [第 21 章　建表，用类型和约束表达规则](21-constraints/README.md)
- [第 22 章　单表查询、空值与排序](22-null-and-order/README.md)
- [第 23 章　增删改，提交与回滚](23-rollback/README.md)

---

[全书目录](../../OUTLINE.md) · [回到开始](../../README.md)
