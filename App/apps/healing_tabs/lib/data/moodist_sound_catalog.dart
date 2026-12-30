import '../domain/models/sound_asset.dart';
import '../domain/models/sound_playback_source.dart';

/// Moodist bundled ambient sounds. The stable id is also used for its audio and cover path.
abstract final class MoodistSoundCatalog {
  // Pair each recording with its display name. Compound filenames such as
  // rain-on-leaves and walk-on-leaves need different Chinese verbs.
  static const _sources = <String, String>{
    'animals/beehive.mp3': '蜂巢低鸣',
    'animals/birds.mp3': '林间鸟鸣',
    'animals/cat-purring.mp3': '猫咪呼噜',
    'animals/chickens.mp3': '晨鸡报晓',
    'animals/cows.mp3': '牧场牛鸣',
    'animals/crickets.mp3': '夏夜虫鸣',
    'animals/crows.mp3': '雾林鸦鸣',
    'animals/dog-barking.mp3': '庭院犬吠',
    'animals/frog.mp3': '荷塘蛙声',
    'animals/horse-gallop.mp3': '马蹄声急',
    'animals/owl.mp3': '猫头鹰夜啼',
    'animals/seagulls.mp3': '海岸鸥鸣',
    'animals/sheep.mp3': '草场羊鸣',
    'animals/whale.mp3': '深海鲸歌',
    'animals/wolf.mp3': '旷野狼嚎',
    'animals/woodpecker.mp3': '啄木鸟',
    'binaural/binaural-alpha.wav': '阿尔法波',
    'binaural/binaural-beta.wav': '贝塔波',
    'binaural/binaural-delta.wav': '德尔塔波',
    'binaural/binaural-gamma.wav': '伽马波',
    'binaural/binaural-theta.wav': '西塔波',
    'nature/campfire.mp3': '篝火轻响',
    'nature/droplets.mp3': '水滴轻落',
    'nature/howling-wind.mp3': '山风呼啸',
    'nature/jungle.mp3': '雨林深处',
    'nature/river.mp3': '林谷水声',
    'nature/walk-in-snow.mp3': '踏雪',
    'nature/walk-on-gravel.mp3': '走过碎石路',
    'nature/walk-on-leaves.mp3': '踩过落叶',
    'nature/waterfall.mp3': '山涧瀑布',
    'nature/waves.mp3': '海浪拍岸',
    'nature/wind-in-trees.mp3': '风过树梢',
    'nature/wind.mp3': '微风',
    'noise/brown-noise.wav': '棕噪音',
    'noise/pink-noise.wav': '粉红噪音',
    'noise/white-noise.wav': '白噪音',
    'places/airport.mp3': '机场候机厅',
    'places/cafe.mp3': '街角咖啡馆',
    'places/carousel.mp3': '旋转木马',
    'places/church.mp3': '教堂回声',
    'places/construction-site.mp3': '远处工地',
    'places/crowded-bar.mp3': '酒吧人声',
    'places/laboratory.mp3': '实验室',
    'places/laundry-room.mp3': '洗衣房',
    'places/library.mp3': '图书馆',
    'places/night-village.mp3': '村庄入夜',
    'places/office.mp3': '办公室',
    'places/restaurant.mp3': '餐厅人声',
    'places/subway-station.mp3': '地铁站台',
    'places/supermarket.mp3': '超市日常',
    'places/temple.mp3': '山间寺院',
    'places/underwater.mp3': '水下回响',
    'rain/heavy-rain.mp3': '倾盆大雨',
    'rain/light-rain.mp3': '绵绵细雨',
    'rain/rain-on-car-roof.mp3': '雨落车顶',
    'rain/rain-on-leaves.mp3': '雨打树叶',
    'rain/rain-on-tent.mp3': '雨落帐篷',
    'rain/rain-on-umbrella.mp3': '伞上雨滴',
    'rain/rain-on-window.mp3': '雨敲窗棂',
    'rain/thunder.mp3': '远处雷鸣',
    'things/boiling-water.mp3': '水壶沸腾',
    'things/bubbles.mp3': '气泡浮起',
    'things/ceiling-fan.mp3': '吊扇轻转',
    'things/clock.mp3': '时钟滴答',
    'things/dryer.mp3': '烘干机',
    'things/keyboard.mp3': '键盘轻敲',
    'things/morse-code.mp3': '摩尔斯电码',
    'things/paper.mp3': '纸页轻响',
    'things/singing-bowl.mp3': '颂钵余音',
    'things/slide-projector.mp3': '幻灯机',
    'things/tuning-radio.mp3': '电台调频',
    'things/typewriter.mp3': '打字机',
    'things/vinyl-effect.mp3': '黑胶底噪',
    'things/washing-machine.mp3': '洗衣机',
    'things/wind-chimes.mp3': '檐下风铃',
    'things/windshield-wipers.mp3': '雨刷轻扫',
    'transport/airplane.mp3': '飞机客舱',
    'transport/inside-a-train.mp3': '车厢轻晃',
    'transport/rowing-boat.mp3': '划桨声',
    'transport/sailboat.mp3': '帆船出海',
    'transport/submarine.mp3': '潜水艇',
    'transport/train.mp3': '火车驶过',
    'urban/ambulance-siren.mp3': '救护车鸣笛',
    'urban/busy-street.mp3': '繁华街头',
    'urban/crowd.mp3': '人群低语',
    'urban/fireworks.mp3': '夜空烟花',
    'urban/highway.mp3': '高速公路',
    'urban/road.mp3': '路边车声',
    'urban/traffic.mp3': '城市车流',
  };

  static final sounds = <SoundAsset>[
    for (final source in _sources.entries) _asset(source.key, source.value),
  ];

  static SoundAsset _asset(String source, String title) {
    final parts = source.split('/');
    final group = parts.first;
    final groupName = _groupTitle(group);
    final stem = parts.last.replaceFirst(RegExp(r'\.(mp3|wav)$'), '');
    final id = 'moodist_${group}_$stem';
    final isSleep =
        _sleepGroups.contains(group) ||
        (group == 'animals' && _sleepAnimals.contains(stem)) ||
        (group == 'things' && _sleepThings.contains(stem));
    return SoundAsset(
      id: id,
      title: group == 'noise' ? title : '$groupName · $title',
      subtitle: isSleep ? '睡眠 · 环境声景' : '冥想 · 专注环境声',
      tags: [isSleep ? '睡眠' : '冥想', groupName],
      isFree: true,
      durationMinutes: 30,
      playback: SoundPlaybackSource.bundled(
        'assets/sounds/$id.${source.split('.').last}',
      ),
    );
  }

  static const _sleepGroups = {'nature', 'rain', 'noise'};
  static const _sleepAnimals = {
    'cat-purring',
    'crickets',
    'frog',
    'owl',
    'whale',
    'sheep',
  };
  static const _sleepThings = {
    'ceiling-fan',
    'clock',
    'dryer',
    'washing-machine',
    'wind-chimes',
    'windshield-wipers',
    'vinyl-effect',
  };
  static String _groupTitle(String group) => switch (group) {
    'animals' => '自然动物',
    'binaural' => '脑波节律',
    'nature' => '自然声景',
    'noise' => '白噪音',
    'places' => '场所氛围',
    'rain' => '雨声',
    'things' => '日常器物',
    'transport' => '旅途环境',
    'urban' => '城市环境',
    _ => '环境声',
  };
}
