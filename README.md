---
AIGC:
    Label: "1"
    ContentProducer: 001191440300708461136T1XGW3
    ProduceID: 491d584abbfc91e3a297396456fcb55e_1d54c4e4fb2911f18882525400075d61
    ReservedCode1: f+qmRK6BIN1jXeJnM1u695xmkNGBNnp/OiCJSteeXqo47EhGq3pc4jUpyMaiUWzdHrBoS+LDhVblE4UgU8N5oNqlcFNayl4/iDDrqOo6Rlnqc11i1nOxmqH/A1zlqp1Pj4Q99Em5BeZDA8w5NPP/+Rt5UhD/E2S+iBKupQiwI6tPbLtfj6kptaUgamI=
    ContentPropagator: 001191440300708461136T1XGW3
    PropagateID: 491d584abbfc91e3a297396456fcb55e_1d54c4e4fb2911f18882525400075d61
    ReservedCode2: f+qmRK6BIN1jXeJnM1u695xmkNGBNnp/OiCJSteeXqo47EhGq3pc4jUpyMaiUWzdHrBoS+LDhVblE4UgU8N5oNqlcFNayl4/iDDrqOo6Rlnqc11i1nOxmqH/A1zlqp1Pj4Q99Em5BeZDA8w5NPP/+Rt5UhD/E2S+iBKupQiwI6tPbLtfj6kptaUgamI=
---

# 星河圣诞树（galaxy_christmas_tree）

纯代码绘制的粒子星河圣诞树主题，参考网页作品 `galaxy-christmas-tree`（作者 zwxll）的建模与动画思路，在车机 HotTheme 纯绘制环境中重新实现。

- 主题 id：`galaxy_christmas_tree`
- 版本：0.2.7
- 入口：`drawGalaxyTreeTheme`（canvas, powerFX, reactiveFX, s）
- 氮气入口：`drawGalaxyTreeNitro`（canvas, ctx: NitroEffectContext）
- 素材：无（`assets: []`），零贴图、零字体文件、零音频
- 依赖：仅 `import Foundation`

## v0.2.7 修复

实机导入报错：`第 810 行运行错误：宿主对象不包含属性 .gear`。

宿主的 `TelemetrySnapshot` 不是普通 Swift 结构体，热载环境下属性访问走**名字查表**（`FluxHostBindings.swift` 的 `case .telemetry(let s)` 白名单），表里没有的名字会在运行期直接抛错，本地沙盒 `hostenv.py` 属性更宽，故未暴露。三处越界写法与改法：

| 位置 | 原写法 | 宿主真实字段 | v0.2.7 改法 |
| --- | --- | --- | --- |
| 第 810 行 停车判定 | `s.gear == "P"` | 无 `.gear`，只有 `s.vehicleGear.label` | `s.vehicleGear.label == "P"` |
| 第 556 行 电量 HUD | `s.batteryPercent` | 无 `.batteryPercent`，只有 `s.vehicleBatteryPercent`（可空） | 取 `s.vehicleBatteryPercent`，为 nil 时显示 `--` |
| 第 837 行 氮气判定 | `s.nitro.active` | `nitroReading` 只有 `.isActive` | `s.nitro.isActive` |

同时在 `check_theme.py` 增补 `check_host_props`：直接解析 `src/HotTheme/FluxHostBindings.swift` 的属性白名单，静态核验源码里所有 `s.*`、`s.nitro.*`、`s.vehicleGear.*` 访问，杜绝此类"沙盒能跑、实机报错"的漏检。

## v0.2.6 修复

实机导入报错：`第 538 行编译错误：调用 DashCanvas.drawText 缺少必填参数 weight`。

宿主 `drawText` 签名为 `drawText(text, x, y, size, weight, color, align, monoDigits, glowColor, skew, kern, strokeColor, strokeWidthPercent)`，其中 `weight` 无默认值、属编译期必填。v0.2.5 的 7 处 `drawText` 调用全部省略了它，本地解释器对缺参不报错，故未暴露。v0.2.6 按字形层级补齐：速度数字 `.heavy`、`km/h` `.medium`、电量与档位 `.bold`、祝福语主行 `.heavy` / 副行 `.bold`、`NITRO` `.semibold`。

## v0.2.5 修复

实机导入报错：`第912行编译错误：氮气入口函数 drawGalaxyTreeNitro 必须接受2个参数 (canvas, ctx)`。

v0.2.4 的氮气入口误写成与主入口相同的四参数形态（canvas, powerFX, reactiveFX, s），宿主对 `nitroEntry` 只认 `(canvas, ctx: NitroEffectContext)`，故编译期即被拒。v0.2.5 改为二参数签名，辉光与 NITRO 文字改由 `ctx.fx.activeMix / takeoverMix / strobeMix` 驱动，并补 `level <= 0.01` 早退。

