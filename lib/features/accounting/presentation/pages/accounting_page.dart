import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/widgets/app_icon.dart';
import '../../../../core/layout/responsive_layout.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/widgets/app_sheet.dart';
import '../../domain/accounting_repository.dart';
import '../../domain/invoice_registry.dart';

class AccountingPage extends StatefulWidget {
  const AccountingPage({super.key, required this.repository});

  final AccountingRepository repository;

  @override
  State<AccountingPage> createState() => _AccountingPageState();
}

class _AccountingPageState extends State<AccountingPage> {
  int? _invoiceCount;

  @override
  void initState() {
    super.initState();
    widget.repository
        .registryYears()
        .then((years) {
          if (!mounted) return;
          for (final y in years) {
            if (y.id == registrySystemYear) {
              setState(() => _invoiceCount = y.rowCount);
            }
          }
        })
        .catchError((Object _) {});
  }

  void _showSoon() {
    showAppSheet<void>(
      context: context,
      builder: (ctx) => AppSheetLayout(
        header: AppSheetHeader(
          icon: Icons.more_time_rounded,
          caption: 'Бухгалтерия',
          title: 'Скоро в системе',
          subtitle: 'Разделы в разработке',
          onClose: () => Navigator.of(ctx).maybePop(),
        ),
        bodyPadding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        body: Text(
          'Этот раздел ещё готовится и появится в одном из следующих '
          'обновлений.',
          style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
            color: Theme.of(ctx).colorScheme.onSurfaceVariant,
            height: 1.4,
          ),
        ),
        footer: const AppSheetCancelButton(label: 'Понятно'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tiles = [
      _HubTile(
        icon: Icons.receipt_long_outlined,
        title: 'Инвойсы',
        subtitle: 'Реестр инвойсов',
        badge: _invoiceCount,
        onTap: () => context.push(AppRoutes.accountingInvoices),
      ),
      _HubTile(
        icon: Icons.account_balance_wallet_outlined,
        title: 'Расходы',
        subtitle: 'Заявки и согласование',
        onTap: () => context.push(AppRoutes.expenses),
      ),
      _HubTile(
        icon: Icons.insert_chart_outlined_rounded,
        title: 'Отчётность',
        subtitle: 'Сводка расходов за период',
        onTap: () => context.push(AppRoutes.accountingReport),
      ),
      _HubTile(
        icon: Icons.credit_card_outlined,
        title: 'Корпоративная карта',
        subtitle: 'Расходы по карте офиса',
        onTap: () => context.push(AppRoutes.accountingCard),
      ),
      _HubTile(
        icon: Icons.more_time_rounded,
        title: 'Скоро в системе',
        subtitle: 'Разделы в разработке',
        muted: true,
        onTap: _showSoon,
      ),
    ];

    return ResponsivePageBody(
      edgeToEdge: true,
      child: Builder(
        builder: (context) => ListView(
          padding: PageInsets.list(context, top: 4),
          children: [
            Text(
              'Документы и финансы',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Обзор и счета. Доступно администраторам и партнёрам',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                final columns = constraints.maxWidth >= 600 ? 2 : 1;
                const gap = 8.0;
                final width =
                    (constraints.maxWidth - gap * (columns - 1)) / columns;
                return Wrap(
                  spacing: gap,
                  runSpacing: gap,
                  children: [
                    for (final t in tiles) SizedBox(width: width, child: t),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  const _HubTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
    this.muted = false,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final int? badge;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final count = badge;
    return Card.filled(
      margin: EdgeInsets.zero,
      color: muted ? scheme.surfaceContainerLow : scheme.surface,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: muted
                      ? scheme.surfaceContainerHighest
                      : scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: AppIcon(
                  icon,
                  color: muted
                      ? scheme.onSurfaceVariant
                      : scheme.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: muted
                            ? scheme.onSurfaceVariant
                            : scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (count != null && count > 0) ...[
                const SizedBox(width: 8),
                Badge(
                  label: Text(count > 99 ? '99+' : '$count'),
                  backgroundColor: scheme.primary,
                  textColor: scheme.onPrimary,
                  largeSize: 22,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ],
              const SizedBox(width: 4),
              AppIcon(
                Icons.chevron_right_rounded,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
