part of '../main.dart';

class CollectionPage extends StatelessWidget {
  const CollectionPage({
    super.key,
    required this.collection,
    required this.title,
    required this.singular,
    required this.icon,
    required this.fields,
    required this.trailingField,
    required this.subtitleFields,
    this.trailingLabel,
  });

  final String collection;
  final String title;
  final String singular;
  final IconData icon;
  final List<FieldSpec> fields;
  final String trailingField;
  final String? trailingLabel;
  final List<String> subtitleFields;

  @override
  Widget build(BuildContext context) {
    return ContentWrap(
      child: Column(
        children: [
          PageHeader(
            title: title,
            action: FilledButton.icon(
              onPressed: () => _showCreate(context),
              icon: const Icon(Icons.add),
              label: Text('Add $singular'),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection(collection)
                  .orderBy('createdAt', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('${snapshot.error}'));
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data!.docs;
                if (docs.isEmpty) {
                  return EmptyState(icon: icon, text: 'No $title yet');
                }
                return ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final data = docs[i].data();
                    final name = data['name']?.toString() ?? docs[i].id;
                    final sub = subtitleFields
                        .map((f) => data[f]?.toString() ?? '')
                        .where((s) => s.isNotEmpty)
                        .join('  •  ');
                    final value = money(toNum(data[trailingField]));
                    return Card(
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primary.withValues(
                            alpha: 0.1,
                          ),
                          child: Icon(icon, color: AppColors.primary),
                        ),
                        title: Text(
                          name,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: sub.isEmpty ? null : Text(sub),
                        trailing: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (trailingLabel != null)
                              Text(
                                trailingLabel!,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            Text(
                              value,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCreate(BuildContext context) async {
    final result = await showFieldsDialog(
      context,
      title: 'Add $singular',
      fields: fields,
    );
    if (result == null) return;
    final data = <String, dynamic>{
      for (final f in fields)
        f.key: f.numeric ? (num.tryParse(result[f.key]!) ?? 0) : result[f.key],
      'createdAt': FieldValue.serverTimestamp(),
    };
    await FirebaseFirestore.instance.collection(collection).add(data);
  }
}
