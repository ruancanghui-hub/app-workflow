# 云遥 2.0 · 四辑离线声景

## 录音来源与发布核对

这 16 段为环境声混音，共使用项目中已有的 32 份 Moodist 素材，没有加入音乐或外部下载的录音。可沿仓库提交 `7714f41` 和 [原始素材目录](../../../apps/healing_tabs/lib/data/moodist_sound_catalog.dart) 核对工程内的文件。

**商用授权待逐项核验。** 工程内的 [MOODIST_LICENSE.txt](../../../apps/healing_tabs/assets/sounds/MOODIST_LICENSE.txt) 记录 MAZE 的 MIT 软件许可。[Moodist 的第三方素材说明](https://github.com/remvze/moodist#third-party-assets) 另列了 Pixabay Content License 和 CC0 两类声音许可。当前本地记录缺少每条录音对应的原始页面、作者与许可版本，无法据此确认这 32 份素材分别适用哪项许可。

公开发行前应逐条补齐素材页面、作者、取得日期和许可凭证，并核对原声单独播放、离线打包及新混音的使用范围。未能确认来源的素材需替换，并重新制作表中引用该素材的曲目。封面均复用现有图像，图像授权应单独核对。

## 曲目与素材对应

成品在 `apps/healing_tabs/assets/sounds/yunyao_<编号>.m4a`。下表来源列为同一目录内去掉 `moodist_` 前缀的完整文件名。重复使用的同一素材只列一次。封面路径、标题和短文案见 [island_editions.dart](../../../apps/healing_tabs/lib/features/tabs/home/island_editions.dart)。

| 辑 | 曲名 | 编号 | 混音来源 | 综合响度 LUFS | 真峰值 dBTP |
|---|---|---|---|---:|---:|
| 寻野 | 林间初醒 | dawn | `nature_wind-in-trees.mp3`、`nature_river.mp3`、`animals_birds.mp3`、`animals_woodpecker.mp3` | -24.6 | -13.2 |
| 寻野 | 苔径听泉 | moss | `nature_river.mp3`、`nature_waterfall.mp3`、`nature_droplets.mp3`、`nature_walk-on-leaves.mp3` | -24.7 | -12.2 |
| 寻野 | 海岬来信 | cape | `nature_waves.mp3`、`nature_wind.mp3`、`animals_seagulls.mp3`、`transport_sailboat.mp3` | -24.7 | -11.4 |
| 寻野 | 雪线足迹 | snow | `nature_wind.mp3`、`nature_howling-wind.mp3`、`nature_walk-in-snow.mp3`、`nature_wind-in-trees.mp3` | -24.8 | -11.5 |
| 独处 | 雨窗书页 | pages | `rain_rain-on-window.mp3`、`places_library.mp3`、`things_paper.mp3` | -25.7 | -13.3 |
| 独处 | 驶向山海 | train | `transport_inside-a-train.mp3`、`rain_rain-on-window.mp3`、`nature_wind.mp3`、`nature_waves.mp3` | -25.7 | -11.7 |
| 独处 | 壁炉手记 | hearth | `nature_campfire.mp3`、`places_library.mp3`、`things_paper.mp3`、`things_typewriter.mp3`、`nature_wind.mp3` | -25.8 | -9.5 |
| 独处 | 风过藏书阁 | stacks | `places_library.mp3`、`nature_wind-in-trees.mp3`、`things_paper.mp3`、`animals_birds.mp3`、`noise_brown-noise.wav` | -25.6 | -13.4 |
| 留白 | 竹影风铃 | chimes | `nature_wind-in-trees.mp3`、`rain_light-rain.mp3`、`things_wind-chimes.mp3`、`nature_droplets.mp3` | -26.2 | -16.0 |
| 留白 | 云下行舟 | oars | `transport_sailboat.mp3`、`nature_wind.mp3`、`transport_rowing-boat.mp3`、`animals_birds.mp3` | -26.5 | -14.2 |
| 留白 | 雾海鲸歌 | whale | `places_underwater.mp3`、`nature_waves.mp3`、`animals_whale.mp3`、`things_bubbles.mp3` | -26.4 | -14.3 |
| 留白 | 松涧滴翠 | dew | `rain_rain-on-leaves.mp3`、`nature_river.mp3`、`nature_droplets.mp3`、`nature_wind-in-trees.mp3` | -26.3 | -12.3 |
| 晚安 | 帐篷夜雨 | tent | `rain_rain-on-tent.mp3`、`nature_wind-in-trees.mp3`、`animals_crickets.mp3`、`rain_light-rain.mp3` | -27.7 | -14.8 |
| 晚安 | 月下蛙鸣 | pond | `places_night-village.mp3`、`nature_river.mp3`、`animals_crickets.mp3`、`animals_frog.mp3` | -27.9 | -16.3 |
| 晚安 | 潮声入梦 | tide | `nature_waves.mp3`、`noise_brown-noise.wav`、`transport_sailboat.mp3`、`nature_wind.mp3` | -27.8 | -15.5 |
| 晚安 | 枕边呼噜 | purr | `animals_cat-purring.mp3`、`rain_rain-on-window.mp3`、`nature_campfire.mp3`、`noise_brown-noise.wav` | -27.8 | -14.5 |

## 编制与检查

- 每段 56 秒，立体声 AAC-LC，32 kHz。通常使用 96 kb/s，《壁炉手记》使用 144 kb/s 以保留打字与炉火的短促细节。全部成品合计 11,299,106 字节，未重复打包封面。
- 底声采用等功率交叉淡化，点缀声分时进入。各层独立调整频段、声像和音量，收紧近处的瞬时强音。助眠辑整体比自然辑轻约 3 LU。
- 使用 FFmpeg 9.0 的 EBU R128 滤镜逐一测量成品，结果见表。每段解码得到每声道 1,792,000 个采样点。首尾采样差绝对值最大为曲内相邻采样差均方根的 1.01 倍。此项只检查文件接缝，实际循环还依赖播放器处理 AAC 编码延迟的方式。
- [资源测试](../../../apps/healing_tabs/test/island_editions_test.dart) 验证分组顺序、资源包中的音频与封面、收藏数据还原、离线解析和新增音频体积。
