import 'package:safishoe_app/core/widget/app_loading.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:safishoe_app/core/utils/error_text.dart';
import 'package:safishoe_app/core/widget/app_dropdown.dart';
import '../data/branch_counter_model.dart';
import 'branch_counter_providers.dart';

/// Superadmin: branch ke counters — naya counter, naam, manager assign.
/// (Ek branch mein max 2 managers; har counter ka apna cash counter.)
class BranchCountersDialog extends ConsumerStatefulWidget {
  final String branchId;
  final String branchName;
  const BranchCountersDialog({
    super.key,
    required this.branchId,
    required this.branchName,
  });

  @override
  ConsumerState<BranchCountersDialog> createState() =>
      _BranchCountersDialogState();
}

class _BranchCountersDialogState extends ConsumerState<BranchCountersDialog> {
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      ref.invalidate(branchCountersProvider(widget.branchId));
      ref.invalidate(branchManagersProvider(widget.branchId));
    } catch (e) {
      if (mounted) setState(() => _error = friendlyError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _edit({BranchCounter? counter}) async {
    // Har baar taaza list — abhi abhi assign kiya hua manager bhi dikhe.
    setState(() {
      _busy = true;
      _error = null;
    });
    List<CounterManagerOption> managers;
    List<BranchCounter> current;
    try {
      managers = await ref.refresh(
        branchManagersProvider(widget.branchId).future,
      );
      current = await ref.refresh(
        branchCountersProvider(widget.branchId).future,
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = friendlyError(e);
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    final taken = {
      for (final c in current)
        if (c.managerId != null && c.id != counter?.id) c.managerId!,
    };
    final free = [
      for (final m in managers)
        if (!taken.contains(m.id)) m,
    ];

    final result = await showDialog<({String name, String? managerId})>(
      context: context,
      builder: (_) => _CounterForm(counter: counter, managers: free),
    );
    if (result == null) return;
    await _run(
      () => counter == null
          ? ref
                .read(branchCounterDatasourceProvider)
                .create(
                  branchId: widget.branchId,
                  name: result.name,
                  managerId: result.managerId,
                )
          : ref
                .read(branchCounterDatasourceProvider)
                .update(
                  id: counter.id,
                  name: result.name,
                  managerId: result.managerId,
                ),
    );
  }

  Future<void> _delete(BranchCounter c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete counter?'),
        content: Text(
          '"${c.name}" will be removed. New sales and payments will go to the branch\'s first counter. Past records stay as they are.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => ref.read(branchCounterDatasourceProvider).delete(c.id));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(branchCountersProvider(widget.branchId));
    final counters = async.value ?? const <BranchCounter>[];
    return AlertDialog(
      title: Text('Counters — ${widget.branchName}'),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Each counter has its own manager and its own cash counter. A branch can have at most 2 managers.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),
            if (async.isLoading && counters.isEmpty)
              const AppLoading()
            else
              for (var i = 0; i < counters.length; i++)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(
                    counters[i].name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    (counters[i].managerName ?? '').isEmpty
                        ? 'No manager assigned'
                        : 'Manager: ${counters[i].managerName}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: 'Edit',
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: _busy
                            ? null
                            : () => _edit(counter: counters[i]),
                      ),
                      // Pehla counter default hai — delete nahi hota.
                      if (i > 0)
                        IconButton(
                          tooltip: 'Delete',
                          icon: Icon(
                            Icons.delete_outline,
                            size: 18,
                            color: Colors.red.shade400,
                          ),
                          onPressed: _busy ? null : () => _delete(counters[i]),
                        ),
                    ],
                  ),
                ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        FilledButton.icon(
          onPressed: _busy ? null : () => _edit(),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add Counter'),
        ),
      ],
    );
  }
}

class _CounterForm extends StatefulWidget {
  final BranchCounter? counter;
  final List<CounterManagerOption> managers;
  const _CounterForm({this.counter, required this.managers});

  @override
  State<_CounterForm> createState() => _CounterFormState();
}

class _CounterFormState extends State<_CounterForm> {
  late final _name = TextEditingController(text: widget.counter?.name ?? '');
  String? _managerId;
  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _managerId = widget.counter?.managerId;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Pehle se assigned manager (is counter ka) bhi list mein rahe.
    final options = [...widget.managers];
    final cur = widget.counter;
    if (cur?.managerId != null && !options.any((m) => m.id == cur!.managerId)) {
      options.add(CounterManagerOption(cur!.managerId!, cur.managerName ?? ''));
    }
    CounterManagerOption? selected;
    for (final m in options) {
      if (m.id == _managerId) selected = m;
    }
    return AlertDialog(
      title: Text(widget.counter == null ? 'Add Counter' : 'Edit Counter'),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Counter name',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    (v ?? '').trim().isEmpty ? 'Enter a counter name' : null,
              ),
              const SizedBox(height: 12),
              AppSearchDropdown<CounterManagerOption?>(
                label: 'Manager',
                items: [null, ...options],
                selectedItem: selected,
                itemLabel: (m) => m == null ? 'No manager' : m.name,
                onChanged: (m) => setState(() => _managerId = m?.id),
              ),
              if (options.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'No free manager in this branch. Assign a manager to the branch under Users first.',
                    style: TextStyle(fontSize: 12, color: Colors.grey),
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
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.pop(context, (
              name: _name.text.trim(),
              managerId: _managerId,
            ));
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
