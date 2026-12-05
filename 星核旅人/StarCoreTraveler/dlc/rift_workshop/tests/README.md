# 裂隙工坊测试

## 一键跑（headless）

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File dlc\rift_workshop\tests\run_all.ps1
```

覆盖：开场电影契约 `intro_test`、机制 `mechanics_test`（含星核入仓/拉出/复推与月门供电）、
双面镜 v2 `boss_v2_test`（3 格血/3 命/掉命重开当前形态/一次性补满/Game Over/镜像分身/
追踪镜光）、真实路线 `route_test`、隐藏返回镜面 `mirror_return_test`、UI 对齐
`parity_test`、打磨 `polish_test`、标题 `title_test`，本章 90 帧、本体三关 90 帧。

`mirror_return_test` 覆盖 2026-12-05 的隐藏关返回：完成页点击后镜面节点出现、0.3 s
淡入、0.35 s 走入、黑 alpha=1 才切场，以及 DLC3 检查点/两道门/青核恢复。
`title_test` 的章节页现在要求先写 `discovered_rift`：未发现时裂隙工坊行不出现；测试在检查前置解锁后调用 `mark_discovered`，再验证行可进入。两条真实隐藏入口/返回由 `dlc/hidden_levels_20261127/tests/hidden_levels_test.tscn` 覆盖。

## 双面镜 v2 截图

```powershell
D:/Godot/Godot_v4.7.2-stable_win64_console.exe --path . --position 60,60 `
  res://dlc/rift_workshop/tests/capture_boss_v2.tscn
```

输出到 `screenshots/rift_boss_v2_20261127/`：3 格血+3 心、镜像分身预警/释放、
追踪镜光蓄力/飞行、掉命重开后 2 心+满血、Game Over 页，共 7 张 640×360。
`boss_v2_test.log` 记录断言，`capture_boss_v2.log` 记录截图尺寸与光弹状态。

## 2026-12-05 双面镜分身 / 镜面返回截图

```powershell
D:/Godot/Godot_v4.7.2-stable_win64_console.exe --resolution 640x360 --path . `
  res://dlc/rift_workshop/tests/capture_rift_polish_20261205.tscn
```

输出到 `screenshots/rift_polish_20261205/`：分身预警、分身释放、完成页出口镜浮现、
走入+渐黑、回到 DLC3 城内，共 5 张 640×360。参考记录在同目录
`references/rift_polish_20261205/REF_POLISH_20261205.md`。

## 只能开窗跑

```powershell
D:/Godot/Godot_v4.7.2-stable_win64_console.exe --path . --position 60,60 res://dlc/rift_workshop/tests/capture_intro.tscn
D:/Godot/Godot_v4.7.2-stable_win64_console.exe --path . --position 60,60 res://dlc/rift_workshop/tests/capture_core_delivery_20261127.tscn
```

`capture_core_delivery_20261127` 输出到 `screenshots/rift_core_20261127/`：
未入仓、推入中、入仓亮起/门开、拉出关门、复推开门五张 640×360 主图，
每张附 3× 最近邻细节裁片。

## 截图

- `out/intro_eye_closed.png`：镜心仍是暗缝，链条在暗处。
- `out/intro_eye_opening.png`：镜面眼睑初开，瞳孔仍小。
- `out/intro_eye_open.png`：瞳孔放大，金/青面盘开始亮。
- `out/intro_plates_wave.png`：两面盘全亮，相位波扫过地面。

均为实际 640x360 渲染。镜框与两面盘使用本章 Boss 的现有精灵；眼睛、链条与相位波为程序化绘制。

## 单独的“缺场景”分支

`title_missing_test` 需要先把 `rift_workshop.tscn` 临时改名才能跑，**不在** `run_all` 里。
