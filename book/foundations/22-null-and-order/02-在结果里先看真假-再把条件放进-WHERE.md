# 在结果里先看真假，再把条件放进 WHERE

<a id="lesson-16-s2"></a><a id="chapter-12-s2"></a><a id="ch-04-s2"></a>

在 `public.orders` 中查客户 1 在上海时间 2026 年 3 月下的待付单。一行给出订单号和下单时间，新的在前，同时下单时大号在前，至多十行。请先写出查询，再试想订单恰好在 4 月 1 日零点创建时是否会进入这份名单。

<details>
<summary>核对 3 月的提醒名单与截止时间</summary>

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

结果是 1002，时间为 3 月 2 日 10:00（东八区）。下月零点恰好不入选。用 `BETWEEN` 会包含右端点，用月底的 `23:59:59` 截止又会漏掉最后一秒的小数部分。[第 2 章的时间边界](../../sql-statements/02-filter-sort/README.md)

</details>

## 多勾一个状态，为什么多出另一个客户

页面临时切换为“看林舟所有月份的待付和取消单”。同事只检查了林舟自己的两张单，就说下面的条件能用。先为陈禾的 1003 推一次，再在内部练习库运行这条有问题的查询。

```sql
SELECT id FROM public.orders
WHERE customer_id = 1 AND status = 'pending_payment' OR status = 'cancelled'
ORDER BY id;
```

结果多出 1003。排查时，把判断暂时写到输出列里，看一条记录靠什么进了名单。

```sql
SELECT id, customer_id = 1 AS is_lin,
       status = 'pending_payment' AS is_pending,
       customer_id = 1 AND status = 'pending_payment' AS keep,
       status = 'cancelled' AS is_cancelled
FROM public.orders ORDER BY id;
```

对 1003，前三个判断都为假，最后一项为真。SQL 先算 `AND`，原来的条件相当于 `keep OR is_cancelled`。只要已取消，就绕过了客户条件。**两个状态都必须服从同一个客户范围。** 把第一条有问题的查询中的筛选改为 `customer_id = 1 AND status IN ('pending_payment','cancelled')`，重新运行，应该只剩 1002。也可以用括号把两项状态判断一起放在 `AND` 右侧。

再把客户换成 2。此时要看见 1003，且 1002 不应出现。分别核对这两位顾客，才能发现“一律隐藏取消单”这种只对林舟样本有效的修改。真实买家页面还要由服务端核实登录者身份，不能信任浏览器提交的客户号。

---

[上一节　从三行里挑两列，再给每行算一个值](01-从三行里挑两列-再给每行算一个值.md) · [第 22 章　单表查询、空值与排序](README.md) · [下一节　空值怎么经过判断和分支](03-空值怎么经过判断和分支.md)
