import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spotify_app/providers/liked_songs_provider.dart';

@immutable
class UserProfileState {
  const UserProfileState({
    this.displayName = 'Abhijith',
  });

  final String displayName;

  String get planLabel => 'Platinum Customer';
  String get validityLabel => 'Lifetime';

  String get initial {
    final trimmed = displayName.trim();
    if (trimmed.isEmpty) return 'A';
    return trimmed[0].toUpperCase();
  }

  UserProfileState copyWith({String? displayName}) {
    return UserProfileState(
      displayName: displayName ?? this.displayName,
    );
  }
}

class ProfileNotifier extends StateNotifier<UserProfileState> {
  ProfileNotifier(this._prefs) : super(_load(_prefs));

  final SharedPreferences _prefs;

  static const _keyName = 'profile_display_name';

  static UserProfileState _load(SharedPreferences prefs) {
    final name = prefs.getString(_keyName);
    return UserProfileState(
      displayName: (name != null && name.trim().isNotEmpty) ? name : 'Abhijith',
    );
  }

  Future<void> updateDisplayName(String displayName) async {
    final cleanName =
        displayName.trim().isEmpty ? 'Abhijith' : displayName.trim();
    state = state.copyWith(displayName: cleanName);
    await _prefs.setString(_keyName, cleanName);
  }
}

final profileProvider =
    StateNotifierProvider<ProfileNotifier, UserProfileState>((ref) {
  return ProfileNotifier(ref.watch(sharedPreferencesProvider));
});
