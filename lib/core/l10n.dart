import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../l10n/app_localizations.dart';
import '../state/player_state.dart';

export '../l10n/app_localizations.dart';

extension L10nX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

extension SportL10n on SportType {
  String label(AppLocalizations l) => switch (this) {
        SportType.football => l.sportFootball,
        SportType.basketball => l.sportBasketball,
        SportType.formula1 => l.sportFormula1,
        SportType.tennis => l.sportTennis,
        SportType.volleyball => l.sportVolleyball,
      };
}

extension ShopItemL10n on ShopItem {
  String title(AppLocalizations l) => switch (this) {
        ShopItem.streakFreeze => l.itemStreakFreeze,
        ShopItem.streakRepair => l.itemStreakRepair,
        ShopItem.doubleXp => l.itemDoubleXp,
        ShopItem.fiftyFifty => l.itemFiftyFifty,
        ShopItem.skip => l.itemSkip,
      };

  String description(AppLocalizations l) => switch (this) {
        ShopItem.streakFreeze => l.itemStreakFreezeDesc,
        ShopItem.streakRepair => l.itemStreakRepairDesc,
        ShopItem.doubleXp => l.itemDoubleXpDesc,
        ShopItem.fiftyFifty => l.itemFiftyFiftyDesc,
        ShopItem.skip => l.itemSkipDesc,
      };
}

const languageNames = {'tr': 'Türkçe', 'en': 'English', 'de': 'Deutsch'};
