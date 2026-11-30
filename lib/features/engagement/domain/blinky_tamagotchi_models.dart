// lib/features/engagement/domain/blinky_tamagotchi_models.dart
// PARIYOJANA — Blinky Tamagotchi Companion Domain Models

enum BlinkyMood {
  thriving,
  content,
  hungry,
  sad,
  sleeping,
  excited,
}

enum BlinkyStage {
  baby,
  adolescent,
  adult,
  legendary,
}

class BlinkyTamagotchiState {
  final DateTime? lastFedAt;
  final DateTime? lastCheckedInDate;
  final int hungerLevel; // 0 (starving) to 100 (fully fed)
  final int affinityPoints;
  final int checkInStreak;
  final int totalFeeds;
  final int totalPets;
  final String? todayFocusGoal;
  final String? todayMood;
  final bool isExcited;

  const BlinkyTamagotchiState({
    this.lastFedAt,
    this.lastCheckedInDate,
    this.hungerLevel = 100,
    this.affinityPoints = 0,
    this.checkInStreak = 1,
    this.totalFeeds = 0,
    this.totalPets = 0,
    this.todayFocusGoal,
    this.todayMood,
    this.isExcited = false,
  });

  /// Computes the current effective mood based on time of day, hunger, and activity.
  BlinkyMood get currentMood {
    final now = DateTime.now();

    // 1. Sleeping hours: 11:00 PM (23:00) to 6:00 AM (05:59)
    if (now.hour >= 23 || now.hour < 6) {
      return BlinkyMood.sleeping;
    }

    // 2. Excited flag (triggered by sprint completion or milestone)
    if (isExcited) {
      return BlinkyMood.excited;
    }

    // 3. Inactivity decay
    if (lastFedAt != null) {
      final hoursSinceFed = now.difference(lastFedAt!).inHours;
      if (hoursSinceFed >= 24 || hungerLevel <= 10) {
        return BlinkyMood.sad;
      }
      if (hoursSinceFed >= 14 || hungerLevel <= 40) {
        return BlinkyMood.hungry;
      }
      if (hoursSinceFed >= 8 || hungerLevel <= 70) {
        return BlinkyMood.content;
      }
      return BlinkyMood.thriving;
    }

    return BlinkyMood.content;
  }

  /// Growth stage based on continuous check-in streak and affinity points.
  BlinkyStage get currentStage {
    if (checkInStreak >= 90 || affinityPoints >= 1500) {
      return BlinkyStage.legendary;
    }
    if (checkInStreak >= 30 || affinityPoints >= 600) {
      return BlinkyStage.adult;
    }
    if (checkInStreak >= 8 || affinityPoints >= 150) {
      return BlinkyStage.adolescent;
    }
    return BlinkyStage.baby;
  }

  /// Whether the user has already performed the daily check-in today.
  bool get canCheckInToday {
    if (lastCheckedInDate == null) return true;
    final now = DateTime.now();
    final last = lastCheckedInDate!;
    return now.year != last.year || now.month != last.month || now.day != last.day;
  }

  /// Whether Blinky is full (energy >= 95%) — prevents continuous feeding spam.
  bool get isFull => hungerLevel >= 95;

  /// Whether Blinky is in digestion cooldown (15 min between feedings).
  bool get isFeedingCooldown {
    if (lastFedAt == null) return false;
    return DateTime.now().difference(lastFedAt!).inMinutes < 15;
  }

  /// Cooldown minutes remaining before next feed is allowed.
  int get feedCooldownMinutesRemaining {
    if (lastFedAt == null) return 0;
    final diff = 15 - DateTime.now().difference(lastFedAt!).inMinutes;
    return diff > 0 ? diff : 0;
  }

  /// True only when Blinky is hungry and not on cooldown.
  bool get canFeed => !isFull && !isFeedingCooldown;

  /// Clean, highly structured companion thought.
  /// STRICT RULE: ZERO EMOJIS IN ANY RESPONSE.
  String get companionThought {
    switch (currentMood) {
      case BlinkyMood.sleeping:
        return 'Rest cycle active. Optimal cognitive recovery in progress.';
      case BlinkyMood.excited:
        return 'Milestone achieved. Supercharged momentum detected.';
      case BlinkyMood.sad:
        return 'Workspace silent for over 24 hours. A single small task rekindles momentum.';
      case BlinkyMood.hungry:
        return 'Energy reserves low. Feed me an idea, subtask, or check-in to recharge.';
      case BlinkyMood.content:
        return 'Workspace steady. Ready for structured execution.';
      case BlinkyMood.thriving:
        return 'System optimal. High-focus cognitive flow engaged.';
    }
  }

  String get stageTitle {
    switch (currentStage) {
      case BlinkyStage.baby:
        return 'Baby Blinky';
      case BlinkyStage.adolescent:
        return 'Spark Blinky';
      case BlinkyStage.adult:
        return 'Scholar Blinky';
      case BlinkyStage.legendary:
        return 'Sovereign Blinky';
    }
  }

  BlinkyTamagotchiState copyWith({
    DateTime? lastFedAt,
    DateTime? lastCheckedInDate,
    int? hungerLevel,
    int? affinityPoints,
    int? checkInStreak,
    int? totalFeeds,
    int? totalPets,
    String? todayFocusGoal,
    String? todayMood,
    bool? isExcited,
  }) {
    return BlinkyTamagotchiState(
      lastFedAt: lastFedAt ?? this.lastFedAt,
      lastCheckedInDate: lastCheckedInDate ?? this.lastCheckedInDate,
      hungerLevel: hungerLevel ?? this.hungerLevel,
      affinityPoints: affinityPoints ?? this.affinityPoints,
      checkInStreak: checkInStreak ?? this.checkInStreak,
      totalFeeds: totalFeeds ?? this.totalFeeds,
      totalPets: totalPets ?? this.totalPets,
      todayFocusGoal: todayFocusGoal ?? this.todayFocusGoal,
      todayMood: todayMood ?? this.todayMood,
      isExcited: isExcited ?? this.isExcited,
    );
  }
}

