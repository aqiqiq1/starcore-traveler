# DLC 局部音效电平回落到基础关 (2026-12-05)

所有 local SFX 播放器增益统一比旧表低 6 dB。Boss 曲保持 `-6 dB` 不变。
基础关 SFX 最终峰值约 `-9 ~ -13 dBFS`；本表让 DLC 不再高出 6–9 dB。

## Rift workshop (`dlc/rift_workshop/rift_audio.gd`)

| 事件 | 播放器 | 旧增益 | 新增益 |
| --- | --- | ---: | ---: |
| 换相 / inversion | Inversion | 0 dB | -6 dB |
| 光桥成形 | Bridge (solid) | -2 dB | -8 dB |
| 光桥消散 | Bridge (gone) | -4 dB | -10 dB |
| 章节完成 | Complete | 0 dB | -6 dB |
| 镜像横扫命中 | Slam | -4 dB | -10 dB |
| Q 被锁拒绝 | Deny | -6 dB | -12 dB |
| 战败提示 | Defeat | -2 dB | -8 dB |
| Boss 曲 | Music | -6 dB | -6 dB（不动） |

## Star loom (`dlc/star_loom/loom_audio.gd`)

| 事件 | 播放器 | 旧增益 | 新增益 |
| --- | --- | ---: | ---: |
| 节点受击 | NodeHit | 0 dB | -6 dB |
| 浮灵弹 | Bullet | -8 dB | -14 dB |
| 节点破碎 | NodeBreak | 0 dB | -6 dB |
| 核心受击 | CoreHit | 0 dB | -6 dB |
| 核心暴露 | CoreExposed | 0 dB | -6 dB |
| Q 拒绝 | Deny | -3 dB | -9 dB |
| 攻击预警 | Telegraph | -2 dB | -8 dB |
| 横扫 | Sweep | 0 dB | -6 dB |
| 召唤浮灵 | Summon | 0 dB | -6 dB |
| 地面火 | Fire | 0 dB | -6 dB |
| 齿轮 | Gear | 0 dB | -6 dB |
| 阶段切换 | Stage | 0 dB | -6 dB |
| 章节完成 | Complete | 0 dB | -6 dB |
| Boss 曲 | Music | -6 dB | -6 dB（不动） |

验证：`dlc/audit_20261205/tests/audio_level_test.tscn`（23 checks，0 failures）。
