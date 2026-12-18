import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final _nameController = TextEditingController();
  final _messageController = TextEditingController();

  Box get _box => Hive.box('peopleBox');

  String _key(String name) => name.trim().toLowerCase();

  Map<String, dynamic>? _findPerson(String name) {
    final key = _key(name);
    for (final entry in _box.toMap().entries) {
      final person = entry.value;
      if (person is Map &&
          _key(person['name']?.toString() ?? '') == key) {
        return Map<String, dynamic>.from(person);
      }
    }
    return null;
  }

  void _savePerson() {
    final name = _nameController.text.trim();
    final message = _messageController.text.trim();
    if (name.isEmpty || message.isEmpty) {
      _snack('يرجى إدخال الاسم والرسالة');
      return;
    }

    final existing = _findPerson(name);
    if (existing == null) {
      _box.add({
        'name': name,
        'messages': [message],
      });
    } else {
      final key = _box.toMap().entries
          .firstWhere(
            (entry) =>
                entry.value is Map &&
                _key((entry.value as Map)['name']?.toString() ?? '') ==
                    _key(name),
          )
          .key;
      final messages = List<String>.from(existing['messages'] ?? []);
      messages.add(message);
      _box.put(key, {
        'name': existing['name'],
        'messages': messages,
      });
    }
    _nameController.clear();
    _messageController.clear();
    setState(() {});
  }

  void _deletePerson(dynamic key) {
    _box.delete(key);
    setState(() {});
  }

  void _snack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _messageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('الإدارة')),
      body: ValueListenableBuilder(
        valueListenable: _box.listenable(),
        builder: (_, Box box, __) {
          final entries = box.toMap().entries.toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'اسم الشخص',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _messageController,
                minLines: 2,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'الرسالة',
                  prefixIcon: Icon(Icons.message_outlined),
                ),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _savePerson,
                icon: const Icon(Icons.add),
                label: const Text('إضافة الاسم والرسالة'),
              ),
              const SizedBox(height: 24),
              Text(
                'الأسماء المضافة',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Text(
                    'لا توجد أسماء مضافة',
                    textAlign: TextAlign.center,
                  ),
                ),
              ...entries.map((entry) {
                final person = Map<String, dynamic>.from(entry.value as Map);
                final messages = List<String>.from(person['messages'] ?? []);
                return Card(
                  child: ExpansionTile(
                    leading: const Icon(Icons.person),
                    title: Text(person['name']?.toString() ?? ''),
                    subtitle: Text('${messages.length} رسالة'),
                    trailing: IconButton(
                      tooltip: 'حذف',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _deletePerson(entry.key),
                    ),
                    children: messages
                        .map(
                          (message) => ListTile(
                            dense: true,
                            leading: const Icon(Icons.short_text),
                            title: Text(message),
                          ),
                        )
                        .toList(),
                  ),
                );
              }),
            ],
          );
        },
      ),
    );
  }
}
