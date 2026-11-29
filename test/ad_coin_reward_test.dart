import 'package:flutter_test/flutter_test.dart';
import 'package:muzik_app/utils/ad_coin_reward.dart';

void main() {
  test('reward tiers implement the requested exact probabilities', () {
    final counts = <int, int>{};
    for (var roll = 0; roll < adCoinRewardRollCount; roll++) {
      final coins = adCoinRewardForRoll(roll);
      counts.update(coins, (count) => count + 1, ifAbsent: () => 1);
    }

    expect(counts, {
      3: 400,
      4: 250,
      5: 200,
      10: 100,
      20: 30,
      30: 10,
      40: 7,
      50: 3,
    });
  });

  test('reward roll rejects values outside its range', () {
    expect(() => adCoinRewardForRoll(-1), throwsRangeError);
    expect(
      () => adCoinRewardForRoll(adCoinRewardRollCount),
      throwsRangeError,
    );
  });

  test('probability labels use localized percent formatting', () {
    expect(
      adCoinRewardProbabilityLabel(adCoinRewardTiers[6], 'tr'),
      '%0,7',
    );
    expect(
      adCoinRewardProbabilityLabel(adCoinRewardTiers[7], 'en'),
      '0.3%',
    );
  });
}
