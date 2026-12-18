import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'constants/app_colors.dart';
import 'constants/app_images.dart';
import 'constants/app_theme.dart';
import 'firebase_options.dart';

part 'pages/login_page.dart';
part 'pages/auth_pages.dart';
part 'pages/main_shell.dart';
part 'pages/dashboard_page.dart';
part 'pages/collection_page.dart';
part 'pages/billing_page.dart';
part 'pages/expenses_page.dart';
part 'pages/reports_page.dart';
part 'pages/profile_page.dart';

// ─────────────────────────────────────────────────────────────────────────────
// App entry
// ─────────────────────────────────────────────────────────────────────────────

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: kIsWeb ? DefaultFirebaseOptions.currentPlatform : null,
  );
  runApp(const CarWashApp());
}

class CarWashApp extends StatelessWidget {
  const CarWashApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CarWash',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: StreamBuilder<User?>(
        stream: FirebaseAuth.instance.authStateChanges(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.data == null) return const LoginPage();
          return LicenseGate(user: snapshot.data!);
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Shared helpers & small widgets
// ─────────────────────────────────────────────────────────────────────────────

String money(num v) => '₹${v.toStringAsFixed(v % 1 == 0 ? 0 : 2)}';

String _two(int n) => n.toString().padLeft(2, '0');
String fmtDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';
String fmtDateTime(DateTime d) =>
    '${fmtDate(d)}  ${_two(d.hour)}:${_two(d.minute)}';

num toNum(dynamic v) => num.tryParse('${v ?? 0}') ?? 0;

DateTime periodStart(String period) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  switch (period) {
    case 'Monthly':
      return DateTime(now.year, now.month, 1);
    case 'Weekly':
      return today.subtract(Duration(days: now.weekday - 1));
    default:
      return today;
  }
}

class AppSvgIcon extends StatelessWidget {
  const AppSvgIcon(
    this.assetPath, {
    super.key,
    this.size = 22,
    this.color,
  });

  final String assetPath;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final tint = color ?? IconTheme.of(context).color;
    return SvgPicture.asset(
      assetPath,
      width: size,
      height: size,
      colorFilter: tint == null
          ? null
          : ColorFilter.mode(tint, BlendMode.srcIn),
    );
  }
}

/// Centers content and caps its width so big screens don't look stretched.
class ContentWrap extends StatelessWidget {
  const ContentWrap({super.key, required this.child, this.maxWidth = 1100});

