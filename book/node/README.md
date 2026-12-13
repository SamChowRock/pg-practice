# 第六篇　用 Node.js 交付订单接口

<a id="part-04"></a>

买家点开历史订单时，希望看到当时的单价。点两次“提交”，只应产生一张订单。本篇把前五篇建立的约束接进一个能用 curl 操作的服务，再从 HTTP 响应追到数据库行。需要 Node.js 24、npm 和已经初始化的 PostgreSQL 18。以下终端命令均从项目根目录执行。

## 本篇章节

- [第 33 章　从 JavaScript 向 PostgreSQL 发出查询](33-parameters/README.md)
- [第 34 章　事务连接、连接池与超时](34-pool/README.md)
- [第 35 章　订单接口、批量查询与 N+1](35-order-api/README.md)
- [第 36 章　给数据库行为写集成测试](36-integration-tests/README.md)

---

[全书目录](../../OUTLINE.md) · [回到开始](../../README.md)
