part of '../main.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.user,
    required this.licenseExpiresAt,
    required this.planDays,
    required this.extensionDays,
    required this.onNavigate,
  });

  final User user;
  final DateTime licenseExpiresAt;
  final int planDays;
  final int extensionDays;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final name = (user.email ?? 'there').split('@').first;
    final todayStart = periodStart('Daily');
    final weekAgoStart = todayStart.subtract(const Duration(days: 7));
    final db = FirebaseFirestore.instance;

    return ContentWrap(
      maxWidth: 760,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
        children: [
          Text(
            'Hello, $name',
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            "Here's how today is going",
            style: TextStyle(fontSize: 14, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('purchases')
                .where(
                  'createdAt',
                  isGreaterThanOrEqualTo: Timestamp.fromDate(weekAgoStart),
                )
                .snapshots(),
            builder: (context, sales) {
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: db
                    .collection('expenses')
                    .where(
                      'createdAt',
                      isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart),
                    )
                    .snapshots(),
                builder: (context, exp) {
                  num income = 0;
                  num priorTotal = 0;
                  int bills = 0;
                  final priorDays = <String>{};

                  for (final d in sales.data?.docs ?? const []) {
                    final data = d.data();
                    final total = toNum(data['total']);
                    final ts = data['createdAt'];
                    final created = ts is Timestamp ? ts.toDate() : null;
                    if (created == null || !created.isBefore(todayStart)) {
                      income += total;
                      bills += 1;
                    } else {
                      priorTotal += total;
                      priorDays.add(
                        '${created.year}-${created.month}-${created.day}',
                      );
                    }
                  }

                  num expense = 0;
                  final expenseDocs = exp.data?.docs ?? const [];
                  final expenseCount = expenseDocs.length;
                  for (final d in expenseDocs) {
                    expense += toNum(d.data()['amount']);
                  }

                  final net = income - expense;
                  final avgBill = bills == 0 ? 0 : (income / bills).round();

                  String? vsAvgLabel;
                  if (priorDays.isNotEmpty) {
                    final avgDaily = priorTotal / priorDays.length;
                    if (avgDaily > 0) {
                      final pct = (((income - avgDaily) / avgDaily) * 100)
                          .round();
                      vsAvgLabel = '${pct >= 0 ? '+' : ''}$pct% vs avg';
                    }
                  }

                  return Column(
                    children: [
                      _SalesHeroCard(
                        income: income,
                        net: net,
                        badgeLabel: vsAvgLabel,
                      ),
                      const SizedBox(height: 12),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: _DashboardStatCard(
                                title: "Today's expenses",
                                value: money(expense),
                                subtitle:
                                    '$expenseCount cash-out '
                                    '${expenseCount == 1 ? 'entry' : 'entries'}',
                                svgAsset: AppImages.expensesTrend,
                                iconBg: AppColors.expenseBg,
                                iconColor: AppColors.expenseInk,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _DashboardStatCard(
                                title: 'Bills today',
                                value: '$bills',
                                subtitle: 'Avg ${money(avgBill)} / bill',
                                svgAsset: AppImages.billsReceipt,
                                iconBg: AppColors.infoBg,
                                iconColor: AppColors.infoInk,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
          const SizedBox(height: 24),
          const Text(
            'Quick actions',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Material(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(14),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onNavigate(1),
              child: const SizedBox(
                height: 54,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AppSvgIcon(
                      AppImages.newBilling,
                      size: 18,
                      color: AppColors.onPrimary,
                    ),
                    SizedBox(width: 10),
                    Text(
                      'New billing',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: AppColors.onPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _QuickActionCard(
                    title: 'Add expense',
                    subtitle: 'Cash out',
                    svgAsset: AppImages.addExpense,
                    iconBg: AppColors.expenseBg,
                    iconColor: AppColors.expenseInk,
                    onTap: () => onNavigate(4),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _QuickActionCard(
                    title: 'Add product',
                    subtitle: 'Stock item',
                    svgAsset: AppImages.productsBox,
                    iconBg: AppColors.infoBg,
                    iconColor: AppColors.infoInk,
                    onTap: () => onNavigate(2),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SalesHeroCard extends StatelessWidget {
  const _SalesHeroCard({
    required this.income,
    required this.net,
    this.badgeLabel,
  });

  final num income;
  final num net;
  final String? badgeLabel;

  @override
  Widget build(BuildContext context) {
    final netColor = net >= 0 ? AppColors.salesInk : AppColors.expenseInk;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: AppColors.salesBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: const AppSvgIcon(
                  AppImages.salesTrend,
                  size: 18,
                  color: AppColors.salesBadgeInk,
                ),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  "Today's sales",
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (badgeLabel != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.salesBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    badgeLabel!,
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.salesBadgeInk,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Text(
            money(income),
            style: const TextStyle(
              fontSize: 32,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: -0.6,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.surfaceMuted,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                AppSvgIcon(AppImages.netSavings, size: 18, color: netColor),
                const SizedBox(width: 8),
                const Text(
                  'Net today',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
                const Spacer(),
                Text(
                  money(net),
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: netColor,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _DashboardStatCard extends StatelessWidget {
  const _DashboardStatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.svgAsset,
    required this.iconBg,
    required this.iconColor,
  });

  final String title;
  final String value;
  final String subtitle;
  final String svgAsset;
  final Color iconBg;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(9),
                ),
                alignment: Alignment.center,
                child: AppSvgIcon(svgAsset, size: 16, color: iconColor),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.title,
    required this.subtitle,
    required this.svgAsset,
    required this.iconBg,
    required this.iconColor,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final String svgAsset;
  final Color iconBg;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: AppSvgIcon(svgAsset, size: 20, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
