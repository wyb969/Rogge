# Rogge Web 发布

Rogge 自己的构建、检查、上传和核验都在 [wyb969/Rogge 的发布分支](https://github.com/wyb969/Rogge/tree/automation/rogge-itch-release) 执行。游戏源码继续在 `master` 和开发分支维护。此分支只维护发布工具，不能整体合入游戏分支。日常提交、维护说明或修改工作流都不会触发上传。

## 首次配置

在 [Rogge 的 Actions Secrets](https://github.com/wyb969/Rogge/settings/secrets/actions/new) 中新建仓库密钥 `BUTLER_API_KEY`，使用有权更新该项目的 [itch Butler 密钥](https://itch.io/user/settings/api-keys)。仅在 GitHub 密钥输入框填写原值。不要把它写进仓库、日志或聊天。验证模式仅报告有无配置，不会把密钥提供给游戏测试。

## 本地预检

在发布分支的工作树根目录运行，另一个工作树 `../Rogge` 包含要发布的已提交代码。需要 Git、Python 3.9+、Godot 4.7.x 和匹配的 Web 导出模板，推荐与 CI 使用相同的 4.7.2。先确认源码提交已推至 Rogge，并为每个发布版本设置唯一的北京时间版本号。

```bash
python3 publishing/rogge/preflight.py --repo ../Rogge --ref "$CANDIDATE_SHA" --godot godot
```

先将 `CANDIDATE_SHA` 设为已推送到 Rogge 开发分支的完整候选提交号。候选提交必须包含远端 `master` 的最新改动。工具在临时工作树重新导入并导出游戏，和远端共用 `checks.txt` 及 `check_pack.py`。首行列出结果目录。出错时先看 `release-evidence/<测试名>.log`。即使测试打印 PASS，运行时错误也会阻止发布。引擎退出时的资源引用警告单独记录。默认只做本地检查。

## 验证与发布

1. 在上面的命令后加 `--prepare`，全部检查通过后才会生成新的 `publishing/rogge/request.json`，默认为 `publish`。脚本不会推送。失败时不要使用旧请求。
2. 核对版本、提交、源码树和检查清单摘要。若只验证，将模式改为 `verify`。只把请求文件的预期改动提交到 `automation/rogge-itch-release` 分支。只有该分支的请求文件变化才会触发构建。相同请求需要重试时可直接重跑相应的验证任务。
3. 构建任务在 Rogge 内检出指定源码，校验并重新导出。只有明确的 `publish` 请求且全部检查成功时，独立的上传任务才会复查产物清单和哈希，并更新原 `ybwangrogger/rogue-white:html` 通道，上传编号固定为 20115514。当前版本已完成时跳过重复上传。上传后确认通道已完成处理并记录构建编号。
4. 只读核验线上版本时，单独新增或更新 `publishing/rogge/live.json` 并推到本分支。内容示例为 `{"version":"20261228-154200","build":2931692}`，替换为实际目标。该操作只查询 itch，需要本仓库配置上传凭据。不会构建或上传。不要同时修改发布请求。

## 同步游戏主分支

按 [AGENTS.md](../../AGENTS.md) 和 [发布手册](../../docs/ITCH_PUBLISH.md) 核对上传回执、当前构建号、版本和候选源码。确认线上已生效后，检查远端 `master` 是否仍可快进到这份源码，完成快进后重新核对远端。发布脚本不会代替操作者更新 `master`。只读核验及仅构建检查均不推进主分支。

历史运行记录只供追溯。排查失败时请查看当前任务的具体步骤，保留错误检查和通知。GitHub 保留本次构建、哈希和日志 30 天。发布只更新既有 HTML 通道，独立保留店铺资料和版本历史。
