# ROGGE itch 发布流程

[试玩页](https://ybwangrogger.itch.io/rogue-white) · [Rogge Actions](https://github.com/wyb969/Rogge/actions) · [发布工具说明](https://github.com/wyb969/Rogge/blob/automation/rogge-itch-release/publishing/rogge/README.md)

每次更新均使用 `wyb969/Rogge` 仓库的 `automation/rogge-itch-release` 分支和仓库密钥 `BUTLER_API_KEY`，只更新 `ybwangrogger/rogue-white:html`，核对上传编号 `20115514`。密钥缺失或认证失败时，在 Rogge 中解决，禁止借用其他仓库。不要在聊天、源码或日志中记录密钥值。保留商店设置和构建历史。

## 准备发布

1. 获取远端 `master` 和发布分支最新状态，记录 `master` 的完整提交号。检查是否有未完成的发布。将本次游戏改动与最新主分支整合，在 `project.godot` 设置唯一的北京时间版本号 `yyyyMMdd-HHmmss`。将候选提交推到 Rogge 开发分支，记录完整提交号。确认候选包含当前主分支，发布成功后可以直接快进。
2. 使用独立工作树操作发布分支。将 `GAME_REPO` 设为游戏工作树路径，`CANDIDATE_SHA` 设为已推送的候选提交号，`GODOT` 设为 Godot 可执行文件路径。使用匹配的 Web 导出模板，优先与 CI 使用相同版本。在发布分支根目录执行以下命令。

```bash
python3 publishing/rogge/preflight.py --repo "$GAME_REPO" --ref "$CANDIDATE_SHA" --godot "$GODOT" --prepare
```

3. 预检从指定提交重新导入、导出并检查实际 PCK。完整清单见 [checks.txt](https://github.com/wyb969/Rogge/blob/automation/rogge-itch-release/publishing/rogge/checks.txt)。预检失败时不得推送旧请求。通过后核对新生成的 `commit`、`tree`、`version` 和 `checks_sha256`。准备发布前再次确认 `master` 未发生冲突变化。

## 选择操作

下表中的路径都相对发布分支根目录。一次只提交对应的请求文件。常规发布不修改工作流 YAML。仅修改文档不发起请求。

| 操作 | 提交内容 | 结果 |
|---|---|---|
| 正式发布 | `publishing/rogge/request.json` 的 `mode` 为 `publish`，这是 `--prepare` 的默认值 | 仅限用户已授权更新 itch 时使用。CI 重新导出并测试，核对产物哈希后上传 |
| 仅验证构建 | 推送前把 `request.json` 的 `mode` 改为 `verify` | 构建和检查，跳过上传 |
| 只读核对线上版本 | 仅更新 `publishing/rogge/live.json` 中的 `version` 和整数 `build` | 查询 itch 当前通道，不构建、不上传 |

## 确认上线并同步 master

1. 核对 Rogge 发布任务对应的游戏提交与通道回执。确认 HTML 通道当前 `head.state` 为 `completed`，`head.id` 与本次构建号一致，`head.userVersion` 与候选游戏版本一致。若同版本跳过上传，必须核查原构建回执与对应源码，避免把同版本的不同游戏文件当作已上线。排队、处理中、失败或来源无法确认时，保留原主分支并排查。
2. **发布流程不会自动更新主分支。** 确认上线后由执行发布的代理将远端 `master` 快进到实际构建的游戏提交。使用普通非强制推送或带原提交号校验的非强制引用更新。发布分支专用于维护发布流程，禁止将它合并到游戏主分支。
3. 如果远端发生并发更新，先重新获取并比对。保留其他人的提交，禁止强推。若整合改变游戏或导出输入，重新预检并为新构建使用新版本号。无法完成同步时明确报告当前差异。仅验证构建或只读查询不会推进主分支。
4. 再次获取远端 `master`，核对 `project.godot` 版本以及与发布源码的完整差异。正常发布后两者应为同一提交。此后只允许经确认不参与导出的纯文档差异，例如 `AGENTS.md`、`docs/ITCH_PUBLISH.md` 和 `docs/AI_HANDOFF.md`。游戏源码、资源、项目配置和导出输入必须零差异。核对通过后再报告同步成功。

在发布记录中保留游戏提交号、远端主分支提交号、版本、itch 构建号和 Actions 链接，注明实际验证范围。需要核验网页资源时，用对应发布任务的 Web 清单比对线上 PCK、WASM 和 JS。另一次本地导出的哈希不能代替发布清单。分别说明浏览器和真机是否试玩。GitHub 构建产物默认保留 30 天。

## 历史发布记录

旧任务链接仅供追溯。以后按上面的 Rogge 独立流程发布。

### 2026-12-28 天穹召唤套装

网页版 **20261228-154200**，HTML 通道构建号 **2931692**，游戏源码 [bc1e411](https://github.com/wyb969/Rogge/commit/bc1e41119f6c078693215be30caa5bc9c6866bb3)。迁移后 [Rogge 独立构建](https://github.com/wyb969/Rogge/actions/runs/52259053166) 的 86 组检查通过，[只读核验](https://github.com/wyb969/Rogge/actions/runs/52262447025) 确认线上构建，未重新上传。

2026-12-13 版本 **20261213-234146** 对应 build **2698740**，源码 `5ee0bcc`。重制六关、首领、主菜单、锻造与胜负音乐，区分武器命中、护盾与场地伤害，锻造落锤音画同步。75 组导出包检查通过，线上 JS、WASM 和 PCK 与发布清单一致。[发布任务](https://github.com/wyb969/PixelFishing/actions/runs/49129529383) · [只读核验](https://github.com/wyb969/PixelFishing/actions/runs/49130113548) · [验证记录](validation/itch-sound-20261213-234146.json)。

### 2026-12-13 移除口袋套装

2026-12-13 版本 **20261213-223004** 对应 build **2698014**，源码 `5c9c0e6`。移除缩小灯、空气炮、放大灯和口袋套装后，卡池共有 37 张。68 组导出包检查通过，公开版 JS、WASM 和 PCK 与发布清单一致。[发布任务](https://github.com/wyb969/PixelFishing/actions/runs/49121874685) · [只读核验](https://github.com/wyb969/PixelFishing/actions/runs/49122332096) · [验证记录](validation/itch-pool-20261213-223004.json)。

### 2026-12-13 通关奖励四选一

2026-12-13 网页版 **20261213-222117** 已更新至原 HTML 通道的 build **2697937**，源码 `d84d59f`。这次上线了通关奖励四选一、卡池调整、近战装备和地表修复。68 组导出包检查通过。线上 JS、WASM、PCK 与发布清单一致。[发布任务](https://github.com/wyb969/PixelFishing/actions/runs/49121059086) · [只读核验](https://github.com/wyb969/PixelFishing/actions/runs/49121502568) · [验证记录](validation/itch-rewards-20261213-222117.json)。

### 2026-12-13 像素画面与战斗反馈

网页版 **20261213-124319** 使用 build **2693419**，源码 `d47f6bb`。[验证记录](validation/itch-pixel-20261213-124319.json)。

### 2026-11-19 锻造音频

itch 网页版 **20261119-190641** 由源码 `ffb0336` 构建，当时的 HTML 通道 build 为 **2436615**。36 组 Web 导出包回归通过；线上 JS、WASM、PCK 与构建清单逐项一致。[发布任务](https://github.com/wyb969/PixelFishing/actions/runs/44513492230) · [核验记录](validation/itch-forge-audio-20261119-190641.json)。

### 锻造拖拽与手形指针

itch 网页版 **20261119-185039** 已切换到原 HTML 通道的 build **2436485**，游戏源码 `d95f6a2`。[发布任务](https://github.com/wyb969/PixelFishing/actions/runs/44510280383)的 36 组检查通过，[通道核验](https://github.com/wyb969/PixelFishing/actions/runs/44510682603)确认为当前版本。公开页面返回的 JS、WASM、PCK 与构建清单逐项匹配。 [下载 Web 包与日志](https://github.com/wyb969/PixelFishing/actions/runs/44510280383/artifacts/14524335068)。

### 2026-11-19 锻造系统发布

2026-11-19 发布 **20261119-174407**，内容为卡片品质、关后锻造及练习补给，游戏源码为 `ff57983`。原网页通道的 itch build 为 **2436221**。[发布任务](https://github.com/wyb969/PixelFishing/actions/runs/44502957016)通过 36 组检查，[通道核验](https://github.com/wyb969/PixelFishing/actions/runs/44503494998)确认该版本为当前构建。 下载方式见[构建包和验证日志](https://github.com/wyb969/PixelFishing/actions/runs/44502957016/artifacts/14518286582)。另有锻造流程、战斗数值与拖拽/补给三组测试。

### 2026-11-19 早期发布

2026-11-19 发布 **`20261119-103149`**。master 源码 `b10a0eb4599719fa7c8fb5635845848822a03c6e` 包含四位可选角色、逐关主题怪物及八套精细 Boss 动作。[发布任务](https://github.com/wyb969/PixelFishing/actions/runs/44447222306)通过 33 项 Web PCK 检查，并产出[可下载的 Web 包和验证日志](https://github.com/wyb969/PixelFishing/actions/runs/44447222306/artifacts/14494321532)。[通道检查](https://github.com/wyb969/PixelFishing/actions/runs/44447598120)确认原 HTML 通道的 build **2433648** 已完成，待处理队列为空。

### 2026-11-16 发布

2026-11-16已发布 **`20261116-202250`**，master源码 `372b8f5be5ffee9f6d455c46ce62a98abf99fb27` / [PR #31](https://github.com/wyb969/Rogge/pull/31)，build **2404997**。29项实际PCK检查和1100键翻译审计通过；[发布](https://github.com/wyb969/PixelFishing/actions/runs/43866453557)与[只读通道核验](https://github.com/wyb969/PixelFishing/actions/runs/43866959069)成功。原html通道completed/current，无pending；主页实际新iframe的PCK/WASM/JS与CI清单哈希一致。没有本轮浏览器/Safari交互实测。证据：`validation/itch-release-20261116-202250.json`，构件14226091335保留到2026-12-16。

### 2026-11-12 发布

2026-11-12已发布 **`20261112-230737`**，源码master `c51afeccba095ea1abcdbfcc51c0f71edbd93862`，build **2366099**。24项实际PCK检查通过，[发布任务](https://github.com/wyb969/PixelFishing/actions/runs/43245465358)成功；[只读核验](https://github.com/wyb969/PixelFishing/actions/runs/43245971065)确认completed/current、无pending。主页HTTP200，实际iframe的PCK/WASM/JS哈希与Actions清单一致；Chromium实际托管入口的Debug/受击/移动/Dash/Home检查通过。没有Safari真机或全流程结论。报告：`validation/itch-release-20261112-230737.json`、`validation/itch-readiness-20261112-230737.json`、`validation/itch-live-20261112-230737.json`。

第一次发布尝试被木头人检查过时的“必须在Debug首页”断言阻止，未上传；PR #12让检查定位按钮实际页，最终24项全过。不要跳过失败检查或为了测试改变按钮排序。HTML提取可能在Butler completed之后仍返回extracting；等待主页实际`load_url`响应，再核验其中的iframe，不猜CDN路径。itch会在HTML尾部加入自己的`htmlgame.js`，因此HTML整体哈希可能不同；仍需核对原始内容/资源配置，PCK/WASM/JS则必须逐字匹配CI。

主页限流时，可使用同一独立分支的 `.github/workflows/verify-rogge-itch.yml`：更新EXPECTED_BUILD/EXPECTED_VERSION并提交该文件，只运行Butler status等待当前head，不重新打包、测试或上传。它同样仅使用Actions Secret。此通道检查不能替代真实iframe/资源核验。

### 历史发布

2026-11-09已发布 **`20261109-192900`**，源码master `d9855b1`，build **2339462**。17项PCK检查通过，[发布任务](https://github.com/wyb969/PixelFishing/actions/runs/42609961711)成功；[只读通道核验](https://github.com/wyb969/PixelFishing/actions/runs/42610504578)确认该版本已是completed的head。主页HTTP429，**线上iframe及资源哈希尚未核验**；详见 `validation/itch-release-20261109-192900.json`、`validation/itch-readiness-20261109-192900.json` 与 `validation/itch-live-20261109-192900.json`。

2026-11-06已发布 `20261106-182118`，build `2312775`。Actions run `42213352444` 的10项PCK检查通过，线上三项资源哈希与CI清单一致。报告见 `validation/itch-release-20261106-182118.json` 和 `validation/itch-live-20261106-182118.json`。
