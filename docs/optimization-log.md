# 优化迭代记录（feat/doubao-work）

这个分支是「吃法」客户端的长期优化工作分支，所有迭代都追加到这个 PR 里，不再另开 PR。
每次改动在下方表格登记一行，验收结论以 owner 的确认结果为准。

## 验收方式

| 载体 | 怎么看 | 能验什么 | 不能验什么 |
| --- | --- | --- | --- |
| Web 包（`flutter build web`） | 浏览器打开，秒级迭代 | 布局、交互、动效、空/错误态 | 相机拍摄、真机手势、性能、SafeArea |
| Debug APK（CI 产物） | Actions → Artifacts 下载安装 | 全链路，包括原生相机与安装升级 | — |

节奏建议：Web 包连续调 3–4 轮，推一次分支装 APK 做真机确认，不要攒到最后一轮才上真机。

## 迭代记录

| 轮次 | 改动 | 验收载体 | 结论 |
| --- | --- | --- | --- |
| 0 | 建立工作分支与记录文件 | — | — |

## 候选优化项（来自首次代码通读，优先级待定）

- 今日热量预算 `consumedKcal` 目前是硬编码常量（`HomeShell` / `CapturePage` 默认 820），未按当天 posts 聚合。
- 蛋白质/碳水/脂肪由 `sampleNutritionForPhoto()` 按 `photo.id` 哈希推导，属占位数据；根因是契约里 `llmResults` 只有 `name` + `calories`。
- 三个 API 客户端的 HTTP 请求均未设置超时，弱网下只能停在 loading。
- `capture_page` / `team_page` / `feed_page` 单文件 1000+ 行，状态、网络、动画、绘制混在同一个 `State` 内，与 `AGENTS.md` 的分层要求不一致。
- 全量中文字符串硬编码在 widget 内，无 i18n 层。
- Web 端会话落在 `localStorage`；API 客户端以 token 作为缓存 key，无 refresh 机制。
