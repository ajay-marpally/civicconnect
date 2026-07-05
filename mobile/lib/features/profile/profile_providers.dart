import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/supabase/client.dart';

enum UserRole { citizen, official, moderator, admin }

UserRole _parseRole(String? raw) => switch (raw) {
      'official' => UserRole.official,
      'moderator' => UserRole.moderator,
      'admin' => UserRole.admin,
      _ => UserRole.citizen,
    };

class Profile {
  Profile({
    required this.id,
    required this.fullName,
    required this.role,
    this.avatarUrl,
    this.locality,
    this.departmentId,
    this.reputationPoints = 0,
  });

  final String id;
  final String? fullName;
  final String? avatarUrl;
  final String? locality;
  final UserRole role;
  final String? departmentId;
  final int reputationPoints;

  factory Profile.fromRow(Map<String, dynamic> row) => Profile(
        id: row['id'] as String,
        fullName: row['full_name'] as String?,
        avatarUrl: row['avatar_url'] as String?,
        locality: row['locality'] as String?,
        role: _parseRole(row['role'] as String?),
        departmentId: row['department_id'] as String?,
        reputationPoints: (row['reputation_points'] as int?) ?? 0,
      );
}

final myProfileProvider = FutureProvider<Profile?>((ref) async {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  final row = await ref.watch(supabaseProvider)
      .from('profiles').select().eq('id', user.id).maybeSingle();
  return row == null ? null : Profile.fromRow(row);
});
