# 怎样把接口对应到一类 SQL

<a id="perf-statement-window"></a>

给日志带上请求 ID、路径模板、查询名、数据库应用名和每段耗时。在活动视图按 `application_name` 找仍在运行的会话。对已经结束的异常请求，用时间段、后端 PID 和慢语句日志对照。课程负载的应用名为 `course_list_probe`。诊断一条特慢语句时，可在一个课程会话执行 `SET log_min_duration_statement='5ms'`，用 `SELECT pg_backend_pid();` 记下 PID，再在同一会话运行第 42 章的列表查询。在课程实例的 `server.log` 中查该 PID 与 duration，默认路径是 `.lab/server.log`。只记录耗时达到 5 ms 的语句，加索引后的查询可能没有这条日志。试完执行 `RESET log_min_duration_statement;`。会话设置只影响从该连接发出的语句。线上阈值要控制日志量，并核对记录的参数是否含客户资料。

```sql
SELECT queryid,calls,round(total_exec_time::numeric,1) AS total_ms,
       round(mean_exec_time::numeric,2) AS mean_ms,
       round(max_exec_time::numeric,2) AS max_ms,left(query,110)
FROM pg_stat_statements
WHERE dbid=(SELECT oid FROM pg_database WHERE datname=current_database())
ORDER BY total_exec_time DESC LIMIT 10;
```

扩展把相同结构的语句归并，普通客户和热门客户可能共享一行。一次慢调用看追踪及最大值，经常调用的短语句看窗口内累计耗时。上面的查询是累计榜。脚本用数据库、用户、是否顶层及 queryid 对齐前后样本，看 calls 和总毫秒的差。统计被重置或条目被淘汰时应重新选取完整窗口。一次索引后单独复跑得到 256 次调用、累计服务端执行 2.67 ms。256 包含预热。扩展没有记录这些 HTTP 请求的 p95。 [PostgreSQL 18 语句统计](https://www.postgresql.org/docs/18/pgstatstatements.html)

负载程序每次成功固定执行一条 SELECT，输出中的 `sql_per_success: 1` 是这个实现写定的数。可以用扩展独立验算它。若本窗口没有错误、重试或其他同形查询，`calls_in_window` 应为 16 加 240，即 256。每次取满 20 行，同一条目返回行数的增量应为 5120。若接口报了 240 次成功而调用增量翻倍，查是否有重试、另一进程复用了同一条 SQL，或请求又多查了一遍。扩展按语句结构聚合，统计键里没有应用名。再用 `server_ms` 除以 `calls_in_window`，能算出窗口内一次数据库执行的平均毫秒数。历史最大耗时可能早就由昨晚的导出创造，两次最大值相减无法还原刚才最慢的请求。

---

[上一节　从一百次调用手算尾延迟](02-从一百次调用手算尾延迟.md) · [第 41 章　从一个慢接口定位到一类 SQL](README.md) · [下一节　每次交付 20 行，平均碰了几页](04-每次交付-20-行-平均碰了几页.md)
