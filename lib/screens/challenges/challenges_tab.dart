import 'package:flutter/material.dart';

import '../../services/achievements.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../../widgets/share_image_sheet.dart';
import '../onboarding/welcome_screen.dart' show AppLogo;
import 'friends_view.dart';
import 'group_challenges.dart';

enum _Section { challenges, medals, friends }

/// Tab "Thử thách": chuỗi ngày, thử thách, huy chương, bạn bè.
class ChallengesTab extends StatefulWidget {
  const ChallengesTab({super.key});

  @override
  State<ChallengesTab> createState() => _ChallengesTabState();
}

class _ChallengesTabState extends State<ChallengesTab> {
  _Section _section = _Section.challenges;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: ChallengeService.instance,
        builder: (context, _) => ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          children: [
            const Text('Thử thách',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            const _StreakCard(),
            const SizedBox(height: 20),
            _SectionSwitch(
              value: _section,
              onChanged: (s) => setState(() => _section = s),
            ),
            const SizedBox(height: 20),
            switch (_section) {
              _Section.challenges => const _ChallengesSection(),
              _Section.medals => const _MedalsSection(),
              _Section.friends => const FriendsView(),
            },
          ],
        ),
      ),
    );
  }
}

// =====================================================================
//  Chuỗi ngày
// =====================================================================

class _StreakCard extends StatelessWidget {
  const _StreakCard();

