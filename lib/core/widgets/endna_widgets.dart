import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';

class EndnaLogo extends StatelessWidget {
  const EndnaLogo({super.key, this.size = 48});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppColors.green,
        borderRadius: BorderRadius.circular(size * 0.32),
      ),
      alignment: Alignment.center,
      child: Text(
        'ع',
        style: TextStyle(
          color: Colors.white,
          fontSize: size * 0.52,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.actionLabel});

  final String title;
  final String? actionLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 24, 2, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
          ),
          if (actionLabel != null)
            Text(
              actionLabel!,
              style: const TextStyle(
                color: AppColors.orangeDark,
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
            ),
        ],
      ),
    );
  }
}

enum StatusTone { success, warning, danger, info, neutral }

class StatusChip extends StatelessWidget {
  const StatusChip({
    super.key,
    required this.label,
    this.tone = StatusTone.neutral,
  });

  final String label;
  final StatusTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      StatusTone.success => (const Color(0xFFDCFCE7), const Color(0xFF166534)),
      StatusTone.warning => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
      StatusTone.danger => (const Color(0xFFFEE2E2), const Color(0xFF991B1B)),
      StatusTone.info => (const Color(0xFFE0F2FE), const Color(0xFF075985)),
      StatusTone.neutral => (const Color(0xFFF5F5F4), const Color(0xFF44403C)),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

class EndnaAlert extends StatelessWidget {
  const EndnaAlert({
    super.key,
    required this.title,
    required this.message,
    this.tone = StatusTone.info,
    this.icon = Icons.info_outline,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String message;
  final StatusTone tone;
  final IconData icon;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final (background, border, foreground) = switch (tone) {
      StatusTone.success => (
        const Color(0xFFF0FDF4),
        const Color(0xFFBBF7D0),
        const Color(0xFF166534),
      ),
      StatusTone.warning => (
        const Color(0xFFFFFBEB),
        const Color(0xFFFDE68A),
        const Color(0xFF92400E),
      ),
      StatusTone.danger => (
        const Color(0xFFFEF2F2),
        const Color(0xFFFECACA),
        const Color(0xFF991B1B),
      ),
      StatusTone.info => (
        const Color(0xFFF0F9FF),
        const Color(0xFFBAE6FD),
        const Color(0xFF075985),
      ),
      StatusTone.neutral => (Colors.white, AppColors.line, AppColors.ink),
    };

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: foreground),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  message,
                  style: TextStyle(color: foreground, height: 1.55),
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 10),
                  FilledButton(onPressed: onAction, child: Text(actionLabel!)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class SummaryRow extends StatelessWidget {
  const SummaryRow({
    super.key,
    required this.label,
    required this.value,
    this.isTotal = false,
  });

  final String label;
  final String value;
  final bool isTotal;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: isTotal ? 18 : 15,
              fontWeight: isTotal ? FontWeight.w900 : FontWeight.w600,
              color: isTotal ? AppColors.green : AppColors.ink,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isTotal ? 19 : 15,
              fontWeight: FontWeight.w900,
              color: isTotal ? AppColors.green : AppColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class FoodImage extends StatelessWidget {
  const FoodImage({
    super.key,
    this.imageUrl,
    required this.category,
    this.name = '',
    this.height = 170,
    this.width,
    this.borderRadius = 0,
  });

  final String? imageUrl;
  final String category;
  final String name;
  final double height;
  final double? width;
  final double borderRadius;

  String get _asset {
    final text = '$category $name';
    if (text.contains('كريب') ||
        text.contains('برجر') ||
        text.contains('ساندويتش')) {
      return 'assets/images/crepe.jpg';
    }
    if (text.contains('كشري') ||
        text.contains('مكرونة') ||
        text.contains('أرز')) {
      return 'assets/images/koshary.jpg';
    }
    if (text.contains('بيتزا')) return 'assets/images/pizza.jpg';
    if (text.contains('حلويات') ||
        text.contains('كنافة') ||
        text.contains('بسبوسة') ||
        text.contains('أم علي')) {
      return 'assets/images/dessert.jpg';
    }
    return 'assets/images/grill.jpg';
  }

  @override
  Widget build(BuildContext context) {
    final fallback = Image.asset(
      _asset,
      height: height,
      width: width,
      fit: BoxFit.cover,
    );
    final image = imageUrl == null || imageUrl!.isEmpty
        ? fallback
        : Image.network(
            imageUrl!,
            height: height,
            width: width,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => fallback,
            loadingBuilder: (context, child, progress) =>
                progress == null ? child : fallback,
          );
    if (borderRadius == 0) return image;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: image,
    );
  }
}

class RatingStars extends StatelessWidget {
  const RatingStars({super.key, required this.rating, this.size = 17});

  final double rating;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var index = 1; index <= 5; index++)
          Icon(
            index <= rating.round() ? Icons.star : Icons.star_border,
            color: const Color(0xFFF59E0B),
            size: size,
          ),
      ],
    );
  }
}
