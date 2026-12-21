import 'dart:async';

import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui_actions.dart';
import '../../core/widgets.dart';
import '../../domain/calculations.dart';
import '../../domain/models.dart';
import 'customer_detail_screen.dart';

enum _Filter { all, debtors, settled, archived }

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  String _query = '';
  _Filter _filter = _Filter.all;
  Timer? _searchTimer;
  Snapshot? _balanceSnapshot;
  Map<String, Money> _balances = const {};
  Snapshot? _listSnapshot;
  String? _listQuery;
  _Filter? _listFilter;
  List<Customer> _filteredCustomers = const [];

  void _search(String value) {
    _searchTimer?.cancel();
    _searchTimer = Timer(const Duration(milliseconds: 180), () {
      if (mounted) setState(() => _query = value);
    });
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.snapshot;
    if (!identical(_balanceSnapshot, s)) {
      _balanceSnapshot = s;
      _balances = allBalances(s);
      _listSnapshot = null;
    }
    final balances = _balances;
    final q = _query.trim().toLowerCase();
    if (!identical(_listSnapshot, s) ||
        _listQuery != q ||
        _listFilter != _filter) {
      _listSnapshot = s;
      _listQuery = q;
      _listFilter = _filter;
      _filteredCustomers = s.customers.where((x) {
        final b = balances[x.id]!;
        final ok = switch (_filter) {
          _Filter.all => !x.archived,
          _Filter.debtors => !x.archived && b.isPositive,
          _Filter.settled => !x.archived && !b.isPositive,
          _Filter.archived => x.archived,
        };
        if (!ok) return false;
        return q.isEmpty ||
            x.name.toLowerCase().contains(q) ||
            (x.phone ?? '').contains(q);
      }).toList()..sort((a, b) => balances[b.id]!.compareTo(balances[a.id]!));
    }
    final list = _filteredCustomers;

    return Scaffold(
      appBar: AppBar(title: const Text('الزبائن')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showCustomerForm(context),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('زبون جديد'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(Gap.m, 0, Gap.m, Gap.s),
            child: TextField(
              decoration: fieldDecoration(
                context,
                'بحث بالاسم أو الهاتف',
              ).copyWith(prefixIcon: const Icon(Icons.search)),
              onChanged: _search,
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Gap.m),
            child: Row(
              children: [
                for (final e in [
                  (_Filter.all, 'الكل'),
                  (_Filter.debtors, 'مدينون'),
                  (_Filter.settled, 'مسدّدون'),
                  (_Filter.archived, 'مؤرشفون'),
                ])
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: Gap.s),
                    child: ChoiceChip(
                      label: Text(e.$2),
                      selected: _filter == e.$1,
                      onSelected: (_) => setState(() => _filter = e.$1),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: c.sync,
              child: list.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(
                          height: 300,
                          child: EmptyState(
                            icon: Icons.groups_outlined,
                            title: 'لا يوجد زبائن',
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.all(Gap.m),
                      itemCount: list.length,
                      itemBuilder: (_, i) {
                        final x = list[i];
                        return AppCard(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) =>
                                  CustomerDetailScreen(customerId: x.id),
                            ),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                child: Text(
                                  x.name.isEmpty ? '؟' : x.name.substring(0, 1),
                                ),
                              ),
                              const SizedBox(width: Gap.m),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      x.name,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                    if (x.phone != null)
                                      Text(
                                        x.phone!,
                                        textDirection: TextDirection.ltr,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                              MoneyText(balances[x.id]!, debtIsBad: true),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> showCustomerForm(BuildContext context, {Customer? existing}) {
  final c = AppScope.of(context);
  final form = GlobalKey<FormState>();
  final name = TextEditingController(text: existing?.name);
  final phone = TextEditingController(text: existing?.phone);
  final opening = TextEditingController(
    text: existing == null ? '0' : existing.openingBalance.decimal.toString(),
  );
  var busy = false;
  return showAppSheet<void>(context, (ctx) {
    return StatefulBuilder(
      builder: (ctx, setSheet) {
        return Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? 'زبون جديد' : 'تعديل الزبون',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: Gap.m),
              TextFormField(
                controller: name,
                decoration: fieldDecoration(ctx, 'الاسم'),
                validator: requiredValidator,
              ),
              const SizedBox(height: Gap.s),
              TextFormField(
                controller: phone,
                keyboardType: TextInputType.phone,
                textDirection: TextDirection.ltr,
                decoration: fieldDecoration(ctx, 'الهاتف (اختياري)'),
              ),
              const SizedBox(height: Gap.s),
              TextFormField(
                controller: opening,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: fieldDecoration(ctx, 'الرصيد الافتتاحي (دين سابق)'),
                validator: (v) => Money.tryParse(v ?? '') == null
                    ? 'أدخل رقمًا صحيحًا'
                    : null,
              ),
              const SizedBox(height: Gap.m),
              SubmitButton(
                label: 'حفظ',
                busy: busy,
                onPressed: () async {
                  if (!form.currentState!.validate()) return;
                  setSheet(() => busy = true);
                  final amount = Money.tryParse(opening.text)!;
                  final ok = await runAction(
                    ctx,
                    () => existing == null
                        ? c.addCustomer(
                            name: name.text,
                            phone: phone.text,
                            opening: amount,
                          )
                        : c.editCustomer(
                            existing,
                            name: name.text,
                            phone: phone.text,
                            opening: amount,
                          ),
                  );
                  if (ctx.mounted) {
                    if (ok) {
                      Navigator.pop(ctx);
                    } else {
                      setSheet(() => busy = false);
                    }
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  });
}