  static const _weekdayShort = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  @override
  Widget build(BuildContext context) {
    final s = ChallengeService.instance;
    final streak = s.currentStreak;
    final now = DateTime.now();
    final days = List.generate(
        7, (i) => DateTime(now.year, now.month, now.day - (6 - i)));

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.coral.withValues(alpha: 0.25),
            AppColors.surface,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.local_fire_department_rounded,
                  size: 52,
                  color: streak > 0 ? AppColors.coral : AppColors.textSecondary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('$streak ngày liên tiếp',
                        style: const TextStyle(
                            fontSize: 24, fontWeight: FontWeight.w800)),
                    Text('Kỷ lục: ${s.bestStreak} ngày',
                        style:
                            TextStyle(color: AppColors.textSecondary)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final d in days)
                Column(
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: s.isActive(d)
                            ? AppColors.coral
                            : AppColors.surfaceLight,
                        shape: BoxShape.circle,
                      ),
                      child: s.isActive(d)
                          ? const Icon(Icons.check_rounded,
                              size: 18, color: Colors.white)
                          : null,
                    ),
                    const SizedBox(height: 6),
                    Text(_weekdayShort[d.weekday - 1],
                        style: TextStyle(
                            fontSize: 12,
                            color: d.day == now.day
                                ? AppColors.lime
                                : AppColors.textSecondary)),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Ngày hoạt động: chạy ≥ 1 km hoặc đạt mục tiêu bước chân.',
            style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _SectionSwitch extends StatelessWidget {
  const _SectionSwitch({required this.value, required this.onChanged});
  final _Section value;
  final ValueChanged<_Section> onChanged;

  @override
  Widget build(BuildContext context) {
    const labels = {
      _Section.challenges: 'Thử thách',
      _Section.medals: 'Huy chương',
      _Section.friends: 'Bạn bè',
    };
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          for (final s in _Section.values)
            Expanded(
              child: GestureDetector(
                onTap: () => onChanged(s),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: s == value ? AppColors.lime : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    labels[s]!,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: s == value
                          ? AppColors.textOnLime
                          : AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// =====================================================================
//  Thử thách
// =====================================================================

class _ChallengesSection extends StatelessWidget {
  const _ChallengesSection();

  Future<void> _join(BuildContext context, ChallengeDef c) async {
    double? target;
    if (c.kind == ChallengeKind.monthlyKm) {
      target = await showDialog<double>(
        context: context,
        builder: (ctx) => SimpleDialog(
          backgroundColor: AppColors.surface,
          title: const Text('Mục tiêu tháng này'),
          children: [
            for (final km in const [20, 50, 100, 150])
              SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, km * 1000.0),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Text('$km km',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
          ],
        ),
      );
      if (target == null) return;
    }
    ChallengeService.instance.join(c.id, target: target);
  }

  @override
  Widget build(BuildContext context) {
    final s = ChallengeService.instance;
    final joined = s.joinedProgress;
    final others = [
      for (final c in ChallengeService.catalog)
        if (!s.isJoined(c.id)) c,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Thử thách riêng với bạn bè (Firestore, thời gian thực)
        const GroupChallengesSection(),
        if (joined.isNotEmpty) ...[
          const Text('Đang tham gia',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          for (final p in joined)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _ProgressCard(progress: p),
            ),
          const SizedBox(height: 12),
        ],
        if (others.isNotEmpty) ...[
          const Text('Khám phá thử thách',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          for (final c in others)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Row(
                children: [
                  _IconBadge(icon: c.icon, color: c.color),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(c.title,
                            style:
                                const TextStyle(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(c.desc,
                            style: TextStyle(
                                color: AppColors.textSecondary, fontSize: 13)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.lime,
                      foregroundColor: AppColors.textOnLime,
                      visualDensity: VisualDensity.compact,
                    ),
                    onPressed: () => _join(context, c),
                    child: const Text('Tham gia',
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

class _ProgressCard extends StatelessWidget {
  const _ProgressCard({required this.progress});
  final ChallengeProgress progress;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final c = p.def;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: p.done
            ? Border.all(color: c.color.withValues(alpha: 0.7), width: 1.5)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _IconBadge(icon: c.icon, color: c.color),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  c.kind == ChallengeKind.monthlyKm
                      ? '${c.title} · ${(p.target / 1000).round()} km'
                      : c.title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              if (p.done)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: c.color.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text('Hoàn thành ✓',
                      style: TextStyle(
                          color: c.color,
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                ),
              PopupMenuButton<String>(
                color: AppColors.surface,
                icon: Icon(Icons.more_vert,
                    color: AppColors.textSecondary),
                onSelected: (_) => ChallengeService.instance.leave(c.id),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'leave', child: Text('Rời thử thách')),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: p.fraction,
              minHeight: 10,
              backgroundColor: AppColors.surfaceLight,
              color: c.color,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: Text(p.text,
                    style: TextStyle(color: AppColors.textSecondary)),
              ),
              Text('${(p.fraction * 100).round()}%',
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
    );
  }
}

class _IconBadge extends StatelessWidget {
  const _IconBadge({required this.icon, required this.color});
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: color),
      );
}

// =====================================================================
//  Huy chương
// =====================================================================

class _MedalsSection extends StatelessWidget {
  const _MedalsSection();

  @override
  Widget build(BuildContext context) {
    final medals = ChallengeService.instance.allMedals;
    final earned = medals.where((m) => m.earned).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Đã có $earned/${medals.length} huy chương',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        const SizedBox(height: 16),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: medals.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 3,
            mainAxisSpacing: 16,
            crossAxisSpacing: 12,
            childAspectRatio: 0.78,
          ),
          itemBuilder: (context, i) {
            final m = medals[i];
            return GestureDetector(
              onTap: () => showMedalDialog(context, m),
              child: Column(
                children: [
                  MedalIcon(medal: m.def, earned: m.earned, size: 72),
                  const SizedBox(height: 8),
                  Text(
                    m.def.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: m.earned
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Biểu tượng huy chương tròn. Chưa đạt thì xám kèm ổ khóa.
class MedalIcon extends StatelessWidget {
  const MedalIcon({
    super.key,
    required this.medal,
    required this.earned,
    this.size = 72,
  });
  final MedalDef medal;
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = earned ? medal.color : AppColors.textSecondary;
    return Stack(
      alignment: Alignment.center,
      children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: earned
                ? RadialGradient(colors: [
                    color.withValues(alpha: 0.45),
                    color.withValues(alpha: 0.12),
                  ])
                : null,
            color: earned ? null : AppColors.surface,
            border: Border.all(
                color: color.withValues(alpha: earned ? 0.9 : 0.3), width: 2),
          ),
          child: Icon(medal.icon,
              size: size * 0.45,
              color: earned ? color : color.withValues(alpha: 0.4)),
        ),
        if (!earned)
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.surfaceLight,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.lock_rounded,
                  size: 14, color: AppColors.textSecondary),
            ),
          ),
      ],
    );
  }
}

/// Hộp thoại chi tiết huy chương, có nút chia sẻ khi đã đạt.
Future<void> showMedalDialog(BuildContext context, EarnedMedal m) {
  return showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppColors.surface,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const SizedBox(height: 8),
          MedalIcon(medal: m.def, earned: m.earned, size: 110),
          const SizedBox(height: 16),
          Text(m.def.title,
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(m.def.desc,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary)),
          const SizedBox(height: 10),
          Text(
            m.earned
                ? 'Đạt ngày ${Fmt.date(m.date!)}/${m.date!.year}'
                : 'Chưa đạt',
            style: TextStyle(
                color: m.earned ? m.def.color : AppColors.textSecondary,
                fontWeight: FontWeight.w700),
          ),
        ],
      ),
      actions: [
        if (m.earned)
          TextButton.icon(
            onPressed: () {
              Navigator.pop(ctx);
              showShareImageSheet(
                context,
                title: 'Chia sẻ huy chương',
                fileName: 'runbeat_${m.def.id}.png',
                text: 'Mình vừa nhận huy chương "${m.def.title}" trên RunBeat! 🏅',
                card: _MedalShareCard(medal: m),
              );
            },
            icon: Icon(Icons.share_rounded, color: AppColors.lime),
            label: Text('Chia sẻ',
                style: TextStyle(color: AppColors.lime)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: Text('Đóng',
              style: TextStyle(color: AppColors.textSecondary)),
        ),
      ],
    ),
  );
}

class _MedalShareCard extends StatelessWidget {
  const _MedalShareCard({required this.medal});
  final EarnedMedal medal;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [medal.def.color.withValues(alpha: 0.35), AppColors.background],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          children: [
            MedalIcon(medal: medal.def, earned: true, size: 130),
            const SizedBox(height: 18),
            Text(medal.def.title,
                style:
                    const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(medal.def.desc,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary)),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AppLogo(size: 30),
                SizedBox(width: 8),
                Text('RunBeat',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: AppColors.lime)),
              ],
            ),
          ],
        ),
      );
}
