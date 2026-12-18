# 酒诡修改器 · macOS

[English](README.md) · [Steam 商店](https://store.steampowered.com/app/4150720/)

给通过 Sikarugir/Wine 运行《酒鬼女神的酒诡》的玩家用的单机修改器。可以在关键选择前备份存档，探索不同结局，也可以跳过部分地狱挑战场次。

| 功能 | 说明 |
| --- | --- |
| 生命、金币 | 生命超过原上限时会同步提高上限。 |
| 我的醉酒度、酒量上限 | 醉酒度必须低于上限。 |
| 对手醉酒度 | 点「上限−1」让对手只差一点就醉倒。 |
| 挑战轮数 | 仅限地狱 99 场挑战。可设为 1～99，界面会区分当前场和下一场。 |

## 编译与运行

需要 macOS 14 或更新版本和 Xcode 命令行工具。请用自己的 Steam 游戏副本，按 [Sikarugir 项目说明](https://github.com/DALLI-KAKTUS/drunken-goddess-reflux-macOS) 安装。修改器会在 `~/Applications/Sikarugir/PUKEY GODDESS SHOT TRICK.app` 查找游戏。其他路径和 CrossOver 容器未经测试。

```sh
git clone https://github.com/rryuliu/pukey-goddess-trainer-macos.git
cd pukey-goddess-trainer-macos
app="$(./build.sh)" && open "$app"
```

编译产物放在临时目录，可自行复制到「应用程序」。系统首选语言为中文时默认显示中文，其他语言默认显示英文。退出修改器后，在同一个终端窗口运行下列任一命令即可临时指定语言。

```sh
open "$app" --args -trainerLanguage zh
# 或者
open "$app" --args -trainerLanguage en
```

## 使用方法

1. 进入游戏并读档。修改器会读写正在运行的游戏进程，编译时使用本地临时签名和调试权限。macOS 可能提示授权，请先检查源码。
2. 按 Esc 暂停，点「备份存档」。备份目录为 `~/Documents/PUKEY-GODDESS-Backups/`，包含最近落盘的游戏存档、系统存档和已有的挑战存档，不含尚未保存的战斗操作。
3. 点快捷按钮或输入数字后点「设定」。相关状态未变化时可以撤销上一次操作。游戏记分牌可能延迟刷新，浮窗可提示双方读数差异。
4. 想直接打最后一场，可在两场之间等到界面显示「挑战 · 下一场」时点 **99**。改轮数前会自动备份。跳场可能影响进度，无法保证解锁结局。

## 兼容性

仅支持[英文说明](README.md#compatibility-and-tests)中列出的 Windows 游戏版本，那里也提供了双语离线测试命令。游戏更新可能改变内存布局，请保留 SHA-256 校验。

个人非官方项目，采用 [MIT 许可证](LICENSE)。不包含游戏文件或个人存档，不承诺跟进后续游戏版本。
