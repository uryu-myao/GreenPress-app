# GreenPress（植物光照管家）

用 iPhone 测量家里每个位置的光照，换算成植物一天吃到的光（DLI），告诉你这盆植物放这里行不行、能养什么、什么时候该挪。

当前阶段：**阶段 0 · 技术验证**。目标是验证「前置摄像头 + 白纸」测光的精度能否做到照度计读数的 ±20% 以内。

## 开始

需要：Xcode 15 以上、iOS 17 以上的 iPhone（测光要用前置摄像头，模拟器上无法测）。

```bash
brew install xcodegen        # 只需装一次
xcodegen generate            # 根据 project.yml 生成 GreenPress.xcodeproj
open GreenPress.xcodeproj
```

Xcode 工程是生成出来的，不进 git。改工程设置请改 `project.yml`，再运行一次 `xcodegen generate`。

第一次在真机上运行前，在 Xcode 的 Signing & Capabilities 里选你的开发团队。

计算模块的单元测试：

```bash
cd Packages/LightKit && swift test
```

## 目录

```
App/                 SwiftUI app
  Models/            SwiftData 数据表（本地保存，之后接 iCloud 同步）
  Services/          测光（相机、陀螺仪）、植物库加载、CSV 导出
  Features/          光点首页、测光 demo、植物库
Packages/LightKit/   纯计算：单位换算、DLI、档位、太阳位置、全天曲线（带单元测试）
data/                植物库 JSON、生成脚本、数据来源
docs/decisions.md    技术决策记录
project.yml          XcodeGen 工程配置
```

## 测光 demo 怎么用

1. 打开「测光」标签，把手机屏幕朝上平放在要测的位置。
2. 把一张复印纸对折，盖住前置镜头。三项状态都打勾后点「开始测量」，退后一步避免挡光。
3. 有照度计的话，把它放在同一位置，读数填进「照度计读数」。
4. 测完的每条记录都可以导出 CSV。CSV 里的 `implied_k` 一列就是这台手机配这种纸的校准系数。

## 相关资料

- 产品规划报告：https://claude.ai/artifact/RfyhARzSrbmfNQk2FUoWyg
- 结构原型：https://claude.ai/artifact/AFTSd5hv7YD6cF5hHGrpzr
