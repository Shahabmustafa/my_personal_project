import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:safishoe_app/core/constants/app_constants.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../auth/data/model/user_model.dart';

class UserRemoteDatasource {
  final SupabaseClient _client = Supabase.instance.client;

  static const _userSelect = '''
    id, username, email, phone_number, role, is_active,
    user_branches(branch_id),
    user_head_offices(head_office_id)
  ''';

  Future<List<UserModel>> getAllUsers() async {
    final data = await _client
        .from('users')
        .select(_userSelect)
        .order('created_at', ascending: false);
    return (data as List).map((e) => UserModel.fromJson(e)).toList();
  }

  Future<List<UserModel>> getUsersByBranch(String branchId) async {
    final junction = await _client
        .from('user_branches')
        .select('user_id')
        .eq('branch_id', branchId);
    final userIds = (junction as List)
        .map((e) => e['user_id'].toString())
        .toList();
    if (userIds.isEmpty) return [];
    final data = await _client
        .from('users')
        .select(_userSelect)
        .inFilter('id', userIds);
    return (data as List).map((e) => UserModel.fromJson(e)).toList();
  }

  Future<UserModel> getUserById(String id) async {
    final data = await _client
        .from('users')
        .select(_userSelect)
        .eq('id', id)
        .single();
    return UserModel.fromJson(data);
  }

  /// `users.<column>` mein yeh value pehle se hai? (case ignore)
  Future<bool> _exists(String column, String value) async {
    // ilike ke wildcard (% _ \\) ko literal banao.
    final escaped = value
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
    final rows = await _client
        .from('users')
        .select('id')
        .ilike(column, escaped)
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  /// Create user in Supabase Auth + users table + auto assign branches
  Future<UserModel> createUser({
    required String email,
    required String password,
    required String username,
    required String role,
    String phoneNumber = '',
    List<String> branchIds = const [],
  }) async {
    // Step 0: auth account banane se PEHLE duplicate check — warna auth user
    // ban jata hai aur profile save fail hone par adhoora account reh jata hai.
    final cleanUsername = username.trim();
    final cleanEmail = email.trim();
    if (await _exists('username', cleanUsername)) {
      throw Exception(
        'A user with the username "$cleanUsername" already exists',
      );
    }
    if (await _exists('email', cleanEmail)) {
      throw Exception('A user with the email "$cleanEmail" already exists');
    }

    // Step 1: Supabase Auth signup — seedhe REST call se. GoTrueClient use
    // karne par web par uska SIGNED_IN event BroadcastChannel se main client
    // tak pahunch jata hai aur admin ki session naye user par badal jati hai
    // (phir agli create RLS se reject hoti hai). REST call ka koi session /
    // broadcast nahi hota, admin ki session safe rehti hai.
    final res = await http.post(
      Uri.parse('${AppConstants.supabaseUrl}/auth/v1/signup'),
      headers: {
        'apikey': AppConstants.supabaseAnonKey,
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'email': email, 'password': password}),
    );
    final body = jsonDecode(res.body);
    if (res.statusCode < 200 || res.statusCode >= 300) {
      final msg = body is Map
          ? (body['msg'] ?? body['error_description'] ?? body['message'])
          : null;
      final text = (msg ?? '').toString();
      if (text.toLowerCase().contains('already')) {
        throw Exception('A user with the email "$cleanEmail" already exists');
      }
      throw Exception(msg ?? 'Failed to create auth user');
    }
    // Auto-confirm on ho to user top-level `id` mein aata hai, warna `user.id`.
    final userMap = body is Map
        ? (body['user'] is Map ? body['user'] as Map : body)
        : null;
    final authId = userMap?['id'] as String?;
    if (authId == null) throw Exception('Failed to create auth user');
    // Pehle se registered email par Supabase (confirm-email on) fake user
    // wapas karta hai jiski `identities` khali hoti hai.
    final identities = userMap?['identities'];
    if (identities is List && identities.isEmpty) {
      throw Exception('A user with the email "$cleanEmail" already exists');
    }
    final authUser = (id: authId);

    // Step 2: Insert into users table
    try {
      await _client.from('users').insert({
        'id': authUser.id,
        'username': username,
        'email': email,
        'phone_number': phoneNumber,
        'role': role,
        'is_active': true,
      });
    } catch (e) {
      if (e is PostgrestException && e.code == '23505') {
        final m = e.message.toLowerCase();
        if (m.contains('username')) {
          throw Exception(
            'A user with the username "$cleanUsername" already exists',
          );
        }
        if (m.contains('email')) {
          throw Exception('A user with the email "$cleanEmail" already exists');
        }
      }
      throw Exception(
        'Auth account was created but the profile could not be saved '
        '($e). Contact the administrator before retrying with this email.',
      );
    }

    // Step 3: Auto assign branches if provided
    if (branchIds.isNotEmpty) {
      try {
        await _client
            .from('user_branches')
            .insert(
              branchIds
                  .map((bid) => {'user_id': authUser.id, 'branch_id': bid})
                  .toList(),
            );
      } catch (e) {
        // Adhoora user na chhode — profile row wapas hata do.
        try {
          await _client.from('users').delete().eq('id', authUser.id);
        } catch (_) {}
        throw Exception(
          'Branch assignment failed, user was not created ($e). '
          'Contact the administrator before retrying with this email.',
        );
      }
    }

    // Step 4: Fetch full user with relations
    final data = await _client
        .from('users')
        .select(_userSelect)
        .eq('id', authUser.id)
        .single();

    return UserModel.fromJson(data);
  }

