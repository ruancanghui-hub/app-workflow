import '../tabs/home/home_scene_catalog.dart';

/// First and last cues are deliberately brief, leaving the middle for practice.
enum MeditationGuide {
  dawn('晨醒', '晨光入湖', '从第一缕光里，慢慢醒来', 'mountain_cloud_sea', [
    '让双脚安稳地落地，感受脚底和地面的接触。',
    '看看眼前最亮的地方，再看看光线落下的边缘。',
    '留意清晨的空气，经过鼻尖时，是凉的还是暖的？',
    '让肩膀松下来。想一想，今天想带着怎样的心情出门？',
    '轻轻活动手指，带着刚才的心情，回到眼前。',
  ], landscape: 'day'),
  listen('聆听', '林间听音', '从近处的细响，听到远处的风', 'morning_forest', [
    '放松下颌，给周围的声音留一点位置。',
    '找一个很近的声音，也许是翻动的衣角，或自己的呼吸。',
    '把注意力送向远处，听一听最微弱的那层声音。',
    '让远近的声音一起出现。留意它们之间，短短的安静。',
    '再听一次自己的呼吸，慢慢把目光移回身边。',
  ], landscape: 'forest'),
  body('放松', '身体扫描', '从眉心到脚尖，逐处松开', 'forest_stream', [
    '选一个舒服的姿势，让椅背或床面接住身体的重量。',
    '从额头慢慢往下，松开眉心、眼角和咬紧的牙齿。',
    '感觉肩膀的重量沿着手臂向下，直到掌心和指尖。',
    '把注意力移到腿和脚。留意接触面上的温度和压力。',
    '感受整个身体的轮廓，轻轻伸展一下。',
  ]),
  thoughts('思绪', '云过山间', '练习看见念头，允许它经过', 'mountain_cloud_sea', [
    '在眼前找一个固定的点，把目光放柔。',
    '注意到一个念头时，试着给它起个短名字，比如「计划」。',
    '想象这个词停在一小片云上，看着云慢慢飘远。',
    '另一个念头来了，也让它经过。随时可以回到眼前的点。',
    '看看那个点周围的颜色，让视野重新展开。',
  ]),
  focus('专注', '潮汐专注', '借一次次呼吸，把注意力带回来', 'sunset_beach', [
    '找一个安稳的坐姿，让双手自然落下。',
    '注意呼吸起落最明显的位置，鼻尖、胸口或腹部都可以。',
    '每次呼气，在心里数一个数。从一到五，再回到一。',
    '走神时，留意自己发现走神的那一刻，再轻轻从一开始。',
    '放下计数，选定接下来想专心做的一件事。',
  ]),
  kindness('善意', '对己温柔', '给自己一句愿意听到的话', 'cherry_valley', [
    '让手掌轻轻相触，感觉掌心传来的温度。',
    '想起一位愿意听你说话的人，记住对方的语气。',
    '试着用这样的语气，对自己说一句「辛苦了」。',
    '如果愿意，换成一句更合心意的话，轻轻在心里重复。',
    '把这句话带回今天，再慢慢松开双手。',
  ]),
  dusk('释怀', '日落归心', '为今天的忙碌画上句号', 'quiet_mountain_path', [
    '让背部找到支撑，想一想今天走过的一段路。',
    '在这段路上，找一个让你愿意停留片刻的细节。',
    '若想起一件未完成的事，先在心里给它留一个明天的位置。',
    '回到刚才的细节。让光线、气味和声音一点点淡去。',
    '轻轻转动手腕，感受今天在这里慢慢收尾。',
  ], landscape: 'dusk'),
  night('睡前', '月下入静', '听身体一点点安静下来', 'lakeside_moon', [
    '躺好或靠坐，找到颈后最舒服的支撑点。',
    '感受头部的重量落下，眼皮轻轻合上或垂下。',
    '留意被子或衣物贴着身体的地方，感受那里的温度。',
    '呼吸时，感觉织物跟着身体轻轻移动，再静下来。',
    '让注意力停在一处舒服的触感里，按自己的节奏休息。',
  ], landscape: 'night'),

