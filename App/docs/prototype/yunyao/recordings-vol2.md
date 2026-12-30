# 云遥 · 第二卷离线声景

六辑各四首，单次播放合计 24 分钟。曲目、短文案和封面见 [island_series.dart](../../../apps/healing_tabs/lib/features/tabs/home/island_series.dart)。音频在 [assets/sounds](../../../apps/healing_tabs/assets/sounds/) 下，文件名为 `yunyao_v2_<编号>.m4a`。

## 录音来源与授权

本卷使用工程内的 39 份 [Moodist 环境录音](../../../apps/healing_tabs/lib/data/moodist_sound_catalog.dart)，没有新增音乐或下载外部声音。下表每个素材名加上 `moodist_` 前缀即可找到同目录中的源文件。每首使用三至四个声源，24 首使用的声源组合各不相同，且均与[第一卷](recordings.md)的 16 组不同。

**商用授权仍待逐条核验。** [工程中的 MIT 许可](../../../apps/healing_tabs/assets/sounds/MOODIST_LICENSE.txt)只记录了 MAZE 的软件许可。第一卷列有 [Moodist 第三方素材说明](https://github.com/remvze/moodist#third-party-assets)，本地缺少将录音与原始作者、来源页及具体许可版本逐一对应的凭证。发行前需补齐原始页面、作者、取得日期和许可记录，分别核实原声播放、混音和离线打包的使用范围。无法核实的素材应替换并重制对应曲目。24 张封面均复用项目图片，图像授权需另行核对。

## 编排与测量

- 持续的底声在循环处做等功率交叉淡化。近处的响声按场景分时进入，例如《清晨站台》的列车经过后留下鸟鸣，《雨脚渐疏》的鸟鸣在雨声渐弱时才响起。各层分别调整频段、左右声像和增益，收低突出的瞬时峰值。
- 每首均为 60 秒、双声道、32 kHz、AAC-LC，编码目标 96 kb/s，合计 17,565,317 字节。用 FFmpeg 9.0 解码成品并以 EBU R128 测量，下表列出综合响度、真峰值和响度范围。
- 每首每声道正好解码出 1,920,000 个采样点。逐秒检查均有信号。每个声道首尾采样差的绝对值除以该声道相邻采样差的均方根，最大值为 1.067。此项只测文件接缝，设备上的连续循环还取决于播放器对 AAC 编码延迟的处理。
- [功能测试](../../../apps/healing_tabs/test/island_series_test.dart)覆盖专辑曲序与离线解析、收藏与最近播放的恢复、封面及音频资源、时长和体积。

| 辑 | 曲名 | 编号 | 混音来源 | 综合响度 LUFS | 真峰值 dBTP | 响度范围 LU |
|---|---|---|---|---:|---:|---:|
| 田野 | 花间访客 | orchard | `nature_wind-in-trees.mp3`、`animals_birds.mp3`、`animals_beehive.mp3` | -24.5 | -13.1 | 3.8 |
| 田野 | 篱下晨光 | farm | `nature_wind.mp3`、`nature_jungle.mp3`、`animals_chickens.mp3`、`animals_birds.mp3` | -24.9 | -12.0 | 3.4 |
| 田野 | 坡上羊群 | pasture | `nature_wind.mp3`、`animals_crickets.mp3`、`animals_sheep.mp3`、`animals_birds.mp3` | -24.9 | -11.8 | 3.9 |
| 田野 | 牛过浅滩 | ford | `nature_river.mp3`、`nature_wind-in-trees.mp3`、`animals_cows.mp3`、`nature_droplets.mp3` | -24.6 | -10.2 | 2.0 |
| 听雨 | 伞下慢行 | umbrella | `rain_rain-on-umbrella.mp3`、`rain_light-rain.mp3`、`nature_walk-on-gravel.mp3` | -25.5 | -9.9 | 2.1 |
| 听雨 | 芭蕉小院 | canopy | `rain_rain-on-leaves.mp3`、`nature_wind-in-trees.mp3`、`rain_heavy-rain.mp3`、`nature_droplets.mp3` | -25.7 | -8.2 | 3.0 |
| 听雨 | 远山有雷 | storm | `rain_rain-on-window.mp3`、`rain_heavy-rain.mp3`、`rain_thunder.mp3` | -25.8 | -10.7 | 2.3 |
| 听雨 | 雨脚渐疏 | shower | `rain_light-rain.mp3`、`rain_rain-on-leaves.mp3`、`animals_birds.mp3`、`nature_droplets.mp3` | -25.5 | -8.1 | 4.1 |
| 远行 | 清晨站台 | platform | `nature_wind-in-trees.mp3`、`animals_birds.mp3`、`transport_train.mp3`、`nature_walk-on-gravel.mp3` | -24.8 | -11.9 | 3.9 |
| 远行 | 沿海公路 | coast | `urban_road.mp3`、`nature_waves.mp3`、`rain_rain-on-car-roof.mp3`、`things_windshield-wipers.mp3` | -25.1 | -10.2 | 5.4 |
| 远行 | 白帆出港 | sails | `transport_sailboat.mp3`、`transport_rowing-boat.mp3`、`animals_seagulls.mp3`、`nature_waves.mp3` | -25.0 | -8.5 | 6.2 |
| 远行 | 珊瑚浅湾 | reef | `places_underwater.mp3`、`nature_waves.mp3`、`things_bubbles.mp3` | -25.1 | -11.9 | 2.5 |
| 小憩 | 松风煮水 | kettle | `nature_wind-in-trees.mp3`、`nature_campfire.mp3`、`things_boiling-water.mp3` | -26.2 | -10.3 | 4.1 |
| 小憩 | 廊下午睡 | porch | `things_ceiling-fan.mp3`、`nature_wind-in-trees.mp3`、`animals_birds.mp3` | -26.5 | -15.3 | 2.0 |
| 小憩 | 老屋慢钟 | pendulum | `rain_rain-on-window.mp3`、`things_clock.mp3`、`rain_light-rain.mp3`、`nature_wind.mp3` | -26.4 | -12.8 | 1.4 |
| 小憩 | 炉边小坐 | embers | `nature_campfire.mp3`、`nature_wind.mp3`、`nature_howling-wind.mp3` | -26.9 | -9.3 | 4.1 |
| 入山 | 山道碎石 | gravel | `nature_wind-in-trees.mp3`、`nature_river.mp3`、`nature_walk-on-gravel.mp3` | -26.1 | -11.9 | 2.4 |
| 入山 | 空谷回声 | grove | `nature_jungle.mp3`、`nature_wind.mp3`、`animals_woodpecker.mp3`、`animals_birds.mp3` | -26.5 | -12.5 | 2.1 |
| 入山 | 瀑下青石 | falls | `nature_waterfall.mp3`、`nature_river.mp3`、`nature_droplets.mp3` | -26.3 | -13.7 | 0.8 |
| 入山 | 云上松涛 | ridge | `nature_wind-in-trees.mp3`、`nature_wind.mp3`、`nature_howling-wind.mp3` | -26.0 | -13.1 | 2.2 |
| 暮野 | 林间薄暮 | dusk | `nature_wind-in-trees.mp3`、`places_night-village.mp3`、`animals_crows.mp3`、`animals_crickets.mp3` | -27.7 | -15.1 | 2.1 |
| 暮野 | 村口灯火 | lantern | `places_night-village.mp3`、`nature_wind.mp3`、`animals_frog.mp3` | -27.8 | -13.7 | 3.9 |
| 暮野 | 月落深林 | owl | `nature_wind-in-trees.mp3`、`animals_crickets.mp3`、`animals_owl.mp3` | -27.7 | -16.3 | 2.1 |
| 暮野 | 草间星河 | stars | `animals_crickets.mp3`、`nature_wind.mp3`、`nature_river.mp3` | -27.9 | -14.7 | 2.3 |
