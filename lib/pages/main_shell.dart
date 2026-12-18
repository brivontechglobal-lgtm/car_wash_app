part of '../main.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.user,
    required this.licenseExpiresAt,
    required this.planDays,
    required this.extensionDays,
  });

  final User user;
  final DateTime licenseExpiresAt;
  final int planDays;
  final int extensionDays;

  @override
  State<MainShell> createState() => _MainShellState();
}