  water('饮水', '一口清水', '早起喝水时，尝尝第一口的滋味', 'yunyao_dew', [
    '拿一杯温度合适的水，坐稳，把杯子捧在手里。',
    '指腹沿着杯壁挪一挪，找找最先感觉到温度的地方。',
    '抿一小口，留意水碰到嘴唇、舌尖时的感觉，自然咽下。',
    '把杯子放好。此刻口中还留着一点凉意，或一点甜吗？',
    '下一口，按自己喜欢的速度喝。',
  ]),
  commute('通勤', '车窗小憩', '乘车坐稳后，给自己一段空白', 'yunyao_train', [
    '坐在乘客座位上，让背靠住椅背，双脚放稳。',
    '感觉车身轻微的晃动，留意座椅怎样托住你的背。',
    '看看窗框的一角，再看窗外掠过的颜色。眼睛累了就看近处。',
    '如果心里已经赶到了目的地，摸摸衣角，感觉自己还坐在这里。',
    '留意报站声，看看自己到了哪里。',
  ]),
  distance('远眺', '树梢远望', '看屏幕久了，陪目光走到远处', 'yunyao_dawn', [
    '从屏幕上抬起头，眨眨眼，找一处光线柔和的地方。',
    '望向窗外的树梢，或房间另一头。看不清细节也没关系。',
    '让目光沿着树冠或墙角的轮廓，从一端缓缓移到另一端。',
    '目光停在中间，留意两旁还有哪些颜色进入视野。',
    '再眨几次眼睛，慢慢看回手边。',
  ]),

  reading('阅读', '翻开一页', '读不进去时，从一行字重新开始', 'yunyao_pages', [
    '翻到想读的那一页，手指停在页边。',
    '先看看字与字之间的空白，顺着一行字走到行尾。',
    '挑一句短句，在心里慢慢读一遍，读到标点时停一停。',
    '有哪个词让你多停留了一会儿？想想它唤起的画面。',
    '找到刚才的句号，从下一句接着读。',
  ]),
  writing('落笔', '写下第一行', '面对空白页，先留下一句草稿', 'yunyao_hearth', [
    '把手放在笔旁或键盘边，感受桌面对手腕的支撑。',
    '想一想，这段文字要写给谁？试着想象对方坐在桌子那头。',
    '如果只是聊天，你会怎么开头？在心里说给对方听。',
    '从刚才的话里挑几个顺口的字，轻声再念一遍。',
    '把这几个字写下来，修改的事可以晚些再想。',
  ]),
  transition('切换', '任务之间', '结束一件事，再把心思交给下一件', 'yunyao_stacks', [
    '从刚做完的事情上移开手，靠一靠椅背。',
    '想想下次从哪里接着做。用几个字记下这个位置。',
    '合上本子，或收起刚才的窗口。看看空出来的地方。',
    '暂时让这块地方空着，听一听周围的声音，等几次呼吸过去。',
    '把下一件事用到的第一样东西放在面前。',
  ]),
  speaking('发言', '开口之前', '轮到自己说话前，找回熟悉的语速', 'yunyao_chimes', [
    '感觉鞋底贴着地面，让膝盖和肩膀松一点。',
    '轻轻分开上下牙齿，舌尖自然落下，呼气时留意嘴唇的触感。',
    '想好第一句要说的话。在心里用平时跟朋友聊天的速度说一遍。',
    '试着在这句话中间留一个小停顿，听听哪几个字更清楚了。',
    '抬头看看听你说话的人，准备好再开口。',
  ]),
  hands('手腕', '指尖小休', '敲完一阵键盘，让双手歇一会儿', 'yunyao_moss', [
    '双手离开键盘，掌心向上，轻放在腿上。',
    '从小指到拇指，依次留意每根手指。哪一根还微微弯着？',
    '让手指自然蜷起，再轻轻展开。幅度小到只有自己看得见。',
    '停下来，感觉手背贴着衣料，手心接触着空气。两面一样暖吗？',
    '翻回手掌，让双手多歇一会儿。',
  ]),

  waiting('等待', '等一封信', '总想刷新消息时，听一听身边', 'yunyao_cape', [
    '把手机放稳，松开准备刷新消息的手指。',
    '想点开消息时，看看这份急切最先出现在手里，还是胸口。',
    '在心里说一句「我很盼望这个回复」，听听自己的语气。',
    '找一个身边的声音，听它变响、变轻。又想刷新时，再听一回。',
    '选一个稍后查看消息的时间，先去做眼前的事。',
  ]),
  anger('气恼', '雪地停步', '争执过后，给下一句回应留点时间', 'yunyao_snow', [
    '找个能独处片刻的地方，站稳或坐好。',
    '感觉脚下的压力。试着把一点重量从左边移向右边，再回到中间。',
    '想象脚下是一片新雪，看看刚才的动作会留下多深的脚印。',
    '若那段对话又响起来，先听一听。等它说完，再感觉脚下的重量。',
    '此刻想回应，还是想再等一会儿？两种都可以。',
  ]),
  pace('比较', '自己的桨声', '看到别人的进度，找回自己的节奏', 'yunyao_oars', [
    '让双手搭在腿上，想象自己坐在一条小船里。',
    '吸气时想象船桨抬出水面，呼气时桨叶入水。跟着自然的呼吸走。',
    '如果旁边有船经过，看看水面荡开的波纹，等它慢慢散掉。',
    '回到自己的船上。留意两次划桨之间，小船还会向前漂一段。',
    '想想今天按自己的节奏，愿意往前划多远。',
  ]),
  longing('想念', '隔海问候', '想起远方的人，送去一句心里话', 'yunyao_whale', [
    '让双臂靠近身体，想起一个此刻牵挂的人。',
    '挑一个平常的小片段，也许是一起吃饭时，对方递来一双筷子。',
    '回到那一刻，听听周围的声音，看看光落在什么地方。',
    '从今天的生活里选一件小事，在心里讲给对方听。',
    '给这句问候留一点余音，再看看身边熟悉的东西。',
  ]),

