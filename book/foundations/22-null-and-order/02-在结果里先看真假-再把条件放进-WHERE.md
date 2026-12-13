# 在结果里先看真假，再把条件放进 WHERE

<a id="lesson-16-s2"></a><a id="chapter-12-s2"></a><a id="ch-04-s2"></a>

写筛选条件时，可以先问“等于某个值、任选几个值，还是落在一段范围内”。例如 `id = 1002` 查一张单，`id IN (1002, 1003)` 查指定的两张。写成 `id BETWEEN 1002 AND 1005` 则连区间内的 1004 也有资格入选，即使它后来才插入。想用卡在边界的实际时间验证区间写法，可运行[第 02 章的时间区间练习](../../sql-statements/02-filter-sort/README.md)。

```sql
SELECT id, customer_id = 1 AS is_lin,
       status = 'pending_payment' AS is_pending,
       customer_id = 1 AND status = 'pending_payment' AS keep
FROM public.orders ORDER BY id;
```

第一行依次是真、假、假。第二行三个都真。第三行三个都假。把最后一个表达式挪到 WHERE，数据库逐行判断，最终只输出第二行。遇到“一条都找不到”，可以先查来源中有哪些状态，再看具体哪项条件把候选行剔除了。文本常量用单引号，`'paid'` 是订单可能存下的文字。双引号包住的 `"paid"` 表示一个名为 paid 的标识符，如果表里没这列就会报错。`=` 比相等，`<>` 比不等，`>=` 包含边界，`>` 把边界排除。

把条件改成“林舟的待付单或取消单”。先按人圈出 1001、1002，再在这圈里挑状态，只剩 1002。若写成 `customer_id = 1 AND status = 'pending_payment' OR status = 'cancelled'`，数据库先算优先级更高的 AND，最后一次 OR 会把陈禾的取消单 1003 也圈进来。按题意写成 `customer_id = 1 AND (status = 'pending_payment' OR status = 'cancelled')`，或者将括号替换为 `status IN ('pending_payment','cancelled')`。把候选结果的订单号逐个代进两种写法，就能找出是哪一个客户被意外放进来。

给筛出来的行再加月份和展示顺序。月初和下月月初写成带偏移量的常量，使同事在其他时区运行时仍筛中相同的瞬间。

```sql
SET TIME ZONE 'Asia/Shanghai';
SELECT id AS order_no, created_at
FROM public.orders
WHERE customer_id = 1
  AND status = 'pending_payment'
  AND created_at >= TIMESTAMPTZ '2026-03-01 00:00:00+08'
  AND created_at <  TIMESTAMPTZ '2026-04-01 00:00:00+08'
ORDER BY created_at DESC, id DESC
LIMIT 10;
```

得到 1002，时间是 3 月 2 日 10:00（东八区）。`WHERE` 决定哪些行入选，`SELECT` 决定每行显示哪些值，`ORDER BY` 规定呈现顺序，`LIMIT` 从排好序的结果里取至多十行。时间条件写成左闭右开的区间，相邻两个月刚好接在一起。拿 `23:59:59` 当月底截止可能漏掉最后一秒中的小数部分。`BETWEEN` 包含两个端点，会把下月零时也算进本月。

---

[上一节　从三行里挑两列，再给每行算一个值](01-从三行里挑两列-再给每行算一个值.md) · [第 22 章　单表查询、空值与排序](README.md) · [下一节　空值怎么经过判断和分支](03-空值怎么经过判断和分支.md)
