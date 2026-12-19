import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/format.dart';
import '../../core/money.dart';
import '../../core/theme.dart';
import '../../core/ui_actions.dart';
import '../../core/widgets.dart';
import '../../domain/models.dart';

class TransfersScreen extends StatelessWidget {
  const TransfersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppScope.of(context);
    final list = c.snapshot.transfers.toList()
      ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
    final total = list
        .where((t) => !t.voided)
        .fold(const Money.zero(), (a, t) => a + t.amount);
    return Scaffold(
      appBar: AppBar(title: const Text('الحوالات الواردة')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _form(context),
        icon: const Icon(Icons.add),
        label: const Text('حوالة'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gap.m),
        children: [
          StatCard(
            label: 'إجمالي الحوالات الواردة',
            value: formatMoney(total),
            icon: Icons.south_west,
            hint: 'تزيد رصيد النقد، وليست إيرادًا',
          ),
          const BlockedNote(
            'التحويل بين حسابين (مصدر/وجهة) غير مدعوم: جدول transfers الحالي يسجّل الحوالات الواردة من مرسل فقط.',
          ),
          if (list.isEmpty)
            const SizedBox(
              height: 200,
              child: EmptyState(
                icon: Icons.south_west,
                title: 'لا توجد حوالات',
              ),
            ),
          for (final t in list)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          t.senderName,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Text(
                        formatMoney(t.amount),
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          decoration: t.voided
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '${formatDateTime(t.occurredAt)}${t.note == null ? '' : ' • ${t.note}'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (t.voided)
                    Text(
                      'ملغاة: ${t.voidReason ?? ''}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                        fontSize: 12,
                      ),
                    )
                  else
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: TextButton(
                        onPressed: () async {
                          final r = await askReason(context, 'إلغاء الحوالة');
                          if (r != null && context.mounted)
                            await runAction(
                              context,
                              () => c.voidTransfer(t, r),
                            );
                        },
                        child: Text(
                          'إلغاء',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  Future<void> _form(BuildContext context) {
    final c = AppScope.of(context);
    final form = GlobalKey<FormState>();
    final sender = TextEditingController();
    final phone = TextEditingController();
    final amount = TextEditingController();
    final note = TextEditingController();
    var busy = false;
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
                Text('حوالة واردة', style: Theme.of(ctx).textTheme.titleLarge),
                const SizedBox(height: Gap.m),
                TextFormField(
                  controller: sender,
                  decoration: fieldDecoration(ctx, 'اسم المرسل'),
                  validator: requiredValidator,
                ),
                const SizedBox(height: Gap.s),
                TextFormField(
                  controller: phone,
                  keyboardType: TextInputType.phone,
                  decoration: fieldDecoration(ctx, 'هاتف المرسل (اختياري)'),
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
                  controller: note,
                  decoration: fieldDecoration(ctx, 'ملاحظة (اختياري)'),
                ),
                const SizedBox(height: Gap.m),
                SubmitButton(
                  label: 'حفظ',
                  busy: busy,
                  onPressed: () async {
                    if (!form.currentState!.validate()) return;
                    setSheet(() => busy = true);
                    final ok = await runAction(
                      ctx,
                      () => c.recordTransfer(
                        sender: sender.text,
                        phone: phone.text,
                        amount: Money.tryParse(amount.text)!,
                        note: note.text,
                        when: DateTime.now(),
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
}
