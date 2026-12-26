import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme.dart';
import '../../core/ui_kit.dart';
import 'split_providers.dart';

/// Pass [friendId] and [currentName] to rename; leave them out to add.
Future<void> showFriendSheet(
  BuildContext context, {
  String? friendId,
  String? currentName,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _FriendSheet(friendId: friendId, currentName: currentName),
  );
}

class _FriendSheet extends ConsumerStatefulWidget {
  const _FriendSheet({this.friendId, this.currentName});
  final String? friendId;
  final String? currentName;

  @override
  ConsumerState<_FriendSheet> createState() => _FriendSheetState();
}

class _FriendSheetState extends ConsumerState<_FriendSheet> {
  late final TextEditingController _name =
      TextEditingController(text: widget.currentName ?? '');
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter a name.');
      return;
    }

    final nav = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(splitRepoProvider);
    final renaming = widget.friendId != null;

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (renaming) {
        await repo.renameFriend(widget.friendId!, name);
      } else {
        await repo.addFriend(name);
      }
      nav.pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(renaming ? 'Name updated' : '$name added')),
        );
    } on PostgrestException catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e.code == '23505'
            ? 'You already have a friend with this name.'
            : 'Could not save. Please try again.';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Could not save. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final renaming = widget.friendId != null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(renaming ? 'Rename friend' : 'Add a friend', style: context.tt.titleLarge),
            const SizedBox(height: 6),
            Text(
              'Friends are just names in your list. They do not need the app.',
              style: TextStyle(fontSize: 13, color: context.muted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              autofocus: true,
              maxLength: 40,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Name',
                counterText: '',
              ),
              onSubmitted: (_) => _save(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: AppColors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 18),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2.4),
                      )
                    : Text(renaming ? 'Save' : 'Add friend'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}