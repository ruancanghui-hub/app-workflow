import 'package:flutter/material.dart';

import '../../core/widgets/island_press.dart';
import 'island_catalog.dart';
import 'island_library.dart' show albumArt;

/// The new releases appear first here. The home carousel keeps its stable
/// order so an update never moves an existing listener's last selection.
Future<int?> pickSoundAlbum(BuildContext context, int current) =>
    showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: const Color(0xfff6f8f6),
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(29)),
      ),
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (_) => _Albums(current: current),
    );

class _Albums extends StatelessWidget {
  const _Albums({required this.current});
  final int current;
  static const ink = Color(0xff1d3739);
  static const albums = IslandCatalog.albums;
  static final order = [
    for (var i = 0; i < albums.length; i++)
      if (albums[i].cuts.first.startsWith('v2_')) i,
    for (var i = 0; i < albums.length; i++)
      if (!albums[i].cuts.first.startsWith('v2_')) i,
  ];

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final cols = (MediaQuery.sizeOf(context).width / (160 * scale.clamp(1, 2)))
        .floor()
        .clamp(1, 4);
    return FractionallySizedBox(
      heightFactor: .93,
      child: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(21, 17, 11, 18),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '全部声辑',
                          style: TextStyle(
                            color: ink,
                            fontWeight: FontWeight.w600,
                            fontSize: 25,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${albums.length} 辑  ·  ${albums.expand((album) => album.cuts).length} 首离线混音',
                          style: const TextStyle(
                            color: Color(0xff47645f),
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IslandPress(
                    onTap: () => Navigator.pop(context),
                    label: '关闭声辑目录',
                    child: const SizedBox.square(
                      dimension: 48,
                      child: Center(
                        child: CircleAvatar(
                          radius: 17,
                          backgroundColor: Color(0xffe3eeeb),
                          child: Icon(
                            Icons.close_rounded,
                            color: ink,
                            size: 18,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  mainAxisSpacing: 13,
                  crossAxisSpacing: 13,
                  mainAxisExtent: 143 + 37 * (scale - 1),
                ),
                itemCount: albums.length,
                itemBuilder: (context, i) {
                  final index = order[i];
                  final album = albums[index];
                  final label = album.cuts.first.startsWith('v2_')
                      ? '新辑'
                      : '经典';
                  return IslandPress(
                    label: '选择${album.name}，${album.group}，$label',
                    selected: current == index,
                    onTap: () => Navigator.pop(context, index),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          albumArt(album, width: 480),
                          const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Color(0xb007212d),
                                  Color(0x9907212d),
                                  Color(0x20091f27),
                                  Color(0x90041d26),
                                  Color(0xca041d26),
                                ],
                                stops: [0, .18, .39, .62, 1],
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 13, 12, 15),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        label,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w500,
                                          letterSpacing: 1.5,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    if (current == index)
                                      const Icon(
                                        Icons.check_circle_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                  ],
                                ),
                                const Spacer(),
                                Text(
                                  album.name,
                                  style: const TextStyle(
                                    fontSize: 23,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 2,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${album.group}  ·  ${album.cuts.length} 首',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
