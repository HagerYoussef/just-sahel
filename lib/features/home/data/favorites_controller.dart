import 'package:flutter/foundation.dart';

import 'favorites_repository.dart';
import 'properties_repository.dart';

/// The one place that knows which stays are saved.
///
/// Every heart in the app reads this controller, and it is filled from the same
/// repository the favourites screen loads, so a tap on the property detail page
/// shows up as a filled heart there instead of living in local widget state.
class FavoritesController extends ChangeNotifier {
  FavoritesController({FavoritesRepository? repository})
      : _repository = repository ?? FavoritesRepository();

  final FavoritesRepository _repository;
  final Set<String> _saved = <String>{};
  bool _loading = false;
  bool _loaded = false;
  String? _error;

  bool get isLoading => _loading;
  bool get isLoaded => _loaded;
  String? get error => _error;
  Set<String> get savedIds => Set<String>.unmodifiable(_saved);

  bool isSaved(String? id) => id != null && id.isNotEmpty && _saved.contains(id);

  /// Loads the saved ids once per session unless [force] is set.
  Future<void> ensureLoaded({bool force = false}) async {
    if (_loading) return;
    if (_loaded && !force) return;
    await refresh();
  }

  Future<void> refresh() async {
    _loading = true;
    notifyListeners();
    try {
      final List<ApiProperty> items = await _repository.list();
      _saved
        ..clear()
        ..addAll(items.map((property) => property.id));
      _loaded = true;
      _error = null;
    } catch (error) {
      _error = error.toString();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Adds or removes [id] and returns the state it settled in.
  Future<bool> toggle(String id) async {
    final wasSaved = _saved.contains(id);
    _saved.add(id);
    if (wasSaved) _saved.remove(id);
    notifyListeners();
    try {
      if (wasSaved) {
        await _repository.remove(id);
      } else {
        await _repository.add(id);
      }
      _loaded = true;
      return !wasSaved;
    } catch (_) {
      // Put the heart back where it was; the server did not take the change.
      if (wasSaved) {
        _saved.add(id);
      } else {
        _saved.remove(id);
      }
      notifyListeners();
      rethrow;
    }
  }

  /// Test and preview hook: set the saved set without touching the network.
  @visibleForTesting
  void debugSetSaved(Iterable<String> ids) {
    _saved
      ..clear()
      ..addAll(ids);
    _loaded = true;
    notifyListeners();
  }
}

/// One controller for the whole app, the same way the locale is shared.
final FavoritesController favoritesController = FavoritesController();
