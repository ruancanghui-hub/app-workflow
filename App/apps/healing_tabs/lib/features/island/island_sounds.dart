import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/island_press.dart';
import '../tabs/home/home_scene_catalog.dart';
import 'island_albums.dart';
import 'island_catalog.dart';
import 'island_home.dart' show PlaybackWave;
import 'island_icons.dart';
import 'island_library.dart';
import 'island_time.dart';
import 'nature_score.dart';

const _ink = Color(0xff1d3739);
const _paper = Color(0xfff6f8f6);

class IslandSounds extends StatefulWidget {
  const IslandSounds({
    super.key,
    required this.bottomInset,
    required this.playingId,
    required this.onSelect,
    required this.onLike,
    required this.onLibrary,
    required this.onCompanion,
    required this.onNature,
    required this.period,
    required this.shelf,
    required this.companionName,
  });
  final double bottomInset;
  final String? playingId;
  final ValueChanged<HomeScene> onSelect, onLike;
  final ValueChanged<IslandAlbum?> onLibrary;
  final VoidCallback onCompanion, onNature;
  final IslandPeriod period;
  final String companionName;
  final IslandShelf shelf;

  @override
  State<IslandSounds> createState() => _IslandSoundsState();
}

class _IslandSoundsState extends State<IslandSounds> {
  static const _albums = IslandCatalog.albums;
  late final PageController _pages;
  int _index = 0;
  bool _reduce = false;
  bool _restored = false;
  Timer? _warmNext;
  void _prepareNext() {
    // Wait for the gesture to settle. Never decode ten full-size photographs
    // at once or queue work while the user is rapidly paging.
    _warmNext?.cancel();
    if (_reduce || _index + 1 >= _albums.length) return;
    _warmNext = Timer(const Duration(milliseconds: 520), () {
      if (!mounted ||
          !TickerMode.getValuesNotifier(context).value.enabled ||
          ModalRoute.isCurrentOf(context) == false ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      unawaited(precacheImage(albumProvider(_albums[_index + 1]), context));
    });
  }

  Future<void> _pick() async {
    final next = await pickSoundAlbum(context, _index);
    if (next == null || !mounted) return;
    _turn(next);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    if (!_restored) {
      _restored = true;
      _index =
          PageStorage.maybeOf(context)?.readState(context, identifier: 'album')
              as int? ??
          0;
      _pages = PageController(initialPage: _index, keepPage: false);
      _prepareNext();
    }
  }

  @override
  void dispose() {
    _warmNext?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _turn(int to) {
    if (to == _index || !_pages.hasClients) return;
    if (_reduce || (to - _index).abs() > 1) {
      _pages.jumpToPage(to);
    } else {
      _pages.animateToPage(
        to,
        duration: const Duration(milliseconds: 420),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.paddingOf(context).top;
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final hero = math.max(
      (size.height * .37).clamp(235.0, 398.0),
      safe + 120 + 115 * scale,
    );
    final tracks = _albums[_index].featured;
    final cols = (size.width / (167 * scale.clamp(1, 1.6))).floor().clamp(1, 4);
    final width = (size.width - 40 - 12 * (cols - 1)) / cols;
    final height = math.max(
      122 + 18 * (scale - 1),
      math.min(180.0, width * .85),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: ColoredBox(
        color: _paper,
        child: Stack(
          children: [
            SingleChildScrollView(
              key: const PageStorageKey('sounds-scroll'),
              padding: EdgeInsets.only(bottom: widget.bottomInset + 32),
              child: Column(
                children: [
                  SizedBox(
                    height: hero,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        PageView.builder(
                          controller: _pages,
                          itemCount: _albums.length,
                          onPageChanged: (i) {
                            PageStorage.maybeOf(
                              context,
                            )?.writeState(context, i, identifier: 'album');
                            setState(() => _index = i);
                            _prepareNext();
                          },
                          itemBuilder: (_, i) => _cover(i),
                        ),
                        Positioned(
                          top: safe + 7,
                          left: 22,
                          right: 14,
                          child: Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  '声音',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 30,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 1,
                                  ),
                                ),
                              ),
                              IslandPress(
                                onTap: _pick,
                                label: '全部声辑',
                                child: SizedBox(
                                  height: 48,
                                  child: Center(
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: const Color(0x4221353e),
                                        borderRadius: BorderRadius.circular(28),
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.grid_view_rounded,
                                              size: 17,
                                              color: Colors.white,
                                            ),
                                            if (size.width > 350 &&
                                                scale < 1.35) ...[
                                              const SizedBox(width: 6),
                                              Text(
                                                '声辑 ${_albums.length}',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              _circle(
                                '声音库与收藏',
                                const Icon(
                                  Icons.search_rounded,
                                  color: Colors.white,
                                  size: 21,
                                ),
                                () => widget.onLibrary(null),
                              ),
                              _circle(
                                '我的伙伴${widget.companionName}',
                                const IslandIcon(IslandGlyph.tail, size: 34),
                                widget.onCompanion,
                              ),
                            ],
                          ),
                        ),
                        Positioned(
                          left: 25,
                          bottom: 35,
                          child: Row(
                            children: [
                              for (int j = 0; j < _albums.length; j++)
                                AnimatedContainer(
                                  duration: _reduce
                                      ? Duration.zero
                                      : const Duration(milliseconds: 300),
                                  curve: Curves.easeOutCubic,
                                  margin: const EdgeInsets.only(right: 5),
                                  width: j == _index ? 22 : 5,
                                  height: 4,
                                  decoration: BoxDecoration(
                                    color: j == _index
                                        ? Colors.white
                                        : Colors.white54,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Positioned(
                          bottom: 13,
                          right: 10,
                          child: Row(
                            children: [
                              _arrow('上一辑', Icons.chevron_left_rounded, -1),
                              _arrow('下一辑', Icons.chevron_right_rounded, 1),
                            ],
                          ),
                        ),
                        const Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          height: 15,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: _paper,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(26),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 3, 20, 8),
                    child: _nature(),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 2, 12, 13),
                    child: _tabs(),
                  ),
                  ListenableBuilder(
                    listenable: widget.shelf,
                    builder: (_, child) => AnimatedSwitcher(
                      duration: _reduce
                          ? Duration.zero
                          : const Duration(milliseconds: 260),
                      switchInCurve: Curves.easeOut,
                      switchOutCurve: Curves.easeIn,
                      child: Wrap(
                        key: ValueKey(_index),
                        spacing: 12,
                        runSpacing: 13,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final scene in tracks)
                            SizedBox(
                              width: width,
                              height: height,
                              child: _track(scene),
                            ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: IslandPress(
                      onTap: () => widget.onLibrary(null),
                      label: '浏览全部声音',
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          '浏览全部 ${IslandCatalog.byId.length} 种声音   ›',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: _ink, fontSize: 15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (safe > 0)
              IgnorePointer(
                child: SizedBox(
                  height: safe + 5,
                  width: double.infinity,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x81081923), Colors.transparent],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _circle(String label, Widget icon, VoidCallback tap) => IslandPress(
    label: label,
    onTap: tap,
    child: SizedBox.square(
      dimension: 48,
      child: Center(
        child: CircleAvatar(
          radius: 19,
          backgroundColor: const Color(0x3cddf1ef),
          child: icon,
        ),
      ),
    ),
  );
  Widget _arrow(String label, IconData icon, int delta) => IslandPress(
    label: label,
    onTap: () => _turn((_index + delta) % _albums.length),
    child: SizedBox.square(
      dimension: 48,
      child: Icon(icon, color: Colors.white, size: 20),
    ),
  );

  Widget _cover(int i) {
    final album = _albums[i];
    return Stack(
      fit: StackFit.expand,
      children: [
        albumArt(album),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x93061c21),
                Color(0x72032023),
                Color(0x18032023),
                Color(0x9102171f),
                Color(0xbd02171f),
              ],
              stops: [0, .25, .43, .72, 1],
            ),
          ),
        ),
        Positioned(
          left: 24,
          bottom: 54,
          right: 18,
          child: IslandPress(
            label: '打开${album.name}主题声辑',
            onTap: () => widget.onLibrary(album),
            child: DefaultTextStyle(
              style: const TextStyle(color: Colors.white),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '云遥声辑    /    ${(i + 1).toString().padLeft(2, '0')}',
                    style: const TextStyle(
                      fontSize: 12,
                      letterSpacing: 2,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Text(
                        album.name,
                        style: const TextStyle(
                          fontSize: 34,
                          letterSpacing: 5,
                          fontWeight: FontWeight.w500,
                          height: 1.27,
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    album.line,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14, letterSpacing: 1.2),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _nature() {
    final playing = widget.playingId == NatureScore.id;
    final file = ['day', 'noon', 'dusk', 'night'][widget.period.index];
    return IslandPress(
      label: playing ? '调节自然声景' : '播放自然声景',
      onTap: widget.onNature,
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.asset(
              'assets/images/island/$file.png',
              fit: BoxFit.cover,
              width: 58,
              height: 58,
              cacheWidth: 220,
              alignment: const Alignment(0, -.06),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '自然声景',
                  style: TextStyle(
                    color: _ink,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  playing ? '正在播放 · 调整混音' : '松风、细雨与溪流自由混音',
                  style: const TextStyle(
                    color: Color(0xff506666),
                    fontSize: 13,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          CircleAvatar(
            radius: 22,
            backgroundColor: playing ? _ink : const Color(0xffe2ece8),
            child: Icon(
              Icons.tune_rounded,
              color: playing ? Colors.white : _ink,
              size: 21,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs() {
    final groups = IslandCatalog.groups;
    final active = _albums[_index].group;
    return LayoutBuilder(
      builder: (context, limits) {
        final minWidth = MediaQuery.textScalerOf(context).scale(16) * 2 + 18;
        final count = (limits.maxWidth / minWidth).floor().clamp(
          1,
          groups.length,
        );
        final rows = (groups.length / count).ceil();
        final perRow = (groups.length / rows).ceil();
        return Wrap(
          alignment: WrapAlignment.center,
          children: [
            for (final group in groups)
              SizedBox(
                width: limits.maxWidth / perRow,
                child: IslandPress(
                  label: group,
                  selected: group == active,
                  onTap: () {
                    final indices = [
                      for (final (i, album) in _albums.indexed)
                        if (album.group == group) i,
                    ];
                    _turn(
                      indices[(indices.indexOf(_index) + 1) % indices.length],
                    );
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 50),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          group,
                          style: TextStyle(
                            color: active == group
                                ? _ink
                                : const Color(0xff526968),
                            fontSize: 16,
                            fontWeight: active == group
                                ? FontWeight.w700
                                : FontWeight.w400,
                            letterSpacing: 1,
                          ),
                        ),
                        Positioned(
                          bottom: 2,
                          child: AnimatedContainer(
                            width: active == group ? 20 : 0,
                            height: 3,
                            curve: Curves.easeOutCubic,
                            duration: _reduce
                                ? Duration.zero
                                : const Duration(milliseconds: 240),
                            decoration: BoxDecoration(
                              color: const Color(0xff386c64),
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _track(HomeScene scene) {
    final playing = widget.playingId == scene.id;
    final liked = widget.shelf.liked(scene);
    return ClipRRect(
      borderRadius: BorderRadius.circular(19),
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: const Color(0xff446664),
            child: Image.asset(
              scene.backgroundAsset,
              fit: BoxFit.cover,
              cacheWidth: 480,
              excludeFromSemantics: true,
            ),
          ),
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0x48071924),
                  Colors.transparent,
                  Color(0x9c05181d),
                  Color(0xbd05181d),
                ],
                stops: [0, .38, .78, 1],
              ),
            ),
          ),
          IslandPress(
            label: '${playing ? '暂停' : '播放'}${scene.title}',
            onTap: () => widget.onSelect(scene),
            onLongPress: () => widget.onLike(scene),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(13, 12, 9, 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Text(
                      scene.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        letterSpacing: .5,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 3),
                  AnimatedSwitcher(
                    duration: _reduce
                        ? Duration.zero
                        : const Duration(milliseconds: 220),
                    child: Icon(
                      playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                      key: ValueKey(playing),
                      color: Colors.white,
                      size: 18,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (playing)
            const Positioned(
              left: 10,
              top: 10,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0x8821363b),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(5),
                    child: PlaybackWave(playing: true),
                  ),
                ),
              ),
            ),
          Positioned(
            top: 0,
            right: 0,
            child: LikeButton(
              scene: scene,
              liked: liked,
              light: true,
              onTap: () => widget.onLike(scene),
            ),
          ),
        ],
      ),
    );
  }
}
