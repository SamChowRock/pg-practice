# WHERE 筛流水，HAVING 筛汇总后的规格

<a id="lesson-08-s3"></a><a id="chapter-04-s3"></a>

要找累计占用至少两件的规格，先从八行中留下 `reserve` 的四行。它们的变动量为负，转成正数才便于按“占用了几件”读数。下面先转为较宽的整数类型再取负值。

```sql
SELECT sku_id, count(*) AS reserve_actions,
       sum(-delta::bigint) AS reserved_units
FROM public.stock_movements
WHERE reason = 'reserve'
GROUP BY sku_id
HAVING sum(-delta::bigint) >= 2
ORDER BY sku_id;
```

输出两行，分别是 `(101, 2, 3)`、`(102, 2, 2)`。102 两次各占用一件，合计刚好过线。如果把门槛改写成 `WHERE reason = 'reserve' AND delta <= -2`，第二个条件会提前扔掉所有一次只占一件的记录，102 整组消失，101 的两次也只剩一次。排查意外少组时，可以先拿掉 `HAVING` 看所有组的合计，再拿掉聚合看进入每组的原始行。

同一张报表往往需要同时查看期末余额、占用件数和释放件数。把 `reason = 'reserve'` 放在整条查询的 `WHERE`，余额也会丢掉期初和释放。可以改把条件挂在各自的聚合后面。每个 `FILTER` 只决定这一个指标看哪些行。

```sql
SELECT sku_id, sum(delta) AS balance_units,
       coalesce(sum(-delta::bigint) FILTER (WHERE reason = 'reserve'), 0) AS reserved_units,
       coalesce(sum(delta) FILTER (WHERE reason = 'release'), 0) AS released_units
FROM public.stock_movements
GROUP BY sku_id
ORDER BY sku_id;
```

得到 `(101, 7, 3, 0)`、`(102, 4, 2, 1)`、`(103, 1, 0, 0)`。最后一行只有期初记录，两项有条件的求和都没有输入值。`COALESCE(表达式, 0)` 会在表达式为空时给出零。台账完整，题目问实际发生多少件，把无动作显示成零符合这张报表的约定。

下次写同类报表，可以先用一句话回答“哪些流水进入计算、每一组代表谁、哪些组最后能留下”。再对照这个句式把条件放好。方括号表示可选部分。做全仓合计，省去 `SELECT` 里的分组列和整行 `GROUP BY`。要每种规格交一行，就在两处都写 `sku_id`。

```text
SELECT [分组列,] 聚合函数(输入表达式) [FILTER (WHERE 该指标的条件)]
FROM 数据来源
[WHERE 单行条件]
[GROUP BY 分组列]
[HAVING 整组条件]
[ORDER BY 输出排序列];
```

---

[上一节　一行代表谁，由分组列决定](02-一行代表谁-由分组列决定.md) · [第 05 章　GROUP BY 与聚合函数，给仓库写一张盘点表](README.md) · [下一节　空值、零和根本没有这一组](04-空值-零和根本没有这一组.md)
