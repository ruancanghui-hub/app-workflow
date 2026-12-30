import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/audio/app_audio_coordinator.dart';
import '../../core/haptics/healing_haptics.dart';
import '../../core/widgets/island_press.dart';
import '../tabs/home/home_scene_catalog.dart';
import 'island_catalog.dart';

const _ink = Color(0xff193539);
const _muted = Color(0xff4e6766);
const _paper = Color(0xfff6f8f6);

ImageProvider<Object> albumProvider(IslandAlbum album, {int width = 960}) =>
    ResizeImage(
      AssetImage('assets/images/sound/cover_art/moodist_${album.cover}.png'),
      width: width,
    );

Widget albumArt(IslandAlbum album, {int width = 960}) => ColoredBox(
  color: _ink,
  child: Image(
    image: albumProvider(album, width: width),
    fit: BoxFit.cover,
    excludeFromSemantics: true,
  ),
);

class LikeButton extends StatelessWidget {
  const LikeButton({
    super.key,
    required this.scene,
    required this.liked,
    required this.onTap,
    this.light = false,
  });
  final HomeScene scene;
  final bool liked, light;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => IslandPress(
    label: '${liked ? '取消收藏' : '收藏'}${scene.title}',
    selected: liked,
    onTap: onTap,
    child: SizedBox.square(
      dimension: 48,
      child: Center(
        child: AnimatedSwitcher(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 300),
          switchInCurve: Curves.easeOutBack,
          switchOutCurve: Curves.easeIn,
          transitionBuilder: (child, scale) =>
              ScaleTransition(scale: scale, child: child),
          child: Icon(
            liked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
            key: ValueKey(liked),
            shadows: light
                ? const [Shadow(color: Colors.black54, blurRadius: 6)]
                : null,
            color: liked
                ? (light ? const Color(0xffffaba3) : const Color(0xffac443c))
                : (light ? Colors.white : _muted),
            size: 21,
          ),
        ),
      ),
    ),
  );
}

Future<void> showIslandLibrary(
  BuildContext context, {
  required IslandShelf shelf,
  required GlobalKey<ScaffoldMessengerState> messenger,
  required ValueChanged<HomeScene> onSelect,
  required ValueChanged<HomeScene> onLike,
  IslandAlbum? album,
}) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: _paper,
  clipBehavior: Clip.antiAlias,
  isScrollControlled: true,
  useSafeArea: true,
  sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : null,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
  ),
  builder: (ctx) => FractionallySizedBox(
    heightFactor: MediaQuery.viewInsetsOf(ctx).bottom > 0
        ? 1
        : album == null
        ? .91
        : (680.0 / MediaQuery.sizeOf(ctx).height).clamp(.74, .95),
    child: ScaffoldMessenger(
      key: messenger,
      child: Scaffold(
        backgroundColor: _paper,
        body: _Sheet(
          shelf: shelf,
          onSelect: onSelect,
          onLike: onLike,
          album: album,
        ),
      ),
    ),
  ),
);

class _Sheet extends StatefulWidget {
  const _Sheet({
    required this.shelf,
    required this.onSelect,
    required this.onLike,
    this.album,
  });
  final IslandShelf shelf;
  final ValueChanged<HomeScene> onSelect, onLike;
  final IslandAlbum? album;
  @override
  State<_Sheet> createState() => _SheetState();
}

class _SheetState extends State<_Sheet> {
  bool _collecting = false;
  final _field = GlobalKey();
  final _search = TextEditingController();
  final _scroll = ScrollController();
  final _audio = Get.find<AppAudioCoordinator>();
  static const _tabs = ['全部', '收藏', '最近'];
  int _filter = 0;
  String _query = '';

