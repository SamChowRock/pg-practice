# 让 HTTP 响应与数据库事实互相校验

<a id="lesson-30-s1"></a><a id="chapter-26-s1"></a><a id="ch-18-s1"></a>

在项目根目录的终端运行。需要已经启动课程实例并安装第 33 章的依赖。第一条命令载入 `TEST_DATABASE_URL`，第二条跑全套。若这次只查购物车回滚，执行第一条和第三条即可。测试自行启动 HTTP 服务。

```bash
source scripts/env.sh
npm --prefix app test
(cd app && node --test --test-name-pattern='rollback across items' test.js)
```

全套包含 10 组测试。测试会新开一个随机本机端口，使用真实 HTTP、驱动和 PostgreSQL。测试启动时检查 URL 路径，连上后再次查询 `current_database()`，只接受 `pg_course_test`。每轮新建客户、商品、SKU，结束时按本轮客户和商品删除子表、父表记录。自增值跨回滚也可能跳号，因此断言使用接口返回的 ID。不要把测试包在一个从头到尾不提交的外层事务里。另一个连接看不到其中尚未提交的准备数据。

---

[第 36 章　给数据库行为写集成测试](README.md) · [下一节　从准备数据到最后一次断言](02-从准备数据到最后一次断言.md)
