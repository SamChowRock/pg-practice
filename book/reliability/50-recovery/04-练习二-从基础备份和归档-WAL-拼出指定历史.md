# 练习二　从基础备份和归档 WAL 拼出指定历史

<a id="lesson-44-s4"></a><a id="chapter-40-s4"></a><a id="ch-32-s4"></a>

这次从新实例另起一轮。主库默认在 55542，恢复候选库在 55544。若该组端口已占用，可用 `LAB_PORT=55642 bash labs/32-recovery.sh` 换起始端口，候选端随之加二。脚本自己停写、恢复、验证并清理。中断后要重复这次实验，重新运行该入口即可。

```sh
bash labs/32-recovery.sh
```

按[时间点恢复脚本](../../../labs/32-recovery.sh)的顺序看数据如何变化。主库开启 `archive_mode`，每个已完成的 WAL 段先复制到私有归档目录的临时文件，再改名交付。基础备份用 `pg_basebackup -X stream` 创建，`pg_verifybackup` 按清单校验。前者带上让基础备份一致所需的 WAL。要继续走到未来的目标，还需要后来持续归档的 WAL。清单校验通过只证明相应内容通过检查，下面的恢复启动与业务查询仍须执行。[PostgreSQL 18 连续归档与恢复](https://www.postgresql.org/docs/18/continuous-archiving.html) · [pg_verifybackup](https://www.postgresql.org/docs/18/app-pgverifybackup.html)

| 顺序 | 主库上的事件 | 恢复时为什么关心它 |
| --- | --- | --- |
| 1 | 基础备份完成 | 这是可重放历史的起点。 |
| 2 | 将客户 1 显示名改为“林舟（已核对）”并提交 | 还原后找到这个值，才能证明已越过基础备份。 |
| 3 | 创建命名还原点 `before_price_error` | 精确选中此次受控演练中误改前的 WAL 位置。 |
| 4 | 把订单 1001 改成 1 分并提交 | 该提交必须排除。 |
| 5 | 客户 3 合法购买一份滤纸并提交 | 此单晚于目标，原样恢复后必然缺失。 |
| 6 | 停止模拟业务写入，切换 WAL 段并等待归档文件就绪 | 避免把尚在写入的当前段误认为归档已经可用。 |

到这里原库仍保留误改和后来的合法交易。脚本把基础备份复制到另一目录，为新端口设好 `restore_command`、`recovery_target_name` 和 `recovery_target_action='promote'`，创建空的 `recovery.signal` 后启动。候选库取回连续 WAL，重放到命名点并进入新时间线。接下来分别读受损原库、尚未补单的候选库和补单后的候选库。

---

[上一节　在第二个空库里尝试恢复后的第一笔下单](03-在第二个空库里尝试恢复后的第一笔下单.md) · [第 50 章　备份、时间点恢复与业务验收](README.md) · [下一节　从业务事实反推恢复点的两侧](05-从业务事实反推恢复点的两侧.md)
