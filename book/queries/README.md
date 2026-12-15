# 第四篇　用 SQL 回答业务问题

<a id="part-02"></a>

同事把查订单的 SQL 交给三个页面共用。客服看到了 4 行，财务想要 2 行，买家打开第一页却只看到 1 张卡片。行数要和谁对？

先把[第 14 章](../table-design/14-grain/README.md)的问题倒过来问一次。建表时问“多一行，发生了什么”，交付查询时问 **“少一行，会漏掉谁或哪一天？”** 本篇用同一批三张订单做三份交付。

| 使用者 | 一行代表什么 | 最容易漏掉什么 |
| --- | --- | --- |
| 客服的回访名单 | 一名注册客户 | 从没下过单的周宁，或只有取消单的陈禾 |
| 财务的入账日报 | 一个上海营业日 | 有下单却没收款的日子 |
| 订单列表 | 一张订单，商品放在卡片内 | 同时下单的下一张单，或同单的第二种商品 |

先在课程库的 SQL 编辑器执行 `SET TIME ZONE 'Asia/Shanghai';`。用 `SELECT id FROM public.orders ORDER BY id;` 核实仍是 1001、1002、1003。若样本已变，可按[第 20 章](../foundations/20-connection/04-根据第一处失败缩小范围.md)另开一份初始库。下文表格中的“空”表示 SQL 的 NULL。

每次先写自己的查询，拿最容易漏掉的那一行检验，再展开对照。查字段时可以直接打开[数据字典](../appendices/dictionary/README.md)。要核对脚本输出，可在项目根目录载入 `source scripts/env.sh`，执行 `psql -X -f labs/02-queries.sql` 和 `psql -X -f labs/01-10-deep.sql`。后者也会重放第三篇的实验。

## 本篇章节

- [第 24 章　多表连接与一条订单变成多行的原因](24-customer-orders/README.md)
- [第 25 章　聚合与报表口径](25-report-totals/README.md)
- [第 26 章　子查询、集合与分步查询](26-reconciliation/README.md)
- [第 27 章　窗口函数与时间序列](27-time-series/README.md)
- [第 28 章　列表、详情与稳定翻页](28-pagination/README.md)

---

[全书目录](../../OUTLINE.md) · [回到开始](../../README.md)
