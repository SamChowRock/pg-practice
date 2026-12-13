# 第八篇　慢 SQL 与性能优化

<a id="part-06"></a>

客服打开客户最近 20 笔订单。每位客服看到的都是 20 行，操作员看见数据库一直忙，后端看见连接池有人排队。先把一次请求经过的地方测出来，再判断该动 SQL、连接池还是响应体。

本篇从仓库根目录运行终端命令。先执行 `bash scripts/start.sh` 和 `source scripts/env.sh`，按第 33 章安装应用依赖（`npm ci --prefix app`）。SQL 代码可在 DBeaver 的课程库编辑器运行。带反斜线命令的文件交给 `psql -X -f` 执行。第 41–44 章用独立的 `course_perf` 模式，重新运行样本脚本会重建其中的订单、买家、明细并移除演练索引。

## 本篇章节

- [第 41 章　从一个慢接口定位到一类 SQL](41-request-latency/README.md)
- [第 42 章　读懂执行计划](42-plans/README.md)
- [第 43 章　从访问模式设计索引](43-indexes/README.md)
- [第 44 章　深分页、导出和在线报表](44-export/README.md)

---

[全书目录](../../OUTLINE.md) · [回到开始](../../README.md)
