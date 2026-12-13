# Balatro Archive Browser

账本浏览器是 Balatro 的交易查询界面。它把记录器保存的实际交易和使用记录汇总成卡牌网格，方便查看常买的牌，也能追到某一局的某个盲注。

## 功能

- **概览**和**按底注 → 合计**都可以点「切换卡组」，在三列列表中直接选择牌组。每页显示 15 个卡组，点「全部卡组」清除筛选。
- **概览**在卡组按钮右侧显示所选卡组的记录总数和局数。选择小丑、塔罗、星球、幻灵、优惠券、补充包等类别后，可查看该类的牌种数和记录数。卡牌按次数从高到低排列，找不到卡图时显示名称和次数。
- **按底注**可选一局查看，也可跨局汇总，并按卡组筛选。
- 统计口径沿用记录器。小丑和幻灵统计购买，塔罗和星球统计使用，优惠券统计兑换，补充包统计打开。商店报价与卡包候选可在对局历史的盲注明细里查看。[对局历史](https://github.com/haotiangod/BalatroRunArchive)

## 安装

1. 安装 Lovely 和 Balatro Archive Recorder **1.0.1 或以上**。Windows 上使用 Lovely 0.10.0 测试，Steamodded 可选。[Lovely](https://github.com/ethangreen-dev/lovely-injector/releases) · [对局记录器](https://github.com/haotiangod/BalatroArchiveRecorder)
2. 解压发布页的安装包，将 `BalatroArchiveBrowser` 文件夹放入 `%APPDATA%\Balatro\Mods`，确认文件夹内能直接找到 `lovely.toml`。[账本下载](https://github.com/haotiangod/BalatroArchiveBrowser/releases/latest)
3. 重启游戏，在选项菜单选择「账本浏览器」，也可以按 `B` 打开。

对局历史是可选界面。想同时安装记录器、对局历史和账本，可以使用整合包。[三个模组整合包](https://github.com/haotiangod/BalatroRunArchive/releases/latest)

## 数据与常见问题

- 账本读取当前档位的档案。切换档位后，统计随之切换。切换卡组和翻页复用同一份汇总。若有对局报告无法读取，概览会提示缺失的局数。
- 对于早期档案，概览会补计整局日志中的交易，并按底注、动作、卡牌类别、卡牌标识和可用的盲注名逐条去重。早期整局日志最多保留 80 条事件，已被覆盖的事件无法恢复。缺少盲注名时，重复交易的匹配有一定误差。按底注页只统计盲注明细中的交易，两页合计可能有差异。
- 刚安装且当前档位没有记录时，先开始一局并完成一笔交易。若 `B` 与其他模组的快捷键重叠，可从选项菜单进入。
- 反馈问题时，请附上游戏、Lovely、账本与记录器的版本、已启用的相关模组，以及出现问题的界面和复现步骤。[提交 Issue](https://github.com/haotiangod/BalatroArchiveBrowser/issues)

## 开发与许可

账本由 tinycat 开发，从原对局历史仓库拆出。界面位于 `BalatroArchiveBrowser/browser.lua`，通过 `BalatroArchiveRecorder.api` v2 读取报告和盲注明细，并调用记录器的交易分类接口。[拆分前的源码与历史](https://github.com/haotiangod/BalatroRunArchive/tree/45f870680743697d04af1e1fb8038f115580ef8b/BalatroArchiveBrowser) · [记录器 API](https://github.com/haotiangod/BalatroArchiveRecorder#开发与接入)

项目采用 GPL-3.0。[完整许可证](LICENSE)
