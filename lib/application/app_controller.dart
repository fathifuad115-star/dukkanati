import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide Snapshot;
import 'package:uuid/uuid.dart';

import '../core/errors.dart';
import '../core/money.dart';
import '../core/single_flight.dart';
import '../core/theme.dart';
import '../data/ports.dart';
import '../data/remote_gateway.dart';
import '../data/repository.dart';
import '../data/sync_scope.dart';
import '../domain/models.dart';
import '../domain/statement.dart';

const _uuid = Uuid();

enum SubmitKind { synced, queued, rejected }

final class SubmitOutcome {
  const SubmitOutcome(this.kind, [this.message]);
  final SubmitKind kind;
  final String? message;
  bool get ok => kind != SubmitKind.rejected;

  String get userMessage => switch (kind) {
    SubmitKind.synced => 'تم الحفظ والمزامنة.',
    SubmitKind.queued => message ?? 'حُفظت محليًا وهي بانتظار المزامنة.',
    SubmitKind.rejected => message ?? 'رفض الخادم العملية، لم يُحفظ شيء.',
  };
}

final class CartLine {
  CartLine(this.product, this.quantity);
  final Product product;
  num quantity;
}

final class AppController extends ChangeNotifier {
  AppController({
    required this.client,
    required this.repo,
    required this.gateway,
  });

  final SupabaseClient client;
  final LedgerRepository repo;
  final SupabaseGateway gateway;

  Snapshot snapshot = Snapshot.empty();
  List<OutboxEntry> outbox = const [];
  bool loading = false;
  String? loadError;
  bool offline = false;
  ThemeMode themeMode = ThemeMode.system;
  AppBackground background = AppBackground.soft;
  bool ready = false;
  bool hasTrustedSnapshot = false;

  StreamSubscription<AuthState>? _authSub;
  Timer? _timer;
  final SingleFlight<void> _syncFlight = SingleFlight<void>();
  final SingleFlight<Snapshot> _refreshFlight = SingleFlight<Snapshot>();
  bool _fullRefreshRequested = false;

  User? get user => client.auth.currentUser;
  String get owner => user!.id;
  bool get signedIn => user != null;
  int get pendingCount =>
      outbox.where((e) => e.status == OutboxStatus.pending).length;
  int get failedCount =>
      outbox.where((e) => e.status != OutboxStatus.pending).length;

