part of '../main.dart';

class DeviceSession {
  DeviceSession._();

  static const _prefsKey = 'aju_pos_device_id';
  static String? _cachedId;

  /// Returns a persistent unique ID for this app installation.
  /// Persists across restarts until the app is uninstalled or cache/data cleared.
  static Future<String> getOrCreateId() async {
    if (_cachedId != null) return _cachedId!;
    final prefs = await SharedPreferences.getInstance();
    var id = prefs.getString(_prefsKey);
    if (id == null || id.isEmpty) {
      final rand = math.Random.secure().nextInt(0x7fffffff).toRadixString(36);
      final ts = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
      id = 'dev_${ts}_$rand';
      await prefs.setString(_prefsKey, id);
    }
    _cachedId = id;
    return id;
  }

  /// Releases this device from `users/{uid}.activeDevices` and signs out.
  static Future<void> signOut() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final deviceId = await getOrCreateId();
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({
              'activeDevices': FieldValue.arrayRemove([deviceId]),
            });
      } catch (_) {
        // Best-effort release; always proceed to sign out.
      }
    }
    await FirebaseAuth.instance.signOut();
  }
}

class LicenseGate extends StatefulWidget {
  const LicenseGate({super.key, required this.user});

  final User user;

  @override
  State<LicenseGate> createState() => _LicenseGateState();
}

class _LicenseGateState extends State<LicenseGate> {
  String? _deviceId;
  bool _registering = false;
  bool _takingOver = false;
  bool _wasActive = false;
  bool _syncedProfile = false;
  String? _registerError;

  Map<String, dynamic> _profileFields(Map<String, dynamic>? existing) {
    final existingName = existing?['name']?.toString().trim() ?? '';
    final displayName = widget.user.displayName?.trim() ?? '';
    final email = widget.user.email ?? '';
    final fallbackName = email.contains('@') ? email.split('@').first : email;
    return {
      'uid': widget.user.uid,
      'email': email,
      if (existingName.isEmpty)
        'name': displayName.isNotEmpty ? displayName : fallbackName,
      if (!(existing?.containsKey('maxDevices') ?? false)) 'maxDevices': 1,
    };
  }

  @override
  void initState() {
    super.initState();
    DeviceSession.getOrCreateId().then((id) {
      if (mounted) setState(() => _deviceId = id);
    });
  }

  Future<void> _registerDevice(
    String deviceId,
    Map<String, dynamic> existing,
  ) async {
    if (_registering) return;
    _registering = true;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .update({
            'activeDevices': FieldValue.arrayUnion([deviceId]),
            'lastActiveAt': FieldValue.serverTimestamp(),
            ..._profileFields(existing),
          });
      if (mounted) {
        setState(() {
          _registerError = null;
          _syncedProfile = true;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _registerError = e.toString());
    } finally {
      _registering = false;
    }
  }

  Future<void> _takeOverSession(
    String deviceId,
    Map<String, dynamic> existing,
  ) async {
    if (_takingOver) return;
    setState(() {
      _takingOver = true;
      _registerError = null;
    });
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .update({
            'activeDevices': [deviceId],
            'lastActiveAt': FieldValue.serverTimestamp(),
            ..._profileFields(existing),
          });
      _syncedProfile = true;
    } catch (e) {
      if (mounted) setState(() => _registerError = e.toString());
    } finally {
      if (mounted) setState(() => _takingOver = false);
    }
  }

  Future<void> _ensureProfileFields(Map<String, dynamic> existing) async {
    if (_syncedProfile) return;
    _syncedProfile = true;
    final hasUid = (existing['uid']?.toString().isNotEmpty ?? false);
    final hasName = (existing['name']?.toString().isNotEmpty ?? false);
    final hasEmail = (existing['email']?.toString().isNotEmpty ?? false);
    final hasMaxDevices = existing.containsKey('maxDevices');
    if (hasUid && hasName && hasEmail && hasMaxDevices) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
          .update(_profileFields(existing));
    } catch (_) {
      // Non-blocking metadata sync.
    }
  }

  @override
  Widget build(BuildContext context) {
    final deviceId = _deviceId;
    if (deviceId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(widget.user.uid)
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

        // Device limit enforcement (defaults to 1 device at a time).
        final maxDevices = data['maxDevices'] is int
            ? data['maxDevices'] as int
            : 1;
        final rawDevices = data['activeDevices'];
        final activeDevices = rawDevices is List
            ? rawDevices.map((e) => e.toString()).toList()
            : <String>[];

        if (!activeDevices.contains(deviceId)) {
          if (activeDevices.length >= maxDevices) {
            return StatusPage(
              icon: Icons.devices_other,
              title: _wasActive ? 'Signed out' : 'Device limit reached',
              message: _wasActive
                  ? 'You signed out this device from another login.'
                  : 'This account is limited to $maxDevices '
                        '${maxDevices == 1 ? 'device' : 'devices'} at a time '
                        'and is already active elsewhere.',
              primaryActionLabel: maxDevices > 0
                  ? 'Sign out from other device'
                  : null,
              onPrimaryAction: maxDevices > 0
                  ? () => _takeOverSession(deviceId, data)
                  : null,
              busy: _takingOver,
            );
          }
          if (_registerError != null) {
            return StatusPage(
              icon: Icons.error_outline,
              title: 'Device registration failed',
              message: _registerError!,
            );
          }
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _registerDevice(deviceId, data);
          });
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        _wasActive = true;
        if (!_syncedProfile) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _ensureProfileFields(data);
          });
        }

        final planDays = data['licensePlanDays'] is int
            ? data['licensePlanDays'] as int
            : 30;
        final extensionDays = data['licenseExtensionDays'] is int
            ? data['licenseExtensionDays'] as int
            : 0;
        return MainShell(
          user: widget.user,
          userName: (data['name']?.toString().trim().isNotEmpty ?? false)
              ? data['name'].toString().trim()
              : (widget.user.displayName?.trim().isNotEmpty ?? false)
              ? widget.user.displayName!.trim()
              : (widget.user.email ?? 'there').split('@').first,
          shopName: (data['shopName']?.toString().trim().isNotEmpty ?? false)
              ? data['shopName'].toString().trim()
              : 'Ikigai Car Wash',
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
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.busy = false,
  });

  final String title;
  final String message;
  final IconData icon;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final bool busy;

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
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: CircleAvatar(
                        radius: 36,
                        backgroundColor: AppColors.error.withValues(alpha: 0.1),
                        child: Icon(icon, size: 36, color: AppColors.error),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      title,
                      textAlign: TextAlign.center,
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
                    if (primaryActionLabel != null &&
                        onPrimaryAction != null) ...[
                      FilledButton.icon(
                        onPressed: busy ? null : onPrimaryAction,
                        icon: busy
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppColors.onPrimary,
                                ),
                              )
                            : const Icon(Icons.devices),
                        label: Text(primaryActionLabel!),
                      ),
                      const SizedBox(height: 10),
                    ],
                    OutlinedButton.icon(
                      onPressed: busy ? null : () => DeviceSession.signOut(),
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
