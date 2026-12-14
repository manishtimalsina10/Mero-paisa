import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../features/auth/domain/user.dart';

/// Default categories a guest starts with -- the same names the backend
/// seeds as system categories, so they map 1:1 onto the server's categories
/// when the guest later signs in and syncs.
const defaultGuestIncomeCategories = ['Salary', 'Business', 'Freelancing', 'Investment', 'Gift', 'Other'];
const defaultGuestExpenseCategories = [
  'Food',
  'Transportation',
  'Shopping',
  'Rent',
  'Bills',
  'Health',
  'Education',
  'Entertainment',
  'Travel',
  'Other',
];

/// The guest's whole on-device dataset, stored in the same JSON shapes the
/// backend returns, so the existing domain models' `fromJson` constructors
/// read it unchanged.
class GuestData {
  bool isGuest;
  Map<String, dynamic>? guestUser;
  final List<Map<String, dynamic>> accounts;
  final List<Map<String, dynamic>> categories;
  final List<Map<String, dynamic>> transactions;

  /// local id -> server id, filled in as each record is uploaded during
  /// "Sign in to sync", so an interrupted sync resumes instead of creating
  /// duplicates.
  final Map<String, String> syncMap;

  GuestData({
    this.isGuest = false,
    this.guestUser,
    List<Map<String, dynamic>>? accounts,
    List<Map<String, dynamic>>? categories,
    List<Map<String, dynamic>>? transactions,
    Map<String, String>? syncMap,
  })  : accounts = accounts ?? [],
        categories = categories ?? [],
        transactions = transactions ?? [],
        syncMap = syncMap ?? {};

  factory GuestData.fromJson(Map<String, dynamic> json) => GuestData(
        isGuest: json['is_guest'] as bool? ?? false,
        guestUser: (json['guest_user'] as Map?)?.cast<String, dynamic>(),
        accounts: _maps(json['accounts']),
        categories: _maps(json['categories']),
        transactions: _maps(json['transactions']),
        syncMap: ((json['sync_map'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, v as String)),
      );

  Map<String, dynamic> toJson() => {
        'version': 1,
        'is_guest': isGuest,
        'guest_user': guestUser,
        'accounts': accounts,
        'categories': categories,
        'transactions': transactions,
        'sync_map': syncMap,
      };

  GuestData copy() => GuestData.fromJson(jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>);

  static List<Map<String, dynamic>> _maps(dynamic raw) =>
      ((raw as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
}

/// File-backed store for offline guest mode: a single JSON file in the app's
/// private documents directory. Reads are served from memory after the
/// first load; every write is applied to a copy, saved atomically (temp file
/// + rename), and only then made visible, so a failed write never leaves
/// half-applied state behind. Writes are serialized so concurrent callers
/// can't interleave.
class GuestStore {
  static const fileName = 'guest_data.json';

  final Future<Directory> Function()? _directory;
  final bool _inMemory;
  GuestData? _cache;
  Future<void> _queue = Future.value();

  GuestStore({Future<Directory> Function()? directory})
      : _directory = directory ?? getApplicationDocumentsDirectory,
        _inMemory = false;

  /// Keeps everything in memory only (no file). For widget tests, which run
  /// in a fake-time zone where real file I/O never completes.
  GuestStore.inMemory()
      : _directory = null,
        _inMemory = true;

  Future<File> _file() async => File('${(await _directory!()).path}${Platform.pathSeparator}$fileName');

  Future<GuestData> _load() async {
    if (_cache != null) return _cache!;
    if (_inMemory) return _cache = GuestData();
    final file = await _file();
    if (await file.exists()) {
      final raw = await file.readAsString();
      _cache = raw.trim().isEmpty ? GuestData() : GuestData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } else {
      _cache = GuestData();
    }
    return _cache!;
  }

  Future<void> _persist(GuestData data) async {
    if (_inMemory) return;
    final file = await _file();
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(data.toJson()), flush: true);
    await tmp.rename(file.path);
  }

  /// Runs [fn] against a snapshot of the data. Changes made by [fn] are discarded.
  Future<T> read<T>(T Function(GuestData data) fn) => _serialized(() async => fn((await _load()).copy()));

  /// Runs [fn] against a working copy, saves it, then makes it current. If
  /// [fn] throws (e.g. a validation error), nothing is saved.
  Future<T> write<T>(T Function(GuestData data) fn) => _serialized(() async {
        final working = (await _load()).copy();
        final result = fn(working);
        await _persist(working);
        _cache = working;
        return result;
      });

  Future<T> _serialized<T>(Future<T> Function() action) {
    final result = _queue.then((_) => action());
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// The guest profile, if a guest session is active on this device.
  Future<User?> activeGuestUser() => read((d) => d.isGuest && d.guestUser != null ? User.fromJson(d.guestUser!) : null);

  /// Starts (or resumes) the on-device guest session. Never touches the network.
  Future<User> startSession() => write((d) {
        d.isGuest = true;
        d.guestUser ??= {
          'id': 'guest-${const Uuid().v4()}',
          'email': '',
          'full_name': 'Guest',
          'is_email_verified': false,
          'preferred_language': 'en',
          'preferred_calendar': 'AD',
          'theme': 'system',
        };
        if (d.categories.isEmpty) {
          for (final name in defaultGuestIncomeCategories) {
            d.categories.add(_systemCategory(name, 'income'));
          }
          for (final name in defaultGuestExpenseCategories) {
            d.categories.add(_systemCategory(name, 'expense'));
          }
        }
        return User.fromJson(d.guestUser!);
      });

  Future<User> updateGuestUser({String? theme, String? preferredLanguage, String? preferredCalendar}) => write((d) {
        final user = d.guestUser;
        if (user == null) throw StateError('No guest session');
        if (theme != null) user['theme'] = theme;
        if (preferredLanguage != null) user['preferred_language'] = preferredLanguage;
        if (preferredCalendar != null) user['preferred_calendar'] = preferredCalendar;
        return User.fromJson(user);
      });

  Future<void> recordSynced(String localKey, String serverId) => write((d) => d.syncMap[localKey] = serverId);

  /// Permanently deletes every guest record on this device.
  Future<void> deleteAll() => _serialized(() async {
        if (!_inMemory) {
          final file = await _file();
          if (await file.exists()) await file.delete();
        }
        _cache = GuestData();
      });

  static Map<String, dynamic> _systemCategory(String name, String kind) => {
        'id': 'local-system-$kind-${name.toLowerCase()}',
        'name': name,
        'kind': kind,
        'is_system': true,
        'is_archived': false,
      };
}
