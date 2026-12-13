# 第九篇　团队发布与生产排障

<a id="part-07"></a>

订单表白天有人写，旧版本和新版本也会同时服务。发布者需要交代下一批请求会怎样、已经提交的工作怎样确认，以及中途停下来会把系统留在哪个状态。以下命令在课程仓库根目录的终端运行，先用 `bash scripts/start.sh` 启动实例、`source scripts/env.sh` 载入连接设置。每开一个新终端，都要重新 source。SQL 示例也可在连接同一数据库的 DBeaver 中执行。第 45、48 章共用 `course_release` 模式。第 46 章用临时表，第 47 章用回滚的角色事务。

## 本篇章节

- [第 45 章　持续有写入时怎样改表](45-online-migration/README.md)
- [第 46 章　批量导入、历史回填和数据修复](46-data-repair/README.md)
- [第 47 章　数据库权限与团队 SQL 评审](47-roles/README.md)
- [第 48 章　值班排障与日常维护](48-lock-waits/README.md)

---

[全书目录](../../OUTLINE.md) · [回到开始](../../README.md)