  shelter('夜雨', '雨中小帐篷', '忙了一整天，给自己留一点独处的空间', 'yunyao_tent', [
    '把身边的灯调暗一点，让手臂找到舒服的落点。',
    '想象头顶撑着一顶帐篷。第一滴雨落下，篷布轻轻动了一下。',
    '顺着想象中的雨声，从头顶听到帐篷两侧，再听到草地上。',
    '帐篷里有一小圈干燥的地方，刚好容得下你。感觉身下的暖意。',
    '把今晚想保留的这份安静，留在手边。',
  ]),
  gratitude('回味', '今晚的小事', '睡前，重温今天一个舒服的瞬间', 'yunyao_pond', [
    '靠在枕头上，想想今天第一次觉得舒服的时刻。',
    '也许是洗手时的温水，或刚才靠上枕头的这一刻。选一个就好。',
    '当时，身体的哪一处最先感到舒服？把注意力放在那里。',
    '在心里补完这句话「今天，我喜欢那一刻的……」',
    '让这句话慢慢淡去，感觉枕头托着后脑。',
  ]),
  midnight('夜醒', '半夜听潮', '夜里醒来，跟着呼吸感受潮水起落', 'yunyao_tide', [
    '找个舒服的睡姿，让被角松松地搭在身上。',
    '感觉呼吸带着被面轻轻起伏，看看哪一处动得最明显。',
    '想象那是一道小小的潮水，涨到沙滩上，又顺着原路退回去。',
    '如果开始计算还剩多久能睡，就回来看看这一道浪花的边缘。',
    '让潮水自己来去，醒着也可以休息。',
  ]),
  warmth('独眠', '枕边暖意', '一个人入睡时，给自己一个轻轻的拥抱', 'yunyao_purr', [
    '抱住一个枕头，或把被子的一角搂进怀里。',
    '感觉织物碰到手臂内侧的地方。轻一点抱，试试哪种力度更舒服。',
    '想象怀里蜷着一只打盹的小猫，手掌下是柔软、温热的绒毛。',
    '让胳膊的重量落在被褥上，感觉那团暖意正慢慢贴近你。',
    '手指可以松开了，让这点温暖陪你歇一歇。',
  ]);

  const MeditationGuide(
    this.label,
    this.title,
    this.subtitle,
    this.soundId,
    this.cues, {
    this.landscape,
  });

  final String label, title, subtitle, soundId;
  final String? landscape;
  final List<String> cues;

  HomeScene get scene =>
      HomeSceneCatalog.scenes.firstWhere((s) => s.id == soundId);
  String get image => landscape == null
      ? scene.backgroundAsset
      : 'assets/images/island/$landscape.png';

  static const _starts = [0, 12, 34, 60, 88];

  int cueAt(int elapsed, int total) =>
      _starts.lastIndexWhere((percent) => elapsed * 100 >= total * percent);

  // Match the first whole second at which this cue is shown during practice.
  int cueStart(int stage, int total) => (total * _starts[stage] / 100).ceil();
}

enum MeditationGroup {
  daily('日常', [
    MeditationGuide.dawn,
    MeditationGuide.listen,
    MeditationGuide.body,
    MeditationGuide.water,
    MeditationGuide.commute,
    MeditationGuide.distance,
  ]),
  work('工作', [
    MeditationGuide.focus,
    MeditationGuide.reading,
    MeditationGuide.writing,
    MeditationGuide.transition,
    MeditationGuide.speaking,
    MeditationGuide.hands,
  ]),
  emotions('心绪', [
    MeditationGuide.thoughts,
    MeditationGuide.kindness,
    MeditationGuide.waiting,
    MeditationGuide.anger,
    MeditationGuide.pace,
    MeditationGuide.longing,
  ]),
  evening('夜晚', [
    MeditationGuide.dusk,
    MeditationGuide.night,
    MeditationGuide.shelter,
    MeditationGuide.gratitude,
    MeditationGuide.midnight,
    MeditationGuide.warmth,
  ]);

  const MeditationGroup(this.name, this.guides);

  final String name;
  final List<MeditationGuide> guides;

  static MeditationGroup of(MeditationGuide guide) =>
      values.firstWhere((group) => group.guides.contains(guide));
}

String meditationTime(int seconds) =>
    '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

typedef MeditationResult = ({
  MeditationGuide guide,
  Duration elapsed,
  Duration target,
});
