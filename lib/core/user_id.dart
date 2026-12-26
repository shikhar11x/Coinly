import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'supabase.dart';

/// The signed-in user's id (null when signed out). Providers that watch this
/// reload when somebody else signs in.
final userIdProvider = StreamProvider<String?>((ref) async* {
  final auth = ref.watch(supabaseProvider).auth;
  String? last = auth.currentUser?.id;
  yield last;
  await for (final e in auth.onAuthStateChange) {
    final id = e.session?.user.id;
    if (id != last) {
      last = id;
      yield id;
    }
  }
});