## 画面构成

| 层 | 内容 |
| --- | --- |
| 夜空 | 纵向渐变深蓝底 + 两处低成本径向辉光 |
| 背景星辰 | 缓慢闪烁的远景光点 |
| 地面星盘 | 同心环 + 四螺旋臂，作为树的底座光圈 |
| 主螺旋带 | 暖金连续光带（`drawLine` 逐段相连，非离散点） |
| 副螺旋带 | 青蓝细带，与主带反向错相缠绕 |
| 亮边层 | 沿主螺旋内缘的高亮光点 |
| 流苏 / 体积层 | 稀疏填充点，提供锥体纵深与蓬松感 |
| 装饰球 | 沿螺旋分布的高亮球体，带辉光 |
| 顶星 | 十字星芒 + 径向辉光 |
| 飘雪 | 前景缓落雪花 |
| HUD | 左下速度 + 右下电量、档位 |

## 交互与触发

| 行为 | 触发条件 | 说明 |
| --- | --- | --- |
| 开屏生长动画 | 主题启动后 3.6s 内 | 粒子自底向上浮现，先半径 1.42 倍扩散再收拢归位，伴随亮度脉冲 |
| 自动缓慢自转 | 常驻 | 相机 yaw 匀速推进 |
| 星云散开 | 氮气激活 / `powerFX.activeMix > 0.25` / 时速 > 46 km/h | `morph` 平滑过渡，粒子径向散开、上下浮动、螺旋解构，光带变细变淡 |
| 烟花秀 | P 档且车速 < 1 km/h 持续 1.5s，每次停车一放 | 总时长约 11.8s |

## 烟花秀时间线

| 时间段 | 内容 |
| --- | --- |
| 0 – 3.3s | 画面压暗，粒子重排为 7 段光绘数字 3 → 2 → 1 |
| 3.34s – 8.6s | 左右两侧交替小礼花，每 0.52s 一发，共 8 发，多色（金橙 / 珊瑚 / 粉红 / 蓝紫） |
| 7.9s – 9.8s | 中央主礼花绽放，取主题 accent 色，带双层尾迹与中心辉光 |
| 8.2s – 11.0s | 祝福语浮出：`Merry Christmas` / `ALWAYS  BRIGHT` |
| 11.8s | 收尾，回落至聚合态 |

## 性能预算

本地 FluxRuntime 同构模拟器实测（480×272，30fps）：

| 场景 | 峰值指令 / 帧 | 余量 |
| --- | --- | --- |
| 常驻树态 | 约 40 万 | 约 33% |
| 散开态 | 470,356 | 21.6% |
| 烟花秀全程（380 帧） | 425,344 | 29.1% |

上限 600,000 指令/帧、8,192 draw calls、0.25s 帧超时。全部帧通过，无拦截。

## 实现要点

1. **确定性伪随机**：全部用 `dSin(i * seed)` 序列生成抖动，不用随机数，保证帧间稳定与可复现。
2. **单粒单次三角**：每个粒子只做一次三角函数抖动，避免重复哈希导致指令爆炸（首版 v001 即因哈希过密在第 34 帧撞上 600,001 上限）。
3. **丝带用线段而非点**：主螺旋用隔点采样后 `drawLine` 相连，16 段连线即可读出连续光带，比密集点阵省一个数量级。
4. **单参数 smoothstep**：运行时 `smoothstep(t)` 只有一个参数，需自行封装 `gtSstep(e0, e1, x)`。
5. **不使用 `weight:` 参数**：`drawText` 传 `weight:` 在部分环境会整段不绘制（本地模拟器实测 0 像素），故全部文字改用字号与 `glowColor` 表现粗细。
6. **祝福语避免中文**：字体缺失环境会渲染成方框，改用英文。
7. **氮气入口签名固定为二参数**：`nitroEntry` 只接受 `(canvas, ctx: NitroEffectContext)`，写成主入口的四参数形态会在宿主编译期直接报错。本地跑图只调主入口，故另设静态检查脚本 `check_theme.py` 专门核验入口签名。

## 版权与致谢

构图、螺旋树模型与开屏 / 散开 / 烟花三段节奏参考自网页作品：

- 在线体验：https://zwxll.github.io/galaxy-christmas-tree/
- 源码：https://github.com/zwxll/galaxy-christmas-tree

本主题为纯绘制层面的重新实现，未复用其任何代码、贴图或音频素材；若二次分发请保留上述署名。
*（内容由AI生成，仅供参考）*
