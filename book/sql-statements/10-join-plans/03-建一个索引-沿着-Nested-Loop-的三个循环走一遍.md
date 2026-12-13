# 建一个索引，沿着 Nested Loop 的三个循环走一遍

<a id="lesson-07-s3"></a>

如果每个线路号都能直接查到一组包裹，能省下前面的全表扫描吗？回到装有 24000 件包裹的编辑器，先执行第一句。它为临时包裹表建一份按线路号找行的目录，这就是这里的**索引**。再执行第二句完整的 `EXPLAIN`，与建索引前的包裹扫描比较。这一节的 `CREATE INDEX` 在同一次练习里只需成功执行一次。

<details>
<summary>换过连接？恢复本节的实验数据</summary>

本节接着使用临时表 `join_parcels`。打开[整章 SQL](../../../labs/sql-statements/10-join-plans.sql)，从文件开头执行到“建一个索引，沿着 Nested Loop 的三个循环走一遍”这行注释之前，再在同一连接继续。

</details>

```sql
CREATE INDEX join_parcels_route ON join_parcels (route_id);

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT count(*) AS parcel_count, sum(p.weight_g) AS grams
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id
WHERE r.route_id BETWEEN 41 AND 43;
```

这次外侧仍输出三条线路。读取 41 时，内侧带上 `route_id = 41` 去包裹索引找八行，再带 42 和 43 各做一次。本机的 `Index Scan using join_parcels_route` 旁显示 `actual rows=8.00 loops=3`，三次合计 24 行。索引能为这个输入键找到一段匹配项。同一条索引扫描在一条 SQL 内被执行三次，客户端只发了一次查询。

![iTerm2 中的 PostgreSQL 计划，外层三条线路，内层每次八行，循环三次](../../../assets/screenshots/join-plans-loops.png)

图中用 `COSTS OFF` 和 `BUFFERS OFF` 隐去估算与页数，方便找缩进和循环次数。正文的完整计划保留了这两项。同一请求的两份实测可以逐项对照。

| 对 41–43 号线路的核对 | 只有两表主键 | 包裹表加上线路索引后 |
| --- | --- | --- |
| 找到包裹的方式 | 顺序扫描 24000 行一次 | 按线路探测索引三次，每次交出 8 行 |
| 连接与交付 | Hash Join 输出 24 行 | Nested Loop 输出 24 行 |
| 顶层执行缓冲 | `local hit=133` | `local hit=12` |
| 调度台收到的结果 | 24 件，共 2508 克 | 24 件，共 2508 克 |

`local` 对应这次练习的临时表和索引，`hit` 说明找到页时它已经在相应的缓冲区中。一次命中未必对应一个不同的页。上层节点已经包含子节点的访问，把各层数字相加会重复计算。换机器、缓存或参数后数字可能不同，先对比在结果相同的前提下有没有少扫包裹、少做索引探测。

---

[上一节　没有包裹线路索引时，先把三条线路装进哈希表](02-没有包裹线路索引时-先把三条线路装进哈希表.md) · [第 10 章　读 JOIN 执行计划，解释数据库怎样找到配对](README.md) · [下一节　换成全网日结，再认识 Hash Join 与 Merge Join](04-换成全网日结-再认识-Hash-Join-与-Merge-Join.md)
