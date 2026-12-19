import 'package:flutter/material.dart';

import '../../app.dart';
import '../../core/pdf_actions.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../domain/calculations.dart';
import '../../domain/reports.dart';
import '../../pdf/pdf_builder.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportKind _kind = ReportKind.sales;
  int _mode = 2;
  Period? _custom;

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
    final s = AppScope.of(context).snapshot;
    final p = _period();
    final report = buildReport(_kind, s, p);
    return Scaffold(
      appBar: AppBar(
        title: const Text('التقارير'),
        actions: [
          IconButton(
            tooltip: 'PDF / طباعة / مشاركة',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: () => offerPdf(
              context,
              () => reportPdf(report, s.storeName),
              'report',
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(Gap.m),
        children: [
          Wrap(
            spacing: Gap.s,
            runSpacing: Gap.xs,
            children: [
              for (final k in ReportKind.values)
                ChoiceChip(
                  label: Text(k.label),
                  selected: _kind == k,
                  onSelected: (_) => setState(() => _kind = k),
                ),
            ],
          ),
          const Divider(),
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
          const SizedBox(height: Gap.s),
          Text(report.title, style: Theme.of(context).textTheme.titleLarge),
          AppCard(
            child: Column(
              children: [
                for (final e in report.summary)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(child: Text(e.key)),
                        Flexible(
                          child: Text(
                            e.value,
                            textDirection: TextDirection.ltr,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (report.rows.isEmpty)
            const SizedBox(
              height: 160,
              child: EmptyState(
                icon: Icons.insights_outlined,
                title: 'لا توجد بيانات في هذه الفترة',
              ),
            )
          else
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: [
                  for (final h in report.headers) DataColumn(label: Text(h)),
                ],
                rows: [
                  for (final r in report.rows.take(500))
                    DataRow(
                      cells: [for (final cell in r) DataCell(Text(cell))],
                    ),
                ],
              ),
            ),
          if (report.rows.length > 500)
            const Text('يُعرض أول 500 صف؛ ملف PDF يحوي الكل.'),
          const SizedBox(height: Gap.l),
        ],
      ),
    );
  }
}
