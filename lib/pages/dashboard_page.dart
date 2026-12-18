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
    final t = Theme.of(context).textTheme;
    final name = (user.email ?? 'there').split('@').first;
    final start = Timestamp.fromDate(periodStart('Daily'));
    final db = FirebaseFirestore.instance;

    return ContentWrap(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Hello, $name 👋',
            style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            "Here's how today is going",
            style: t.bodyMedium?.copyWith(color: Colors.black54),
          ),
          const SizedBox(height: 16),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: db
                .collection('purchases')
                .where('createdAt', isGreaterThanOrEqualTo: start)
                .snapshots(),
            builder: (context, sales) {
              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: db
                    .collection('expenses')
                    .where('createdAt', isGreaterThanOrEqualTo: start)
                    .snapshots(),
                builder: (context, exp) {
                  num income = 0, expense = 0;
                  final bills = sales.data?.docs.length ?? 0;
                  for (final d in sales.data?.docs ?? []) {
                    income += toNum(d.data()['total']);
                  }
                  for (final d in exp.data?.docs ?? []) {
                    expense += toNum(d.data()['amount']);
                  }
                  return CardGrid(
                    minItemWidth: 160,
                    children: [
                      StatCard(
                        title: "Today's sales",
                        value: money(income),
                        icon: Icons.trending_up,
                        color: Colors.green,
                      ),
                      StatCard(
                        title: "Today's expenses",
                        value: money(expense),
                        icon: Icons.trending_down,
                        color: Colors.orange,
                      ),
                      StatCard(
                        title: 'Bills today',
                        value: '$bills',
                        icon: Icons.receipt_long,
                      ),
                      StatCard(
                        title: 'Net today',
                        value: money(income - expense),
                        icon: Icons.savings_outlined,
                        color: income - expense >= 0 ? Colors.teal : Colors.red,
                      ),
                    ],
                  );
                },
              );
            },
          ),
          const SizedBox(height: 20),
          Text(
            'Quick actions',
            style: t.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          CardGrid(
            minItemWidth: 160,
            children: [
              _ActionTile(
                icon: Icons.add_shopping_cart,
                label: 'New billing',
                onTap: () => onNavigate(1),
              ),
              _ActionTile(
                icon: Icons.inventory_2_outlined,
                label: 'Products',
                onTap: () => onNavigate(2),
              ),
              _ActionTile(
                icon: Icons.people_outline,
                label: 'Accounts',
                onTap: () => onNavigate(3),
              ),
              _ActionTile(
                icon: Icons.remove_circle_outline,
                label: 'Add expense',
                onTap: () => onNavigate(4),
              ),
              _ActionTile(
                icon: Icons.assessment_outlined,
                label: 'Reports',
                onTap: () => onNavigate(5),
              ),
              _ActionTile(
                icon: Icons.person_outline,
                label: 'Profile',
                onTap: () => onNavigate(6),
              ),
            ],
          ),
          const SizedBox(height: 20),
          LicenseCard(
            expiresAt: licenseExpiresAt,
            planDays: planDays,
            extensionDays: extensionDays,
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
          child: Column(
            children: [
              Icon(icon, size: 28, color: _brand),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
