class AdCoinRewardTier {
  final int coins;
  final int weightPerThousand;

  const AdCoinRewardTier(this.coins, this.weightPerThousand);
}

const int adCoinRewardRollCount = 1000;

const List<AdCoinRewardTier> adCoinRewardTiers = [
  AdCoinRewardTier(3, 400),
  AdCoinRewardTier(4, 250),
  AdCoinRewardTier(5, 200),
  AdCoinRewardTier(10, 100),
  AdCoinRewardTier(20, 30),
  AdCoinRewardTier(30, 10),
  AdCoinRewardTier(40, 7),
  AdCoinRewardTier(50, 3),
];

int adCoinRewardForRoll(int roll) {
  if (roll < 0 || roll >= adCoinRewardRollCount) {
    throw RangeError.range(roll, 0, adCoinRewardRollCount - 1, 'roll');
  }

  var upperBound = 0;
  for (final tier in adCoinRewardTiers) {
    upperBound += tier.weightPerThousand;
    if (roll < upperBound) {
      return tier.coins;
    }
  }

  throw StateError('Ad coin reward weights must total $adCoinRewardRollCount.');
}

String adCoinRewardProbabilityLabel(
  AdCoinRewardTier tier,
  String languageCode,
) {
  final wholePercent = tier.weightPerThousand ~/ 10;
  final tenths = tier.weightPerThousand % 10;
  final usesComma =
      const {'tr', 'fr', 'de', 'es', 'pt', 'ru'}.contains(languageCode);
  final decimalSeparator = usesComma ? ',' : '.';
  final value =
      tenths == 0 ? '$wholePercent' : '$wholePercent$decimalSeparator$tenths';

  return languageCode == 'tr' ? '%$value' : '$value%';
}