  Future<void> _collect(IslandAlbum album) async {
    if (_collecting) return;
    setState(() => _collecting = true);
    try {
      await widget.shelf.collect(album);
      if (mounted) HealingHaptics.light();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('收藏未能保存，请重试')));
      }
    } finally {
      if (mounted) setState(() => _collecting = false);
    }
  }

  Widget _save(IslandAlbum album) {
    final complete = album.tracks.every(widget.shelf.liked);
    final label = complete ? '已收藏整辑' : '收藏整辑';
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 18),
      child: IslandPress(
        label: label,
        onTap: complete || _collecting ? null : () => _collect(album),
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 300),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(32),
            color: complete ? const Color(0xffdeebe7) : _ink,
          ),
          padding: const EdgeInsets.symmetric(vertical: 14),
          constraints: const BoxConstraints(minHeight: 52),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                complete ? Icons.done_rounded : Icons.favorite_border_rounded,
                color: complete ? _ink : Colors.white,
                size: 19,
              ),
              const SizedBox(width: 9),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: complete ? _ink : Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _filterBy(int tab, String query) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(() {
      _filter = tab;
      _query = query.trim().toLowerCase();
    });
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  List<HomeScene> _results() {
    if (widget.album != null) return widget.album!.tracks;
    final source = switch (_filter) {
      1 => widget.shelf.favorites,
      2 => widget.shelf.recent,
      _ => IslandCatalog.byId.values,
    };
    return source
        .where((scene) => IslandCatalog.matches(scene, _query))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final album = widget.album;
    return SafeArea(
      top: false,
      child: ListenableBuilder(
        listenable: widget.shelf,
        builder: (_, child) {
          final matches = _results();
          final small = MediaQuery.sizeOf(context).height - keyboard < 480;
          return Column(
            children: [
              if (album == null) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 10, 10, 0),
                  child: Row(
                    children: [
                      if (!small)
                        const Expanded(
                          child: Text(
                            '声音库',
                            style: TextStyle(
                              color: _ink,
                              fontSize: 24,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        Expanded(child: _searchBox()),
                      _back(),
                    ],
                  ),
                ),
                if (!small)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                    child: _searchBox(),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      for (final (i, tab) in _tabs.indexed)
                        Expanded(
                          child: IslandPress(
                            label: tab,
                            selected: i == _filter,
                            onTap: () => _filterBy(i, _query),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 52),
                              child: Center(
                                child: Text(
                                  tab,
                                  style: TextStyle(
                                    color: i == _filter ? _ink : _muted,
                                    fontSize: 16,
                                    fontWeight: i == _filter
                                        ? FontWeight.w700
                                        : FontWeight.w400,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              Expanded(
                child: CustomScrollView(
                  controller: _scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  slivers: [
                    if (album != null)
                      SliverToBoxAdapter(child: _banner(album)),
                    if (matches.isEmpty)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _query.isNotEmpty
                                  ? '没有找到相关声音，换个词试试'
                                  : _filter == 1
                                  ? '轻点爱心，收藏喜欢的声音'
                                  : '听过的声音会留在这里',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(19, 6, 8, 14),
                      sliver: SliverList.builder(
                        itemCount: matches.length,
                        itemBuilder: (_, i) => _row(matches[i]),
                      ),
                    ),
                    if (album != null) SliverToBoxAdapter(child: _save(album)),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _back({bool light = false}) => IslandPress(
    label: '关闭声音库',
    onTap: () => Navigator.pop(context),
    child: SizedBox.square(
      dimension: 48,
      child: Center(
        child: CircleAvatar(
          radius: 17,
          backgroundColor: light ? Colors.black38 : const Color(0xffe4ebea),
          child: Icon(
            Icons.close_rounded,
            size: 15,
            color: light ? Colors.white : _ink,
          ),
        ),
      ),
    ),
  );

  Widget _searchBox() => TextField(
    key: _field,
    controller: _search,
    onChanged: (value) => _filterBy(_filter, value),
    textInputAction: TextInputAction.search,
    style: const TextStyle(color: _ink, fontSize: 16),
    decoration: InputDecoration(
      prefixIcon: const Icon(Icons.search_rounded, color: _muted, size: 19),
      suffixIcon: _search.text.isEmpty
          ? null
          : IconButton(
              tooltip: '清空搜索',
              icon: const Icon(Icons.cancel_rounded, color: _muted, size: 20),
              onPressed: () {
                _search.clear();
                _filterBy(_filter, '');
              },
            ),
      filled: true,
      fillColor: const Color(0xffe6eeeb),
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      hintText: '搜索声音或声辑',
      hintStyle: const TextStyle(color: _muted, fontSize: 15),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(18),
        borderSide: BorderSide.none,
      ),
    ),
  );

  Widget _banner(IslandAlbum album) => Stack(
    children: [
      Positioned.fill(child: albumArt(album)),
      const Positioned.fill(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.transparent, Color(0xd3062028)],
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 88, 22, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${album.name}  ·  ${album.tracks.length} 首',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w600,
                letterSpacing: 1,
              ),
            ),
            const SizedBox(height: 7),
            Text(
              album.line,
              style: const TextStyle(color: Colors.white, fontSize: 15),
            ),
          ],
        ),
      ),
      Positioned(top: 10, right: 10, child: _back(light: true)),
    ],
  );

  Widget _row(HomeScene scene) => Padding(
    key: ValueKey('row-${scene.id}'),
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        Expanded(
          child: Obx(() {
            final playing =
                _audio.isPlaying.value &&
                _audio.activeContentId.value == scene.id;
            final subtitle = widget.album != null
                ? scene.copy
                : IslandCatalog.series(scene);
            return IslandPress(
              label: '${playing ? '暂停' : '播放'}${scene.title}，$subtitle',
              onTap: () => widget.onSelect(scene),
              onLongPress: () => widget.onLike(scene),
              child: Row(
                children: [
                  SizedBox.square(
                    dimension: 60,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Image.asset(
                            scene.backgroundAsset,
                            cacheWidth: 200,
                            fit: BoxFit.cover,
                          ),
                          const ColoredBox(color: Color(0x42051217)),
                          Icon(
                            playing
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          scene.title,
                          style: TextStyle(
                            color: playing ? const Color(0xff176855) : _ink,
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: _muted,
                            fontSize: 13,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          }),
        ),
        LikeButton(
          scene: scene,
          liked: widget.shelf.liked(scene),
          onTap: () => widget.onLike(scene),
        ),
      ],
    ),
  );
}
