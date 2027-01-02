import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:safishoe_app/core/service/realtime/table_changes_provider.dart';
import '../../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasource/attendance_datasource.dart';
import '../../data/model/attendance_model.dart';
import '../../data/service/fingerprint_helper_client.dart';

final attendanceDatasourceProvider = Provider<AttendanceDatasource>(
  (ref) => AttendanceDatasource(Supabase.instance.client),
);

/// Logged-in user ki apni attendance (aakhri ~2 mahine), naya pehle.
final myAttendanceProvider = FutureProvider.autoDispose<List<AttendanceRecord>>(
  (ref) {
    ref.watch(tableChangesProvider('branch_attendance'));
    final userId = ref.watch(authProvider).user?.id ?? '';
    if (userId.isEmpty) return Future.value(const []);
    return ref.read(attendanceDatasourceProvider).fetchMine(userId);
  },
);

/// Branch staff ki ek din ki attendance — (branchId, date).
final staffAttendanceProvider = FutureProvider.autoDispose
    .family<List<StaffAttendanceRow>, (String, DateTime)>((ref, key) {
      // Realtime — koi bhi check in / out kare to list foran update.
      ref.watch(
        filteredTableChangesProvider((
          table: 'branch_attendance',
          column: 'branch_id',
          value: key.$1,
        )),
      );
      if (key.$1.isEmpty) return Future.value(const []);
      return ref
          .read(attendanceDatasourceProvider)
          .fetchBranchDay(key.$1, key.$2);
    });

/// Branch ke jin staff ki fingerprint register hai (user ids).
final registeredFingerprintsProvider = FutureProvider.autoDispose
    .family<Set<String>, String>((ref, branchId) {
      if (branchId.isEmpty) return Future.value(const <String>{});
      return ref
          .read(attendanceDatasourceProvider)
          .fetchRegisteredFingerprints(branchId);
    });

final fingerprintHelperProvider = Provider<FingerprintHelperClient>(
  (ref) => FingerprintHelperClient(),
);
