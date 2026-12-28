# ROGGE itch 发布流程

[试玩页](https://ybwangrogger.itch.io/rogue-white) · [发布操作说明](../publishing/rogge/README.md) · [Rogge Actions](https://github.com/wyb969/Rogge/actions)

本分支是 Rogge 的独立发布入口。构建和只读核验均在 `wyb969/Rogge` 的 `automation/rogge-itch-release` 分支执行。以后使用本分支的操作说明。历史记录中的旧工作流链接仅供追溯。

## 当前版本

2026-12-28 天穹召唤套装，网页版 **20261228-154200**，HTML 通道 build **2931692**，源码 [bc1e411](https://github.com/wyb969/Rogge/commit/bc1e41119f6c078693215be30caa5bc9c6866bb3)。迁移流程不改变线上构建。检查清单见 [checks.txt](../publishing/rogge/checks.txt)，包含召唤卡、天穹抓取、心魔装备和流程等 86 组。

## 发布记录要求

记录源码、版本、构建编号、验证结果与实际覆盖范围。检查线上文件时，使用对应发布任务的 Web 清单比对，不能用另一次本地导出的 PCK 哈希替代。网页试玩和真机测试需单独记录。

## 历史发布记录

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
