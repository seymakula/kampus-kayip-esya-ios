import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_theme.dart';

/// Yüklenirken gelecek içeriğin yerini tutan gri kutular; üstlerinden ışık
/// geçer (shimmer). "Hareketi Azalt" açıksa ışık durur.
class SkeletonShimmer extends StatefulWidget {
  const SkeletonShimmer({super.key, required this.child});

  final Widget child;

  @override
  State<SkeletonShimmer> createState() => _SkeletonShimmerState();
}

class _SkeletonShimmerState extends State<SkeletonShimmer>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller
        ..stop()
        ..value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Yükleniyor',
    child: ExcludeSemantics(
      child: _ShimmerScope(notifier: _controller, child: widget.child),
    ),
  );
}

class _ShimmerScope extends InheritedNotifier<AnimationController> {
  const _ShimmerScope({required super.notifier, required super.child});

  static double of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<_ShimmerScope>()
          ?.notifier
          ?.value ??
      0;
}

/// İskeletin tek parçası: yazı satırı, fotoğraf ya da (tam yuvarlak) avatar.
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, this.height, this.radius = 6});

  final double? width;
  final double? height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final x = -2 + 4 * _ShimmerScope.of(context);
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment(x - 1, 0),
          end: Alignment(x + 1, 0),
          colors: [
            p.surface2,
            Color.lerp(p.surface2, p.lineStrong, 0.45)!,
            p.surface2,
          ],
        ),
      ),
    );
  }
}

/// Dokunulmayan, taşmayan iskelet listesi.
class _SkeletonListView extends StatelessWidget {
  const _SkeletonListView({
    required this.count,
    required this.builder,
    this.padding = const EdgeInsets.all(16),
    this.gap = 12,
  });

  final int count;
  final Widget Function(int i) builder;
  final EdgeInsets padding;
  final double gap;

  @override
  Widget build(BuildContext context) => SkeletonShimmer(
    child: ListView.separated(
      physics: const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: count,
      separatorBuilder: (_, _) => SizedBox(height: gap),
      itemBuilder: (_, i) => builder(i),
    ),
  );
}

/// Ana sayfa ve arama: `ItemCard` biçiminde.
class ItemCardsSkeleton extends StatelessWidget {
  const ItemCardsSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _SkeletonListView(
    count: 3,
    builder: (_) => const Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(aspectRatio: 16 / 10, child: SkeletonBox(radius: 0)),
          Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonBox(width: 200, height: 16),
                SizedBox(height: 10),
                SkeletonBox(width: 150, height: 12),
                SizedBox(height: 10),
                SkeletonBox(width: 84, height: 24, radius: 12),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// İlanlarım ve Talepler: küçük fotoğraflı kartlar.
class CompactCardsSkeleton extends StatelessWidget {
  const CompactCardsSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _SkeletonListView(
    count: 5,
    builder: (_) => const Card(
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonBox(width: 72, height: 72, radius: 8),
            SizedBox(width: 12),
            Expanded(child: _Lines()),
          ],
        ),
      ),
    ),
  );
}

/// Mesajlar, bildirimler ve bina listesi: avatar/simge ve iki satır.
class RowsSkeleton extends StatelessWidget {
  const RowsSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _SkeletonListView(
    count: 7,
    gap: 24,
    builder: (_) => const Row(
      children: [
        SkeletonBox(width: 44, height: 44, radius: 22),
        SizedBox(width: 16),
        Expanded(child: _Lines()),
      ],
    ),
  );
}

class _Lines extends StatelessWidget {
  const _Lines();

  @override
  Widget build(BuildContext context) => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      FractionallySizedBox(widthFactor: 0.65, child: SkeletonBox(height: 14)),
      SizedBox(height: 10),
      FractionallySizedBox(widthFactor: 0.9, child: SkeletonBox(height: 12)),
    ],
  );
}

/// İlan detayı: fotoğraf, başlık ve açıklama satırları.
class ItemDetailSkeleton extends StatelessWidget {
  const ItemDetailSkeleton({super.key});

  @override
  Widget build(BuildContext context) => _SkeletonListView(
    count: 1,
    padding: EdgeInsets.zero,
    builder: (_) => const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(aspectRatio: 4 / 3, child: SkeletonBox(radius: 0)),
        Padding(
          padding: EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SkeletonBox(width: 90, height: 24, radius: AppTheme.radiusSm),
              SizedBox(height: 14),
              SkeletonBox(width: 240, height: 24),
              SizedBox(height: 20),
              _Lines(),
              SizedBox(height: 20),
              _Lines(),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Sohbet: sağlı sollu balonlar.
class ChatSkeleton extends StatelessWidget {
  const ChatSkeleton({super.key});

  static const _widths = [0.55, 0.7, 0.4, 0.65, 0.5];

  @override
  Widget build(BuildContext context) => _SkeletonListView(
    count: _widths.length,
    builder: (i) => Align(
      alignment: i.isEven ? Alignment.centerLeft : Alignment.centerRight,
      child: FractionallySizedBox(
        widthFactor: _widths[i],
        child: const SkeletonBox(height: 42, radius: 16),
      ),
    ),
  );
}
