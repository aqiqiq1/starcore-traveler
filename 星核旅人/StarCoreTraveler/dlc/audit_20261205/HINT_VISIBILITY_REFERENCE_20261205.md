# 左上角提示可读性参考 (2026-12-05)

对应本轮“左上黄字在天空/暗墙上读不清、快速连续时一闪而过”的修正。
只记录实际打开过的画面与明确可用的规则；未核看的动效不冒充。

## 实际打开的参考

1. **The Last of Us Part II 官方无障碍字幕截图**
   - 来源：PlayStation 官方无障碍页面
     <https://www.playstation.com/en-us/games/the-last-of-us-part-ii/accessibility/>
     图 `the-last-of-us-part-ii-accessibility-subtitles-en-12jan21`
   - 证据：`references/tlou2_subtitles_ref.jpg`（1200×675，静态截图）
   - 画面身份：游戏实机字幕，Ellie 蹲行穿过废弃建筑，底部一行字幕
     “WLF Soldier: This is dumb, we should be pushing in.”
   - 实际观察：字幕白字，后面有一条紧贴文字宽度的深色底，边缘是直的，
     没有描边或面板边框；在亮草地背景上对比明显。深色底并未覆盖整屏，
     只包住这一行。
   - 能借鉴：文字后面必须有局部暗底，且暗底只包文字、不占版面；
     文字本身保持高对比。
   - 不照搬：其**硬矩形边**正好是用户本轮明确否定的“黑条/面板”；
     字体、字号、底部位置和配色都不沿用。本作改为 4 px 端部渐隐 +
     上下轻羽化的软边，并且只在事件出现时存在。
   - 未核实：只看到静态截图，没有核对其字幕底的出现/消失连续帧；
     不声称复刻本作 0.15 s 动效来自该作。

2. **Scrim 渐变暗底设计规则（文字叠加场景）**
   - 来源：<https://uxdesign.cc/techniques-to-display-text-over-background-images-b089de1cc8bc>
     的公开摘要/镜像文本（2026-12-05 读取文字规则，未把文章配图当作游戏画面）
   - 实际读到的规则：半透明黑到透明的渐变 scrim 放在文字后方，
     比整块实色遮罩更不打断画面；40% 左右是常见起点，渐变应无缝。
   - 采用边界：只用“渐变、无硬边、只覆盖文字附近”的原则；
     不采用其网页排版、图片或具体透明度。最终数值按用户本轮给定：
     顶部 0.22→0、事件软底 0.45、18 px 高、端部 4 px 渐隐。

## 本轮实现边界

- 常驻“章节名 + 目标”**没有任何底板/矩形**；只有全屏顶部 26 px 的
  无边渐变压暗（y=0 alpha 0.22 → y=26 alpha 0）。
- 只有事件出现时，才在事件文字后生成软底：宽=文字宽+12 px、高 18 px、
  峰值 alpha 0.45、左右各 4 px 渐隐、上下各 4 px 轻羽化。
- 事件文字 12 px、1 px 深色描边不变；超过 360 px 用省略号裁剪。
- 未引入第三方像素、字体、配色或图片到运行资产；参考图只在
  `.gdignore` 证据目录。

## 证据

- 参考图：`dlc/audit_20261205/references/tlou2_subtitles_ref.jpg`
- 实拍：
  - `screenshots/hint_visibility_20261205/no_event_sky.png`
  - `screenshots/hint_visibility_20261205/event_soft_sky.png`
  - `screenshots/hint_visibility_20261205/event_long_clipped.png`（360 px 省略号）
  - `screenshots/hint_visibility_20261205/no_event_dark_wall.png`
  - `screenshots/hint_visibility_20261205/event_soft_dark_wall.png`
  - `screenshots/hint_visibility_20261205/event_seq_1.png`
  - `screenshots/hint_visibility_20261205/event_seq_2.png`
- 截图均为 640×360 实际渲染，error=0。
