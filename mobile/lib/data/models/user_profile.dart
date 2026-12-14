import 'model_json.dart';
import 'sync_status.dart';

enum AppLanguage { en, ne }

/// AD = Gregorian, BS = Bikram Sambat.
enum AppCalendar { ad, bs }

enum ThemePreference { system, light, dark }

const _unset = Object();

/// The person using the app: an offline guest or a signed-in account.
class UserProfile {
  /// UUID. For a guest it is generated on the device.
  final String id;
  final String fullName;

  /// Null for a guest.
  final String? email;
  final bool isGuest;
  final AppLanguage language;
  final AppCalendar calendar;
  final ThemePreference theme;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? deletedAt;
  final SyncStatus syncStatus;

  const UserProfile({
    required this.id,
    required this.fullName,
    this.email,
    required this.isGuest,
    this.language = AppLanguage.en,
    this.calendar = AppCalendar.ad,
    this.theme = ThemePreference.system,
    required this.createdAt,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = SyncStatus.pending,
  });

  bool get isDeleted => deletedAt != null;

  UserProfile copyWith({
    String? id,
    String? fullName,
    Object? email = _unset,
    bool? isGuest,
    AppLanguage? language,
    AppCalendar? calendar,
    ThemePreference? theme,
    DateTime? createdAt,
    DateTime? updatedAt,
    Object? deletedAt = _unset,
    SyncStatus? syncStatus,
  }) =>
      UserProfile(
        id: id ?? this.id,
        fullName: fullName ?? this.fullName,
        email: identical(email, _unset) ? this.email : email as String?,
        isGuest: isGuest ?? this.isGuest,
        language: language ?? this.language,
        calendar: calendar ?? this.calendar,
        theme: theme ?? this.theme,
        createdAt: createdAt ?? this.createdAt,
        updatedAt: updatedAt ?? this.updatedAt,
        deletedAt: identical(deletedAt, _unset) ? this.deletedAt : deletedAt as DateTime?,
        syncStatus: syncStatus ?? this.syncStatus,
      );

  factory UserProfile.fromJson(Map<String, dynamic> json) => UserProfile(
        id: json['id'] as String,
        fullName: json['full_name'] as String,
        email: json['email'] as String?,
        isGuest: json['is_guest'] as bool? ?? false,
        language: enumByName(AppLanguage.values, json['language'], AppLanguage.en),
        calendar: enumByName(AppCalendar.values, json['calendar'], AppCalendar.ad),
        theme: enumByName(ThemePreference.values, json['theme'], ThemePreference.system),
        createdAt: parseUtc(json['created_at']),
        updatedAt: parseUtc(json['updated_at']),
        deletedAt: parseUtcOrNull(json['deleted_at']),
        syncStatus: SyncStatus.fromName(json['sync_status']),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'full_name': fullName,
        'email': email,
        'is_guest': isGuest,
        'language': language.name,
        'calendar': calendar.name,
        'theme': theme.name,
        'created_at': toIsoUtc(createdAt),
        'updated_at': toIsoUtc(updatedAt),
        'deleted_at': deletedAt == null ? null : toIsoUtc(deletedAt!),
        'sync_status': syncStatus.name,
      };
}
