import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/money.dart';
import '../../core/pdf_actions.dart';
import '../../core/theme.dart';
import '../../core/ui_actions.dart';
import '../../core/widgets.dart';
import '../../domain/calculations.dart';
import '../../domain/models.dart';
import '../../domain/reports.dart';
import '../../pdf/pdf_builder.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  int _mode = 2;
  Period? _custom;
  String? _category;

  Period _period() {
    final now = DateTime.now();
    return switch (_mode) {
      0 => Period.today(now),
      1 => Period.last7Days(now),
      3 => _custom ?? Period.thisMonth(now),
      4 => Period.all(),
      _ => Period.thisMonth(now),
    };
  }

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final s = c.snapshot;
    final p = _period();
    final cats = {for (final e in s.expenses) e.category}.toList()..sort();
    final list =
        s.expenses
            .where(
              (e) =>
                  p.contains(e.incurredAt) &&
                  (_category == null || e.category == _category),
            )
            .toList()
          ..sort((a, b) => b.incurredAt.compareTo(a.incurredAt));
    final total = list.fold(const Money.zero(), (a, e) => a + e.amount);
    return Scaffold(
      appBar: AppBar(
        title: const Text('المصروفات'),
        actions: [
          IconButton(
            tooltip: 'تقرير PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => offerPdf(
              context,
              () => reportPdf(
                buildReport(ReportKind.expenses, s, p),
                s.storeName,
              ),
              'expenses',
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showExpenseForm(context),
        icon: const Icon(Icons.add),
        label: const Text('مصروف'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gap.m),
        children: [
          Wrap(
            spacing: Gap.s,
            children: [
              for (final e in [
                (0, 'اليوم'),
                (1, '7 أيام'),
                (2, 'الشهر'),
                (4, 'الكل'),
              ])
                ChoiceChip(
                  label: Text(e.$2),
                  selected: _mode == e.$1,
                  onSelected: (_) => setState(() => _mode = e.$1),
                ),
              ChoiceChip(
                label: Text(_mode == 3 ? p.label : 'مخصص'),
                selected: _mode == 3,
                onSelected: (_) async {
                  final r = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(2020),
                    lastDate: DateTime.now().add(const Duration(days: 1)),
                  );
                  if (r != null)
                    setState(() {
                      _mode = 3;
                      _custom = Period.custom(r.start, r.end);
                    });
                },
              ),
            ],
          ),
          if (cats.isNotEmpty)
            Wrap(
              spacing: Gap.s,
              children: [
                ChoiceChip(
                  label: const Text('كل الفئات'),
                  selected: _category == null,
                  onSelected: (_) => setState(() => _category = null),
                ),
                for (final cat in cats)
                  ChoiceChip(
                    label: Text(cat),
                    selected: _category == cat,
                    onSelected: (_) => setState(() => _category = cat),
                  ),
              ],
            ),
          StatCard(
            label: 'إجمالي المصروفات',
            value: formatMoney(total),
            icon: Icons.receipt_long_outlined,
            hint: 'لا تشمل مشتريات المخزون',
          ),
          if (list.isEmpty)
            const SizedBox(
              height: 200,
              child: EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'لا توجد مصروفات',
              ),
            ),
          for (final e in list)
            AppCard(
              onTap: () => showExpenseForm(context, existing: e),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          e.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        Text(
                          '${e.category} • ${formatDate(e.incurredAt)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  MoneyText(e.amount),
                ],
              ),
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }
}

Future<void> showExpenseForm(BuildContext context, {Expense? existing}) {
  final c = AppScope.of(context);
  final form = GlobalKey<FormState>();
  final title = TextEditingController(text: existing?.title);
  final category = TextEditingController(text: existing?.category ?? 'General');
  final amount = TextEditingController(
    text: existing == null ? '' : existing.amount.decimal.toString(),
  );
  var when = existing?.incurredAt ?? DateTime.now();
  var busy = false;
  final cats = {
    for (final e in c.snapshot.expenses) e.category,
    'General',
  }.toList()..sort();
  return showAppSheet<void>(
    context,
    (ctx) => StatefulBuilder(
      builder: (ctx, setSheet) {
        return Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                existing == null ? 'مصروف جديد' : 'تعديل مصروف',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: Gap.m),
              TextFormField(
                controller: title,
                decoration: fieldDecoration(ctx, 'البند / الملاحظة'),
                validator: requiredValidator,
              ),
              const SizedBox(height: Gap.s),
              TextFormField(
                controller: amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: fieldDecoration(ctx, 'المبلغ'),
                validator: positiveMoneyValidator,
              ),
              const SizedBox(height: Gap.s),
              TextFormField(
                controller: category,
                decoration: fieldDecoration(ctx, 'الفئة'),
              ),
              Wrap(
                spacing: Gap.xs,
                children: [
                  for (final cat in cats)
                    ActionChip(
                      label: Text(cat),
                      onPressed: () => category.text = cat,
                    ),
                ],
              ),
              TextButton.icon(
                onPressed: () async {
                  final d = await pickDate(ctx, when);
                  if (d != null) setSheet(() => when = d);
                },
                icon: const Icon(Icons.event),
                label: Text('التاريخ: ${formatDate(when)}'),
              ),
              SubmitButton(
                label: 'حفظ',
                busy: busy,
                onPressed: () async {
                  if (!form.currentState!.validate()) return;
                  setSheet(() => busy = true);
                  final ok = await runAction(
                    ctx,
                    () => c.saveExpense(
                      existing: existing,
                      title: title.text,
                      category: category.text,
                      amount: Money.tryParse(amount.text)!,
                      when: when,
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
    ),
  );
}