  Future<UserModel> updateUser({
    required String userId,
    String? role,
    bool? isActive,
    String? phoneNumber,
    String? username,
  }) async {
    final updates = <String, dynamic>{};
    if (role != null) updates['role'] = role;
    if (isActive != null) updates['is_active'] = isActive;
    if (phoneNumber != null) updates['phone_number'] = phoneNumber;
    if (username != null) updates['username'] = username;

    final data = await _client
        .from('users')
        .update(updates)
        .eq('id', userId)
        .select(_userSelect)
        .single();
    return UserModel.fromJson(data);
  }

  Future<void> assignBranchesToUser({
    required String userId,
    required List<String> branchIds,
  }) async {
    await _client.from('user_branches').delete().eq('user_id', userId);
    if (branchIds.isNotEmpty) {
      await _client
          .from('user_branches')
          .insert(
            branchIds
                .map((bid) => {'user_id': userId, 'branch_id': bid})
                .toList(),
          );
    }
  }

  Future<void> assignHeadOfficesToUser({
    required String userId,
    required List<String> headOfficeIds,
  }) async {
    await _client.from('user_head_offices').delete().eq('user_id', userId);
    if (headOfficeIds.isNotEmpty) {
      await _client
          .from('user_head_offices')
          .insert(
            headOfficeIds
                .map((hid) => {'user_id': userId, 'head_office_id': hid})
                .toList(),
          );
    }
  }

  /// `users.<column>` mein yeh value kisi DOOSRE user ke paas hai? (case ignore)
  Future<bool> _existsForOther(
    String column,
    String value,
    String userId,
  ) async {
    final escaped = value
        .replaceAll('\\', '\\\\')
        .replaceAll('%', '\\%')
        .replaceAll('_', '\\_');
    final rows = await _client
        .from('users')
        .select('id')
        .ilike(column, escaped)
        .neq('id', userId)
        .limit(1);
    return (rows as List).isNotEmpty;
  }

  /// Head office user ki details (username / email / phone) edit karta hai.
  /// Email badle to pehle Supabase Auth ka login email Edge Function
  /// `admin-update-user-email` se badalta hai, phir users table.
  Future<UserModel> editUserDetails({
    required UserModel user,
    required String username,
    required String email,
    required String phoneNumber,
  }) async {
    final cleanUsername = username.trim();
    final cleanEmail = email.trim().toLowerCase();
    final emailChanged = cleanEmail != user.email.trim().toLowerCase();

    if (cleanUsername.toLowerCase() != user.username.trim().toLowerCase() &&
        await _existsForOther('username', cleanUsername, user.id)) {
      throw Exception(
        'A user with the username "$cleanUsername" already exists',
      );
    }
    if (emailChanged && await _existsForOther('email', cleanEmail, user.id)) {
      throw Exception('A user with the email "$cleanEmail" already exists');
    }

    if (emailChanged) await _setAuthEmail(user.id, cleanEmail);

    try {
      final data = await _client
          .from('users')
          .update({
            'username': cleanUsername,
            'email': cleanEmail,
            'phone_number': phoneNumber.trim(),
          })
          .eq('id', user.id)
          .select(_userSelect)
          .single();
      return UserModel.fromJson(data);
    } catch (e) {
      // Profile save na ho to login email wapas purana kar do.
      if (emailChanged) {
        try {
          await _setAuthEmail(user.id, user.email.trim().toLowerCase());
        } catch (_) {}
      }
      if (e is PostgrestException && e.code == '23505') {
        final m = e.message.toLowerCase();
        if (m.contains('username')) {
          throw Exception(
            'A user with the username "$cleanUsername" already exists',
          );
        }
        if (m.contains('email')) {
          throw Exception('A user with the email "$cleanEmail" already exists');
        }
      }
      rethrow;
    }
  }

  Future<void> _setAuthEmail(String userId, String email) async {
    final res = await _client.functions.invoke(
      'admin-update-user-email',
      body: {'user_id': userId, 'new_email': email},
    );
    final data = res.data;
    if (res.status != 200 || (data is Map && data['error'] != null)) {
      throw Exception(data is Map ? data['error'] : 'Failed to change email');
    }
  }

  /// Head office: user ko hamesha ke liye delete (login + profile).
  /// Server RPC `admin_delete_user` check karta hai: sirf superadmin, apna ya
  /// kisi superadmin ka account nahi, aur jis user ki sale/return/attendance/
  /// salary history ho use delete nahi karta (Deactivate karna hota hai).
  Future<void> deleteUser(String userId) async {
    await _client.rpc('admin_delete_user', params: {'p_user_id': userId});
  }

  /// Head office (superadmin) kisi user ka password badalta hai — server-side
  /// Edge Function `admin-change-password` ke zariye (role check wahan hota hai).
  Future<void> changeUserPassword({
    required String userId,
    required String newPassword,
  }) async {
    final res = await _client.functions.invoke(
      'admin-change-password',
      body: {'user_id': userId, 'new_password': newPassword},
    );
    final data = res.data;
    if (res.status != 200 || (data is Map && data['error'] != null)) {
      throw Exception(
        data is Map ? data['error'] : 'Failed to change password',
      );
    }
  }
}
