# 换成全网日结，再认识 Hash Join 与 Merge Join

<a id="lesson-07-s4"></a>

调度改为统计全网，所有 3000 条线路都得查。前一节已经给包裹表建了 `join_parcels_route` 索引。保留它，只拿掉限定三条线路的 `WHERE`，分别看日结合计和执行计划。若今天在新连接接着做，先建好本章的两张临时表、装入初始数据，再执行上一节的 `CREATE INDEX`。

<details>
<summary>换过连接？恢复本节的实验数据</summary>

本节接着使用临时表 `join_routes`。打开[整章 SQL](../../../labs/sql-statements/10-join-plans.sql)，从文件开头执行到“换成全网日结，再认识 Hash Join 与 Merge Join”这行注释之前，再在同一连接继续。

</details>

```sql
SELECT count(*) AS parcel_count, sum(p.weight_g) AS grams
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT count(*) AS parcel_count, sum(p.weight_g) AS grams
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id;
```

现在应该有 24000 件、2508000 克。索引仍在，本机却重新选了 `Hash Join`。线路分支一次提供 3000 行，包裹分支本来就要给全部 24000 行。逐条扫包裹、每件查一次哈希表，此时比按 3000 个线路号逐批去找更符合规划器的成本估计。计划里哈希表显示 `Batches: 1`，这次只分了一批。处理更宽的行或更多键时，读者可以对照批次数和 `temp read/written` 判断是否出现工作文件读写。普通临时表的 `local hit` 与这种工作文件计数有各自的含义。[PostgreSQL 18 的 EXPLAIN 选项](https://www.postgresql.org/docs/18/sql-explain.html)

还有一种配法，像清点两份已经按线路号排列的清单。若当前线路是 41、当前包裹属于 40，就推进包裹清单。读到 41 时交出该线路的八对，再向 42 推进。这就是本例的归并连接。即使两边同一个键都重复，两组中所有合格配对仍要一一列出。

为了单独看到这种计划，以下先用 `SAVEPOINT compare_merge` 记下当前事务中的位置，再用 `SET LOCAL` 临时调整两项规划开关。读完计划就回到这个保存点。此处的 `ROLLBACK TO SAVEPOINT` 会恢复开关，先前建好的两张表和线路索引仍可继续使用。

```sql
SAVEPOINT compare_merge;
SET LOCAL enable_hashjoin = off;
SET LOCAL enable_nestloop = off;

EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, SUMMARY OFF)
SELECT count(*) AS parcel_count, sum(p.weight_g) AS grams
FROM join_routes AS r
JOIN join_parcels AS p ON p.route_id = r.route_id;

ROLLBACK TO SAVEPOINT compare_merge;
```

读 `Merge Cond` 以及它下面的两条输入。本机分别走 `join_routes_pkey` 与 `join_parcels_route` 的有序索引，连接节点输出 24000 行。若输入缺少所需顺序，可能先看到 `Sort`，取得顺序的成本也要算。与默认配置的全网日结对照，两份计划处理同一批行。备选的归并连接从两个索引依次读键，而默认的哈希连接只给线路建哈希表。排查业务查询时，先取默认计划并核实数据分布、索引和估算误差。[PostgreSQL 18 规划器开关](https://www.postgresql.org/docs/18/runtime-config-query.html)

---

[上一节　建一个索引，沿着 Nested Loop 的三个循环走一遍](03-建一个索引-沿着-Nested-Loop-的三个循环走一遍.md) · [第 10 章　读 JOIN 执行计划，解释数据库怎样找到配对](README.md) · [下一节　热门线路突然多了四千件，从第一处估错的节点查起](05-热门线路突然多了四千件-从第一处估错的节点查起.md)
