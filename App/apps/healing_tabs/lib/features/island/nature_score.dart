import 'island_landscape.dart';

enum NatureVoice {
  wind('松风'),
  rain('细雨'),
  stream('溪流');

  const NatureVoice(this.label);
  final String label;
}

typedef NatureLevels = ({double wind, double rain, double stream});

/// Store the user's faders separately from the light-dependent trim. A
/// quiet night shouldn't permanently turn down tomorrow's morning mix.
class NatureScore {
  const NatureScore(this.wind, this.rain, this.stream);
  static const id = 'island_nature';
  static const key = 'island_nature_v1';
  static const presets = [
    NatureScore(72, 0, 24),
    NatureScore(34, 76, 18),
    NatureScore(25, 8, 80),
  ];

  final int wind, rain, stream;

  int level(NatureVoice voice) => switch (voice) {
    NatureVoice.wind => wind,
    NatureVoice.rain => rain,
    NatureVoice.stream => stream,
  };

  NatureScore withLevel(NatureVoice voice, int value) {
    final n = value.clamp(0, 100);
    return switch (voice) {
      NatureVoice.wind => NatureScore(n, rain, stream),
      NatureVoice.rain => NatureScore(wind, n, stream),
      NatureVoice.stream => NatureScore(wind, rain, n),
    };
  }

  bool get quiet => wind + rain + stream == 0;
  NatureVoice get lead => rain >= wind && rain >= stream
      ? NatureVoice.rain
      : stream > wind
      ? NatureVoice.stream
      : NatureVoice.wind;
  String get title => quiet
      ? '一池静水'
      : switch (lead) {
          NatureVoice.wind => '风过松梢',
          NatureVoice.rain => '松间听雨',
          NatureVoice.stream => '溪水入湖',
        };

  NatureLevels at(int minutes) {
    final light = islandSceneWeights(minutes);
    final [_, noon, dusk, night] = light;
    return (
      wind: wind / 100 * (1 - .17 * dusk - .44 * night),
      rain: rain / 100 * (1 - .08 * noon - .19 * night),
      stream: stream / 100 * (1 - .1 * noon - .21 * dusk - .36 * night),
    );
  }

  String encode() => '$wind,$rain,$stream';

  static NatureScore decode(String? stored) {
    final parts = stored?.split(',');
    if (parts == null || parts.length != 3) return presets[1];
    final values = parts.map(int.tryParse).whereType<int>().toList();
    if (values.length != 3 || values.any((x) => x < 0 || x > 100)) {
      return presets[1];
    }
    final score = NatureScore(values[0], values[1], values[2]);
    return score.quiet ? presets[1] : score;
  }
}