  Future<void> init() async {
    try {
      final saved = await repo.local.readCache('pref:theme');
      themeMode = ThemeMode.values.firstWhere(
        (m) => m.name == saved,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {
      // Theme is optional; a local store read failure must not block startup.
    }
    _authSub = client.auth.onAuthStateChange.listen((state) {
      if (state.event == AuthChangeEvent.signedOut) {
        snapshot = Snapshot.empty();
        hasTrustedSnapshot = false;
        outbox = const [];
        offline = false;
        loadError = null;
        themeMode = ThemeMode.system;
        background = AppBackground.soft;
        notifyListeners();
      }
    });
    _timer = Timer.periodic(const Duration(seconds: 45), (_) {
      if (signedIn && pendingCount > 0) sync();
    });
    if (signedIn) await _enterSession();
    ready = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _enterSession() async {
    final sessionOwner = owner;
    await _loadPersonalization(sessionOwner);
    snapshot = Snapshot.empty();
    hasTrustedSnapshot = false;
    offline = false;
    loadError = null;
    try {
      final cached = await repo.loadCached(sessionOwner);
      if (cached != null) {
        snapshot = cached;
        hasTrustedSnapshot = true;
      }
    } catch (e) {
      loadError = describeError(e);
    }
    try {
      outbox = await repo.outbox(sessionOwner);
    } catch (e) {
      loadError ??= describeError(e);
    }
    notifyListeners();
    // Show a valid local snapshot immediately; wait behind the startup gate
    // until a remote snapshot is confirmed when no usable cache exists.
    unawaited(sync());
  }

  // ---------------------------------------------------------------- auth

  /// Returns an Arabic error message, or null on success.
  Future<String?> signIn(String email, String password) async {
    try {
      await client.auth.signInWithPassword(
        email: email.trim(),
        password: password,
      );
      await _enterSession();
      return null;
    } on AuthException catch (e) {
      final m = e.message.toLowerCase();
      if (m.contains('email not confirmed') ||
          m.contains('email_not_confirmed')) {
        return 'الحساب غير مفعّل. أكّد البريد الإلكتروني أولًا.';
      }
      if (m.contains('invalid login') || m.contains('invalid_credentials')) {
        return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
      }
      return 'تعذّر تسجيل الدخول (${e.message}).';
    } catch (e) {
      return isNetworkError(e)
          ? 'تعذّر الاتصال. تحقق من الإنترنت ثم أعد المحاولة.'
          : describeError(e);
    }
  }

  Future<String?> sendPasswordReset(String email) async {
    try {
      await client.auth.resetPasswordForEmail(email.trim());
      return null;
    } catch (e) {
      return describeError(e);
    }
  }

  Future<void> signOut() async {
    try {
      await client.auth.signOut();
    } catch (_) {
      // Offline: still end the session on this device (the queue stays on disk, per owner).
      try {
        await client.auth.signOut(scope: SignOutScope.local);
      } catch (_) {
        /* fall through: local state is cleared below */
      }
    }
    snapshot = Snapshot.empty();
    hasTrustedSnapshot = false;
    outbox = const [];
    offline = false;
    loadError = null;
    themeMode = ThemeMode.system;
    background = AppBackground.soft;
    notifyListeners();
  }

  // ---------------------------------------------------------------- sync

  Future<void> sync({bool refreshAll = true}) {
    if (!signedIn) return Future<void>.value();
    _fullRefreshRequested |= refreshAll;
    return _syncFlight.run(_syncOnce);
  }

  Future<void> _syncOnce() async {
    final refreshAll = _fullRefreshRequested;
    _fullRefreshRequested = false;
    loading = true;
    notifyListeners();
    try {
      final beforeFlush = await repo.outbox(owner);
      final res = await repo.flush(owner);
      offline = res.offline;
      outbox = await repo.outbox(owner);
      // A successful write may precede a later offline failure in the same
      // ordered group. Refresh those confirmed writes even then; if the pull
      // also fails, retain a full refresh request for the next sync attempt.
      if ((refreshAll && !res.offline) || res.synced > 0) {
        final tables = refreshAll
            ? null
            : _confirmedTables(beforeFlush, outbox);
        snapshot = await _refreshFlight.run(
          () => tables == null
              ? repo.refresh(owner)
              : repo.refreshTables(owner, tables),
        );
        hasTrustedSnapshot = true;
        loadError = null;
      }
    } catch (e) {
      _fullRefreshRequested = true;
      offline = isNetworkError(e);
      loadError = offline ? null : describeError(e);
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Set<String>? _confirmedTables(
    List<OutboxEntry> before,
    List<OutboxEntry> after,
  ) {
    final remainingIds = after.map((entry) => entry.id).toSet();
    final tables = <String>{};
    for (final entry in before.where(
      (entry) => !remainingIds.contains(entry.id),
    )) {
      final affected = tablesForSyncOperation(entry.op);
      if (affected == null) return null;
      tables.addAll(affected);
    }
    return tables.isEmpty ? null : tables;
  }

  Future<void> retryOutbox(String id) async {
    await repo.retry(owner, id);
    await sync();
  }

  Future<void> discardOutboxGroup(String groupId) async {
    await repo.discardGroup(owner, groupId);
    outbox = await repo.outbox(owner);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await repo.local.writeCache(_preferenceKey('theme'), mode.name);
    themeMode = mode;
    notifyListeners();
  }

  Future<void> setBackground(AppBackground value) async {
    await repo.local.writeCache(_preferenceKey('background'), value.name);
    background = value;
    notifyListeners();
  }

  String _preferenceKey(String name) =>
      'pref:${signedIn ? owner : 'guest'}:$name';

  Future<void> _loadPersonalization(String sessionOwner) async {
    try {
      var savedTheme = await repo.local.readCache(
        'pref:$sessionOwner:theme',
      );
      // Carry the existing global theme preference to the first signed-in
      // account once. Subsequent accounts use isolated keys.
      if (savedTheme == null) {
        savedTheme = await repo.local.readCache('pref:theme');
        if (savedTheme != null) {
          await repo.local.writeCache(
            'pref:$sessionOwner:theme',
            savedTheme,
          );
        }
      }
      themeMode = ThemeMode.values.firstWhere(
        (mode) => mode.name == savedTheme,
        orElse: () => ThemeMode.system,
      );
      final savedBackground = await repo.local.readCache(
        'pref:$sessionOwner:background',
      );
      background = AppBackground.values.firstWhere(
        (value) => value.name == savedBackground,
        orElse: () => AppBackground.soft,
      );
    } catch (_) {
      themeMode = ThemeMode.system;
      background = AppBackground.soft;
    }
  }

  // ---------------------------------------------------------------- core submit

  OutboxEntry _entry(
    String group,
    String op,
    Map<String, dynamic> payload,
    String label, {
    String? id,
  }) => OutboxEntry(
    id: id ?? _uuid.v4(),
    owner: owner,
    groupId: group,
    op: op,
    payload: payload,
    label: label,
  );

  /// Persist locally first; ordinary saves then sync in the background.
  Future<SubmitOutcome> _submit(
    List<OutboxEntry> entries, {
    bool waitForSync = false,
  }) async {
    final group = entries.first.groupId;
    await repo.enqueue(entries);
    // Local persistence is the save boundary. Publish the durable outbox state
    // now, then let the existing serialized sync path do network work without
    // keeping the form or caller waiting for a full snapshot download.
    outbox = await repo.outbox(owner);
    notifyListeners();
    if (!waitForSync) {
      unawaited(sync(refreshAll: false));
      return const SubmitOutcome(
        SubmitKind.queued,
        'حُفظت محليًا ويجري إرسالها عند توفر الاتصال.',
      );
    }

    return _finishSubmit(entries, group);
  }

  Future<SubmitOutcome> _finishSubmit(
    List<OutboxEntry> entries,
    String group,
  ) async {
    final res = await repo.flush(owner, interactiveGroup: group);
    outbox = await repo.outbox(owner);
    if (res.rejectedMessage != null) {
      notifyListeners();
      return SubmitOutcome(SubmitKind.rejected, res.rejectedMessage);
    }
    final mine = outbox.where((e) => e.groupId == group).toList();
    if (mine.isNotEmpty) {
      offline = res.offline;
      notifyListeners();
      final failed = mine.any((e) => e.status != OutboxStatus.pending);
      // Part of the group already reached the server (e.g. the sale), the rest did not.
      final partlySaved = mine.length < entries.length;
      return SubmitOutcome(
        SubmitKind.queued,
        res.authExpired
            ? 'انتهت الجلسة. سجّل الدخول من جديد؛ العملية محفوظة محليًا.'
            : failed && partlySaved
            ? 'تم حفظ جزء من العملية على الخادم وفشل الباقي (مثل الدفعة). لا تُعد إدخال العملية؛ راجع مركز المزامنة.'
            : failed
            ? 'فشلت المزامنة؛ راجع مركز المزامنة.'
            : 'حُفظت محليًا — بانتظار المزامنة عند توفر الاتصال.',
      );
    }
    offline = false;
    try {
      snapshot = await _refreshFlight.run(() => repo.refresh(owner));
    } catch (_) {
      /* data is saved; the next refresh will catch up */
    }
    notifyListeners();
    return const SubmitOutcome(SubmitKind.synced);
  }

  String _iso(DateTime d) => d.toUtc().toIso8601String();

  // ---------------------------------------------------------------- customers

  Future<SubmitOutcome> addCustomer({
    required String name,
    String? phone,
    required Money opening,
  }) {
    final id = _uuid.v4();
    return _submit([
      _entry(id, 'insert_customer', {
        'id': id,
        'owner': owner,
        'name': name.trim(),
        'phone': (phone == null || phone.trim().isEmpty) ? null : phone.trim(),
        'opening_balance': opening.decimal,
        'deleted': false,
      }, 'إضافة زبون: ${name.trim()}'),
    ]);
  }

  Future<SubmitOutcome> editCustomer(
    Customer c, {
    required String name,
    String? phone,
    required Money opening,
  }) {
    final g = _uuid.v4();
    return _submit([
      _entry(g, 'update_customer', {
        'id': c.id,
        'name': name.trim(),
        'phone': (phone == null || phone.trim().isEmpty) ? null : phone.trim(),
        'opening_balance': opening.decimal,
      }, 'تعديل زبون: ${name.trim()}'),
    ]);
  }

  /// Archive/restore only; historical transactions are never deleted.
  Future<SubmitOutcome> setCustomerArchived(Customer c, bool archived) {
    final g = _uuid.v4();
    return _submit([
      _entry(g, 'update_customer', {
        'id': c.id,
        'deleted': archived,
      }, '${archived ? 'أرشفة' : 'استعادة'} زبون: ${c.name}'),
    ]);
  }

  Future<SubmitOutcome> recordPayment(
    Customer c,
    Money amount,
    String description,
    DateTime when,
  ) {
    final id = _uuid.v4();
    return _submit([
      _entry(id, 'insert_transaction', {
        'id': id,
        'owner': owner,
        'customer_id': c.id,
        'type': 'payment',
        'amount': amount.decimal,
        'description': description.trim().isEmpty ? 'دفعة' : description.trim(),
        'occurred_at': _iso(when),
        'voided': false,
      }, 'دفعة ${c.name}'),
    ]);
  }

  /// Manual debt through the existing RPC (no items, additional amount only).
  Future<SubmitOutcome> recordDebt(
    Customer c,
    Money amount,
    String description,
    DateTime when,
  ) {
    final id = _uuid.v4();
    return _submit([
      _entry(id, 'create_customer_debt', {
        'p_transaction_id': id,
        'p_customer_id': c.id,
        'p_items': <Map<String, dynamic>>[],
        'p_additional_amount': amount.decimal,
        'p_description': description.trim().isEmpty
            ? 'دين'
            : description.trim(),
        'p_occurred_at': _iso(when),
      }, 'دين ${c.name}'),
    ]);
  }

  /// Itemized sale on a customer's account (existing RPC). Optional immediate
  /// payment is a SECOND idempotent operation queued after the sale: if the sale
  /// is rejected the payment is never sent; if only the payment fails the ledger
  /// still holds a valid debt.
  Future<SubmitOutcome> sell(
    Customer c,
    List<CartLine> lines, {
    String note = '',
    Money? payNow,
    required DateTime when,
  }) {
    final saleId = _uuid.v4();
    final entries = <OutboxEntry>[
      _entry(
        saleId,
        'create_customer_sale',
        {
          'p_transaction_id': saleId,
          'p_customer_id': c.id,
          'p_items': [
            for (final l in lines)
              {'product_id': l.product.id, 'quantity': l.quantity},
          ],
          'p_description': note.trim().isEmpty ? 'بيع' : note.trim(),
          'p_occurred_at': _iso(when),
        },
        'بيع إلى ${c.name}',
        id: saleId,
      ),
    ];
    if (payNow != null && payNow.isPositive) {
      final payId = _uuid.v4();
      entries.add(
        _entry(
          saleId,
          'insert_transaction',
          {
            'id': payId,
            'owner': owner,
            'customer_id': c.id,
            'type': 'payment',
            'amount': payNow.decimal,
            'description': 'دفعة عند البيع',
            'occurred_at': _iso(when),
            'voided': false,
          },
          'دفعة عند البيع — ${c.name}',
          id: payId,
        ),
      );
    }
    return _submit(entries);
  }

  Future<SubmitOutcome> voidTransaction(LedgerTx t, String reason) {
    final g = _uuid.v4();
    return _submit([
      _entry(g, 'void_transaction', {
        'id': t.id,
        'void_reason': reason.trim(),
      }, 'إلغاء حركة'),
    ]);
  }

  // ---------------------------------------------------------------- statement links

  /// Returns the live URL only when the token is confirmed saved on the server.
  Future<({SubmitOutcome outcome, String? url})> createShareLink(
    Customer c, {
    bool renew = false,
  }) async {
    if (c.shareToken != null && !renew)
      return (
        outcome: const SubmitOutcome(SubmitKind.synced),
        url: statementUrl(c.shareToken!),
      );
    final token = generateShareToken();
    final g = _uuid.v4();
    final outcome = await _submit([
      _entry(g, 'set_share_token', {
        'id': c.id,
        'share_token': token,
        'token_hash': tokenHash(token),
      }, 'رابط كشف حساب ${c.name}'),
    ], waitForSync: true);
    return (
      outcome: outcome,
      url: outcome.kind == SubmitKind.synced ? statementUrl(token) : null,
    );
  }

  Future<SubmitOutcome> revokeShareLink(Customer c) {
    final g = _uuid.v4();
    return _submit([
      _entry(g, 'set_share_token', {
        'id': c.id,
        'share_token': null,
        'token_hash': null,
      }, 'إلغاء رابط ${c.name}'),
    ]);
  }

  // ---------------------------------------------------------------- products & stock

  Future<SubmitOutcome> saveProduct({
    Product? existing,
    required String name,
    required String category,
    required String unit,
    required num reorderLevel,
    required Money cost,
    required Money price,
    String? imageUrl,
  }) {
    final id = existing?.id ?? _uuid.v4();
    final fields = {
      'name': name.trim(),
      'category': category.trim().isEmpty ? 'General' : category.trim(),
      'unit': unit.trim().isEmpty ? 'pcs' : unit.trim(),
      'reorder_level': reorderLevel,
      'cost_price': cost.decimal,
      'sale_price': price.decimal,
      if (imageUrl != null) 'image_url': imageUrl,
    };
    return _submit([
      existing == null
          ? _entry(id, 'insert_product', {
              'id': id,
              'owner': owner,
              'active': true,
              ...fields,
            }, 'منتج جديد: ${name.trim()}')
          : _entry(id, 'update_product', {
              'id': id,
              ...fields,
            }, 'تعديل منتج: ${name.trim()}'),
    ]);
  }

  Future<SubmitOutcome> setProductActive(Product p, bool active) {
    final g = _uuid.v4();
    return _submit([
      _entry(g, 'update_product', {
        'id': p.id,
        'active': active,
      }, '${active ? 'استعادة' : 'أرشفة'} منتج: ${p.name}'),
    ]);
  }

  Future<SubmitOutcome> purchaseStock(
    Product p,
    num quantity,
    Money unitCost,
    String note,
    DateTime when,
  ) {
    final id = _uuid.v4();
    return _submit([
      _entry(id, 'record_stock_purchase', {
        'p_movement_id': id,
        'p_product_id': p.id,
        'p_quantity': quantity,
        'p_unit_cost': unitCost.decimal,
        'p_note': note.trim(),
        'p_occurred_at': _iso(when),
      }, 'شراء مخزون: ${p.name}'),
    ]);
  }

  /// Online only (storage upload). Returns the public URL.
  Future<String> uploadProductImage(File file, String productId) =>
      gateway.uploadImage(owner: owner, id: productId, file: file);

  // ---------------------------------------------------------------- expenses / transfers / settings

  Future<SubmitOutcome> saveExpense({
    Expense? existing,
    required String title,
    required String category,
    required Money amount,
    required DateTime when,
  }) {
    final id = existing?.id ?? _uuid.v4();
    return _submit([
      _entry(id, 'upsert_expense', {
        'id': id,
        'owner': owner,
        'title': title.trim(),
        'category': category.trim().isEmpty ? 'General' : category.trim(),
        'amount': amount.decimal,
        'incurred_at': _iso(when),
      }, 'مصروف: ${title.trim()}'),
    ]);
  }

  Future<SubmitOutcome> recordTransfer({
    required String sender,
    String? phone,
    required Money amount,
    String? note,
    required DateTime when,
  }) {
    final id = _uuid.v4();
    return _submit([
      _entry(id, 'insert_transfer', {
        'id': id,
        'owner': owner,
        'sender_name': sender.trim(),
        'sender_phone': (phone == null || phone.trim().isEmpty)
            ? null
            : phone.trim(),
        'amount': amount.decimal,
        'note': (note == null || note.trim().isEmpty) ? null : note.trim(),
        'occurred_at': _iso(when),
        'voided': false,
      }, 'حوالة من ${sender.trim()}'),
    ]);
  }

  Future<SubmitOutcome> voidTransfer(IncomingTransfer t, String reason) {
    final g = _uuid.v4();
    return _submit([
      _entry(g, 'void_transfer', {
        'id': t.id,
        'void_reason': reason.trim(),
      }, 'إلغاء حوالة'),
    ]);
  }

  Future<SubmitOutcome> saveStoreName(String name) {
    final g = _uuid.v4();
    return _submit([
      _entry(g, 'upsert_settings', {
        'owner': owner,
        'store_name': name.trim(),
        'updated_at': _iso(DateTime.now()),
      }, 'اسم المتجر'),
    ]);
  }
}
