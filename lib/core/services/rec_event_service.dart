import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

/// Records what the recommendation surfaces showed and what was tapped, so
/// there is real data for a model later.
///
/// Nothing here may break a screen: every write is best effort, and a
/// refused write (rules that do not know rec_events yet) is swallowed.
class RecEventService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  static const String collection = 'rec_events';

  static const String surfaceHomeRail = 'home_rail';
  static const String surfaceProduct = 'product_goes_well';
  static const String surfaceCart = 'cart_goes_well';

  static const String eventImpression = 'impression';
  static const String eventClick = 'click';
  static const String eventAddToCart = 'add_to_cart';

  /// Surfaces that are not part of the A/B test.
  static const String bucketNone = 'none';

  // One impression per surface and set of products, per app run: a rebuild
  // of the same rail is not a second look.
  static final Set<String> _loggedImpressions = <String>{};

  Future<void> logImpression({
    required String surface,
    required List<String> itemIds,
    required String bucket,
  }) async {
    final user = _auth.currentUser;

    if (user == null || itemIds.isEmpty) return;

    final key = '${user.uid}|$surface|$bucket|${itemIds.join(',')}';

    if (_loggedImpressions.contains(key)) return;

    if (_loggedImpressions.length > 200) _loggedImpressions.clear();

    _loggedImpressions.add(key);

    await _write(<String, dynamic>{
      'event': eventImpression,
      'surface': surface,
      'bucket': bucket,
      'itemIds': itemIds,
    });
  }

  Future<void> logClick({
    required String surface,
    required String itemId,
    required String bucket,
    String event = eventClick,
  }) async {
    await _write(<String, dynamic>{
      'event': event,
      'surface': surface,
      'bucket': bucket,
      'itemId': itemId,
    });
  }

  Future<void> _write(Map<String, dynamic> data) async {
    final user = _auth.currentUser;

    if (user == null) return;

    try {
      await _firestore.collection(collection).add(<String, dynamic>{
        ...data,
        'userId': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // Rules, offline or quota: capturing events must never break a screen.
    }
  }
}