  final Widget child;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Lays children out in equal-width columns that adapt to available width.
class CardGrid extends StatelessWidget {
  const CardGrid({
    super.key,
    required this.children,
    this.minItemWidth = 220,
    this.spacing = 12,
  });

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final cols = math.max(
          1,
          ((c.maxWidth + spacing) / (minItemWidth + spacing)).floor(),
        );
        final w = (c.maxWidth - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [for (final c in children) SizedBox(width: w, child: c)],
        );
      },
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
  });

  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                if (subtitle != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle!,
                      style: t.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (action != null) ...[const SizedBox(width: 12), action!],
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 36,
            backgroundColor: AppColors.primary.withValues(alpha: 0.08),
            child: Icon(icon, size: 34, color: AppColors.primary),
          ),
          const SizedBox(height: 14),
          Text(text, style: Theme.of(context).textTheme.titleMedium),
        ],
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    this.color = AppColors.primary,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: t.labelMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    value,
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class LicenseCard extends StatelessWidget {
  const LicenseCard({
    super.key,
    required this.expiresAt,
    required this.planDays,
    required this.extensionDays,
  });

  final DateTime expiresAt;
  final int planDays;
  final int extensionDays;

  @override
  Widget build(BuildContext context) {
    final remaining = math.max(0, expiresAt.difference(DateTime.now()).inDays);
    final total = math.max(1, planDays + extensionDays);
    final progress = (remaining / total).clamp(0.0, 1.0);
    final low = remaining <= 5;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: low
              ? [AppColors.licenseLowStart, AppColors.licenseLowEnd]
              : [AppColors.primaryDark, AppColors.primary],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.verified_user_outlined,
                color: AppColors.onPrimaryMuted,
              ),
              const SizedBox(width: 8),
              const Text(
                'License',
                style: TextStyle(color: AppColors.onPrimaryMuted, fontSize: 14),
              ),
              const Spacer(),
              Text(
                '$planDays-day plan'
                '${extensionDays > 0 ? '  +$extensionDays ext.' : ''}',
                style: const TextStyle(
                  color: AppColors.onPrimaryMuted,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            '$remaining days left',
            style: const TextStyle(
              color: AppColors.onPrimary,
              fontSize: 30,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Expires ${fmtDate(expiresAt.toLocal())}',
            style: const TextStyle(color: AppColors.onPrimaryMuted),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.onPrimaryTrack,
              valueColor: const AlwaysStoppedAnimation(AppColors.onPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

class FieldSpec {
  const FieldSpec(
    this.key,
    this.label, {
    this.numeric = false,
    this.required = false,
    this.icon,
    this.keyboard,
  });

  final String key;
  final String label;
  final bool numeric;
  final bool required;
  final IconData? icon;
  final TextInputType? keyboard;
}

/// Generic "fill a few fields" dialog. Returns the trimmed text per field key.
Future<Map<String, String>?> showFieldsDialog(
  BuildContext context, {
  required String title,
  required List<FieldSpec> fields,
}) {
  return showDialog<Map<String, String>>(
    context: context,
    builder: (_) => _FieldsDialog(title: title, fields: fields),
  );
}

class _FieldsDialog extends StatefulWidget {
  const _FieldsDialog({required this.title, required this.fields});

  final String title;
  final List<FieldSpec> fields;

  @override
  State<_FieldsDialog> createState() => _FieldsDialogState();
}

class _FieldsDialogState extends State<_FieldsDialog> {
  final _formKey = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _c = {
    for (final f in widget.fields) f.key: TextEditingController(),
  };

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 420,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 4),
                for (final f in widget.fields)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: TextFormField(
                      controller: _c[f.key],
                      keyboardType:
                          f.keyboard ??
                          (f.numeric
                              ? const TextInputType.numberWithOptions(
                                  decimal: true,
                                )
                              : TextInputType.text),
                      decoration: InputDecoration(
                        labelText: f.label,
                        prefixIcon: f.icon == null ? null : Icon(f.icon),
                      ),
                      validator: (v) {
                        final t = (v ?? '').trim();
                        if (f.required && t.isEmpty) return 'Required';
                        if (f.numeric &&
                            t.isNotEmpty &&
                            num.tryParse(t) == null) {
                          return 'Enter a number';
                        }
                        return null;
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, {
              for (final e in _c.entries) e.key: e.value.text.trim(),
            });
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Login
// ─────────────────────────────────────────────────────────────────────────────

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _hide = true;
  String? _error;

  Future<void> _login() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _email.text.trim(),
        password: _password.text,
      );
    } on FirebaseAuthException catch (e) {
      setState(() => _error = e.message ?? e.code);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 850;
    final t = Theme.of(context).textTheme;

    final form = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: AutofillGroup(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!wide)
                  Center(
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      margin: const EdgeInsets.only(bottom: 16),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.local_car_wash,
                        size: 36,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                Text(
                  'Welcome back',
                  style: t.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Sign in to manage your car wash',
                  style: t.bodyMedium?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 24),
                TextField(
                  controller: _email,
                  autofillHints: const [AutofillHints.email],
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _password,
                  autofillHints: const [AutofillHints.password],
                  obscureText: _hide,
                  onSubmitted: (_) => _login(),
                  decoration: InputDecoration(
                    labelText: 'Password',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _hide ? Icons.visibility_off : Icons.visibility,
                      ),
                      onPressed: () => setState(() => _hide = !_hide),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 18,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: _busy ? null : _login,
                  child: _busy
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Sign in'),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      body: wide
          ? Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.primaryDark, AppColors.primary],
                      ),
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.all(48),
                    child: const Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.local_car_wash,
                          size: 96,
                          color: AppColors.onPrimary,
                        ),
                        SizedBox(height: 24),
                        Text(
                          'CarWash Management',
                          style: TextStyle(
                            color: AppColors.onPrimary,
                            fontSize: 34,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 12),
                        Text(
                          'Billing • Products • Accounts • Reports',
                          style: TextStyle(
                            color: AppColors.onPrimaryMuted,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Expanded(flex: 4, child: Center(child: form)),
              ],
            )
          : SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: form,
                ),
              ),
            ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// License gate
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// Main shell (responsive navigation)
// ─────────────────────────────────────────────────────────────────────────────

class _Dest {
  const _Dest(
    this.label,
    this.icon,
    this.selectedIcon, {
    this.svgAsset,
  });
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String? svgAsset;

  Widget buildIcon({required bool selected, required Color color}) {
    if (svgAsset != null) {
      return AppSvgIcon(svgAsset!, size: 20, color: color);
    }
    return Icon(selected ? selectedIcon : icon, size: 21, color: color);
  }
}

// Page order: 0 Dashboard, 1 Billing, 2 Products, 3 Accounts,
// 4 Expenses, 5 Reports, 6 Profile
const _dests = [
  _Dest(
    'Dashboard',
    Icons.dashboard_outlined,
    Icons.dashboard,
    svgAsset: AppImages.dashboardGrid,
  ),
  _Dest(
    'Billing',
    Icons.receipt_long_outlined,
    Icons.receipt_long,
    svgAsset: AppImages.billsReceipt,
  ),
  _Dest(
    'Products',
    Icons.inventory_2_outlined,
    Icons.inventory_2,
    svgAsset: AppImages.productsBox,
  ),
  _Dest(
    'Accounts',
    Icons.people_outline,
    Icons.people,
    svgAsset: AppImages.accountsGroup,
  ),
  _Dest(
    'Expenses',
    Icons.payments_outlined,
    Icons.payments,
    svgAsset: AppImages.addExpense,
  ),
  _Dest('Reports', Icons.bar_chart_outlined, Icons.bar_chart),
  _Dest('Profile', Icons.person_outline, Icons.person),
];

class _MainShellState extends State<MainShell> {
  int _index = 0;

  void _go(int i) => setState(() => _index = i);

  void _openMore() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final i in [4, 5, 6])
              ListTile(
                leading: _dests[i].buildIcon(
                  selected: false,
                  color: AppColors.textPrimary,
                ),
                title: Text(_dests[i].label),
                onTap: () {
                  Navigator.pop(ctx);
                  _go(i);
                },
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 800;

    final pages = <Widget>[
      DashboardPage(
        user: widget.user,
        licenseExpiresAt: widget.licenseExpiresAt,
        planDays: widget.planDays,
        extensionDays: widget.extensionDays,
        onNavigate: _go,
      ),
      const BillingPage(),
      const CollectionPage(
        collection: 'products',
        title: 'Products',
        singular: 'Product',
        icon: Icons.inventory_2_outlined,
        fields: [
          FieldSpec('name', 'Name', required: true, icon: Icons.label_outline),
          FieldSpec(
            'price',
            'Price',
            numeric: true,
            required: true,
            icon: Icons.currency_rupee,
          ),
        ],
        trailingField: 'price',
        subtitleFields: [],
      ),
      const CollectionPage(
        collection: 'accounts',
        title: 'Customer Accounts',
        singular: 'Account',
        icon: Icons.person_outline,
        fields: [
          FieldSpec('name', 'Name', required: true, icon: Icons.person_outline),
          FieldSpec(
            'phone',
            'Phone',
            keyboard: TextInputType.phone,
            icon: Icons.phone_outlined,
          ),
          FieldSpec(
            'email',
            'Email',
            keyboard: TextInputType.emailAddress,
            icon: Icons.mail_outline,
          ),
          FieldSpec(
            'balance',
            'Opening balance',
            numeric: true,
            icon: Icons.account_balance_wallet_outlined,
          ),
        ],
        trailingField: 'balance',
        trailingLabel: 'Balance',
        subtitleFields: ['phone', 'email'],
      ),
      const ExpensesPage(),
      const ReportsPage(),
      ProfilePage(
        user: widget.user,
        licenseExpiresAt: widget.licenseExpiresAt,
        planDays: widget.planDays,
        extensionDays: widget.extensionDays,
      ),
    ];

    final body = ColoredBox(
      color: AppColors.background,
      child: SafeArea(top: false, child: pages[_index]),
    );

    if (wide) {
      final extended = width >= 1200;
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              extended: extended,
              labelType: extended ? null : NavigationRailLabelType.selected,
              selectedIndex: _index,
              onDestinationSelected: _go,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      alignment: Alignment.center,
                      child: const AppSvgIcon(
                        AppImages.carWash,
                        size: 20,
                        color: AppColors.onPrimary,
                      ),
                    ),
                    if (extended) ...[
                      const SizedBox(width: 10),
                      const Text(
                        'CarWash',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              trailing: Expanded(
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Tooltip(
                      message: 'Sign out',
                      child: InkWell(
                        onTap: () => FirebaseAuth.instance.signOut(),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: AppColors.surfaceSubtle,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.border),
                          ),
                          alignment: Alignment.center,
                          child: const AppSvgIcon(
                            AppImages.logout,
                            size: 18,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              destinations: [
                for (final d in _dests)
                  NavigationRailDestination(
                    icon: d.buildIcon(
                      selected: false,
                      color: AppColors.navInactive,
                    ),
                    selectedIcon: d.buildIcon(
                      selected: true,
                      color: AppColors.primary,
                    ),
                    label: Text(d.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1, color: AppColors.border),
            Expanded(child: body),
          ],
        ),
      );
    }

    // Phone layout: 4 primary tabs + "More"
    final navIndex = _index < 4 ? _index : 4;
    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 62,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              alignment: Alignment.center,
              child: const AppSvgIcon(
                AppImages.carWash,
                size: 20,
                color: AppColors.onPrimary,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              _dests[_index].label,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1, color: AppColors.border),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Tooltip(
                message: 'Sign out',
                child: InkWell(
                  onTap: () => FirebaseAuth.instance.signOut(),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSubtle,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    alignment: Alignment.center,
                    child: const AppSvgIcon(
                      AppImages.logout,
                      size: 18,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: body,
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          selectedIndex: navIndex,
          onDestinationSelected: (v) => v == 4 ? _openMore() : _go(v),
          destinations: [
            for (final i in [0, 1, 2, 3])
              NavigationDestination(
                icon: _dests[i].buildIcon(
                  selected: false,
                  color: AppColors.navInactive,
                ),
                selectedIcon: _dests[i].buildIcon(
                  selected: true,
                  color: AppColors.primary,
                ),
                label: _dests[i].label,
              ),
            const NavigationDestination(
              icon: Icon(Icons.more_horiz, size: 22),
              label: 'More',
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Dashboard
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// Products / Accounts (generic collection page)
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// Billing
// ─────────────────────────────────────────────────────────────────────────────

class _BillDialogState extends State<_BillDialog> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _service = TextEditingController();
  final _price = TextEditingController();
  final _qty = TextEditingController(text: '1');
  String? _accountId;
  String? _productId;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.accounts.isNotEmpty) _accountId = widget.accounts.first.id;
    if (widget.products.isNotEmpty) _productId = widget.products.first.id;
    for (final c in [_qty, _price]) {
      c.addListener(() => setState(() {}));
    }
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _service, _price, _qty]) {
      c.dispose();
    }
    super.dispose();
  }

  num get _unitPrice {
    if (widget.products.isEmpty) return num.tryParse(_price.text) ?? 0;
    final p = widget.products.firstWhere((d) => d.id == _productId).data();
    return toNum(p['price']);
  }

  num get _total => (num.tryParse(_qty.text) ?? 0) * _unitPrice;

  void _submit() {
    final qty = num.tryParse(_qty.text) ?? 0;
    if (widget.accounts.isEmpty && _name.text.trim().isEmpty) {
      return setState(() => _error = 'Enter the customer name');
    }
    if (widget.products.isEmpty && _service.text.trim().isEmpty) {
      return setState(() => _error = 'Enter the product / service name');
    }
    if (qty <= 0) return setState(() => _error = 'Quantity must be above 0');
    Navigator.pop(
      context,
      _BillResult(
        accountId: widget.accounts.isEmpty ? null : _accountId,
        productId: widget.products.isEmpty ? null : _productId,
        newAccountName: _name.text.trim(),
        newAccountPhone: _phone.text.trim(),
        newAccountEmail: _email.text.trim(),
        newProductName: _service.text.trim(),
        newProductPrice: num.tryParse(_price.text) ?? 0,
        quantity: qty,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('Create Bill'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 4),
              Text('Customer', style: t.labelLarge),
              const SizedBox(height: 8),
              if (widget.accounts.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _accountId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Customer account',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  items: [
                    for (final d in widget.accounts)
                      DropdownMenuItem(
                        value: d.id,
                        child: Text(
                          '${d.data()['name'] ?? d.id}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _accountId = v),
                )
              else ...[
                Text(
                  'No customer account yet — add one:',
                  style: t.bodySmall?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(labelText: 'Phone'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
              ],
              const SizedBox(height: 18),
              Text('Service', style: t.labelLarge),
              const SizedBox(height: 8),
              if (widget.products.isNotEmpty)
                DropdownButtonFormField<String>(
                  initialValue: _productId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Product / service',
                    prefixIcon: Icon(Icons.local_car_wash_outlined),
                  ),
                  items: [
                    for (final d in widget.products)
                      DropdownMenuItem(
                        value: d.id,
                        child: Text(
                          '${d.data()['name'] ?? d.id}  •  ${money(toNum(d.data()['price']))}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (v) => setState(() => _productId = v),
                )
              else ...[
                Text(
                  'No product yet — add one:',
                  style: t.bodySmall?.copyWith(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _service,
                  decoration: const InputDecoration(
                    labelText: 'Product / service',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _price,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(labelText: 'Price'),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Quantity',
                  prefixIcon: Icon(Icons.numbers),
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Text('Total', style: TextStyle(fontSize: 15)),
                    const Spacer(),
                    Text(
                      money(_total),
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save bill')),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Expenses
// ─────────────────────────────────────────────────────────────────────────────

// ─────────────────────────────────────────────────────────────────────────────
// Reports
// ─────────────────────────────────────────────────────────────────────────────

class _ReportsPageState extends State<ReportsPage> {
  String _period = 'Daily';

  @override
  Widget build(BuildContext context) {
    final start = Timestamp.fromDate(periodStart(_period));
    final db = FirebaseFirestore.instance;

    return ContentWrap(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const PageHeader(title: 'Reports', subtitle: 'Income vs expenses'),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'Daily', label: Text('Daily')),
                ButtonSegment(value: 'Weekly', label: Text('Weekly')),
                ButtonSegment(value: 'Monthly', label: Text('Monthly')),
              ],
              selected: {_period},
              onSelectionChanged: (s) => setState(() => _period = s.first),
            ),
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
                  if (sales.hasError || exp.hasError) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text('${sales.error ?? exp.error}'),
                    );
                  }
                  if (!sales.hasData || !exp.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(48),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  num income = 0, expense = 0;
                  for (final d in sales.data!.docs) {
                    income += toNum(d.data()['total']);
                  }
                  for (final d in exp.data!.docs) {
                    expense += toNum(d.data()['amount']);
                  }
                  final net = income - expense;
                  final maxV = math.max(1, math.max(income, expense));
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      children: [
                        CardGrid(
                          minItemWidth: 200,
                          children: [
                            StatCard(
                              title: 'Sales / income',
                              value: money(income),
                              icon: Icons.trending_up,
                              color: AppColors.success,
                            ),
                            StatCard(
                              title: 'Expenses',
                              value: money(expense),
                              icon: Icons.trending_down,
                              color: AppColors.warning,
                            ),
                            StatCard(
                              title: 'Net profit',
                              value: money(net),
                              icon: Icons.savings_outlined,
                              color: net >= 0
                                  ? AppColors.positive
                                  : AppColors.error,
                            ),
                            StatCard(
                              title: 'Bills',
                              value: '${sales.data!.docs.length}',
                              icon: Icons.receipt_long,
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '$_period overview',
                                  style: Theme.of(context).textTheme.titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 16),
                                _Bar(
                                  label: 'Income',
                                  value: income,
                                  ratio: income / maxV,
                                  color: AppColors.success,
                                ),
                                const SizedBox(height: 14),
                                _Bar(
                                  label: 'Expenses',
                                  value: expense,
                                  ratio: expense / maxV,
                                  color: AppColors.warning,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Profile
// ─────────────────────────────────────────────────────────────────────────────
