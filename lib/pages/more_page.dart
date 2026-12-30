part of '../main.dart';

class MorePage extends StatelessWidget {
  const MorePage({
    super.key,
    required this.user,
    required this.userName,
    required this.shopName,
    required this.licenseExpiresAt,
    required this.planDays,
    required this.extensionDays,
  });

  final User user;
  final String userName;
  final String shopName;
  final DateTime licenseExpiresAt;
  final int planDays;
  final int extensionDays;

  @override
  Widget build(BuildContext context) {
    final email = user.email ?? 'User';
    final name = userName;
    final remaining = math.max(
      0,
      licenseExpiresAt.difference(DateTime.now()).inDays,
    );
    final low = remaining <= 5;

    return ContentWrap(
      maxWidth: 760,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    alignment: Alignment.center,
                    child: const AppSvgIcon(
                      AppImages.carWash,
                      size: 24,
                      color: AppColors.onPrimary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          shopName,
                          style: AppTheme.title(16),
                        ),
                        Text(
                          'Owner: $name · $email',
                          style: AppTheme.body(12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'License & compliance',
            style: AppTheme.label(12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Shop Trade License',
                              style: AppTheme.title(16),
                            ),
                            Text(
                              '$planDays-day plan'
                              '${extensionDays > 0 ? ' · +$extensionDays ext.' : ''}',
                              style: AppTheme.mono(12),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: low
                              ? AppColors.expenseBg
                              : AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$remaining ${remaining == 1 ? 'day' : 'days'} left',
                          style: AppTheme.label(
                            12,
                            color: low
                                ? AppColors.expenseInk
                                : AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Expiry date', style: AppTheme.body(12)),
                        Text(
                          fmtDatePretty(licenseExpiresAt.toLocal()),
                          style: AppTheme.label(12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Reports & management',
            style: AppTheme.label(12, color: AppColors.textSecondary),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.summarize_outlined,
                    color: AppColors.salesInk,
                  ),
                  title: Text(
                    'Daily sales & expense report',
                    style: AppTheme.label(14),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const DailyReportPage(),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  leading: const Icon(
                    Icons.schedule,
                    color: AppColors.primary,
                  ),
                  title: Text('Credits', style: AppTheme.label(14)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const CreditsPage(),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  leading: const AppSvgIcon(
                    AppImages.addExpense,
                    size: 20,
                    color: AppColors.expenseInk,
                  ),
                  title: Text('Expenses', style: AppTheme.label(14)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(
                          title: Text('Expenses', style: AppTheme.title(16)),
                          bottom: const PreferredSize(
                            preferredSize: Size.fromHeight(1),
                            child: Divider(height: 1, color: AppColors.border),
                          ),
                        ),
                        body: const ExpensesPage(),
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  leading: const Icon(
                    Icons.bar_chart_outlined,
                    color: AppColors.info,
                  ),
                  title: Text(
                    'Period reports',
                    style: AppTheme.label(14),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => Scaffold(
                        appBar: AppBar(
                          title: Text('Reports', style: AppTheme.title(16)),
                          bottom: const PreferredSize(
                            preferredSize: Size.fromHeight(1),
                            child: Divider(height: 1, color: AppColors.border),
                          ),
                        ),
                        body: const ReportsPage(),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          OutlinedButton.icon(
            onPressed: () => DeviceSession.signOut(),
            icon: const AppSvgIcon(
              AppImages.logout,
              size: 18,
              color: AppColors.textPrimary,
            ),
            label: Text('Sign out', style: AppTheme.label(14)),
          ),
        ],
      ),
    );
  }
}
