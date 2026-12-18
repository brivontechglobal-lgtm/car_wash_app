part of '../main.dart';

class LicenseGate extends StatelessWidget {
  const LicenseGate({super.key, required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final data = snapshot.data?.data();
        final expires = data?['licenseExpiresAt'];
        if (data == null || expires is! Timestamp) {
          return const StatusPage(
            icon: Icons.help_outline,
            title: 'License unavailable',
            message:
                'Ask an administrator to set your Firebase license expiry.',
          );
        }
        if (!expires.toDate().isAfter(DateTime.now())) {
          return const StatusPage(
            icon: Icons.lock_clock,
            title: 'License expired',
            message: 'This account license is no longer active.',
          );
        }
        final planDays = data['licensePlanDays'] is int
            ? data['licensePlanDays'] as int
            : 30;
        final extensionDays = data['licenseExtensionDays'] is int
            ? data['licenseExtensionDays'] as int
            : 0;
        return MainShell(
          user: user,
          licenseExpiresAt: expires.toDate(),
          planDays: planDays,
          extensionDays: extensionDays,
        );
      },
    );
  }
}

class StatusPage extends StatelessWidget {
  const StatusPage({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.info_outline,
  });

  final String title;
  final String message;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircleAvatar(
                      radius: 36,
                      backgroundColor: AppColors.error.withValues(alpha: 0.1),
                      child: Icon(icon, size: 36, color: AppColors.error),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 24),
                    OutlinedButton.icon(
                      onPressed: () => FirebaseAuth.instance.signOut(),
                      icon: const Icon(Icons.logout),
                      label: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
