import 'dart:math';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;

import '../core/ui.dart';
import '../data/model.dart';

const icons = [
  Icons.restaurant_rounded,
  Icons.directions_car,
  Icons.shopping_bag_outlined,
  Icons.receipt_long,
  Icons.sports_esports,
  Icons.favorite,
  Icons.school,
  Icons.more_horiz,
];
const colors = [
  Color(0xff8756ed),
  Color(0xfffe7959),
  Color(0xffffb342),
  Color(0xff4288fa),
  Color(0xffde66b8),
  Color(0xfffa5476),
  Color(0xff6461da),
  Color(0xff997abd),
];
String category(String s) => ar && defaults.contains(s)
    ? [
        'طعام',
        'مواصلات',
        'تسوق',
        'فواتير',
        'ترفيه',
        'صحة',
        'تعليم',
        'أخرى',
      ][defaults.indexOf(s)]
    : s;
Color categoryColor(String s) {
  final i = defaults.indexOf(s);
  return i >= 0
      ? colors[i]
      : HSLColor.fromAHSL(1, (s.hashCode % 360).toDouble(), .65, .62).toColor();
}

Widget badge(String s) {
  final i = defaults.indexOf(s), color = categoryColor(s);
  return CircleAvatar(
    backgroundColor: color.withAlpha(30),
    child: Icon(i < 0 ? Icons.label_outline : icons[i], color: color),
  );
}

class Ring extends CustomPainter {
  final List<int> values;
  final int total;
  final List<Color> palette;
  Ring(this.values, this.total, this.palette);
  @override
  void paint(Canvas canvas, Size size) {
    var angle = -pi / 2;
    for (final (i, n) in values.indexed) {
      final sweep = 2 * pi * n / total;
      canvas.drawArc(
        (Offset.zero & size).deflate(11),
        angle,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 19
          ..color = palette[i],
      );
      angle += sweep;
    }
  }

  @override
  bool shouldRepaint(Ring old) => true;
}

Widget breakdown(List<Expense> rows) {
  final sums = rows.breakdown.entries.toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final total = rows.total;
  return panel(
    Column(
      children: [
        title(t('Expenses by category', 'المصروفات حسب الفئة'), 16),
        const SizedBox(height: 16),
        if (total <= 0)
          Text(t('No expenses in this period', 'لا توجد مصروفات في هذه الفترة'))
        else ...[
          SizedBox.square(
            dimension: 154,
            child: CustomPaint(
              painter: Ring(
                sums.map((e) => e.value).toList(),
                total,
                sums.map((e) => categoryColor(e.key)).toList(),
              ),
              child: Center(
                child: SizedBox(
                  width: 103,
                  child: FittedBox(child: title(money(total), 15)),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final e in sums)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.circle, color: categoryColor(e.key), size: 12),
                  const SizedBox(width: 8),
                  Expanded(child: Text(category(e.key))),
                  Expanded(
                    flex: 2,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: title(money(e.value), 14),
                        ),
                        Text(
                          '${(e.value * 100 / total).toStringAsFixed(1)}%',
                          textDirection: TextDirection.ltr,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ],
    ),
  );
}

Widget spending(String label, int sum) => panel(
  Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            FittedBox(child: title(money(sum), 28)),
          ],
        ),
      ),
      const Icon(
        Icons.stacked_line_chart_rounded,
        size: 62,
        color: Colors.white70,
      ),
    ],
  ),
  hero: true,
);

class Reports extends StatefulWidget {
  final List<Expense> rows;
  const Reports(this.rows, {super.key});
  @override
  State<Reports> createState() => _ReportsState();
}

class _ReportsState extends State<Reports> {
  int period = 1;
  DateTimeRange? range;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final start = [
          monday(now),
          month(now),
          DateTime(now.year),
          range?.start ?? now,
        ][period],
        last = period == 3 ? range!.end : now;
    final rows = widget.rows.through(start, last);
    final locale = ar ? 'ar' : 'en';
    final months = [for (int i = 5; i >= 0; i--) month(last, -i)];
    final data = widget.rows.trend(last);
    final peak = data.fold<int>(1, max);
    return content([
      Wrap(
        spacing: 6,
        children: [
          for (final (i, label) in [
            t('Weekly', 'أسبوعي'),
            t('Monthly', 'شهري'),
            t('Yearly', 'سنوي'),
            t('Custom', 'مخصص'),
          ].indexed)
            ChoiceChip(
              showCheckmark: false,
              label: Text(label),
              selected: period == i,
              onSelected: (_) async {
                if (i == 3) {
                  final result = await showDateRangePicker(
                    context: context,
                    firstDate: DateTime(1900),
                    lastDate: now,
                    initialDateRange: range,
                  );
                  if (result == null || !mounted) return;
                  range = result;
                }
                setState(() => period = i);
              },
            ),
        ],
      ),
      spending(
        '${DateFormat.yMMMd(locale).format(start)} – ${DateFormat.yMMMd(locale).format(last)}',
        rows.total,
      ),
      breakdown(rows),
      panel(
        Column(
          children: [
            title(t('Monthly trend', 'الإنفاق الشهري')),
            const Text('EGP'),
            Text(
              '${t('Six months ending', 'ستة أشهر تنتهي في')} ${DateFormat.yMMMd(locale).format(last)}',
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (i, d) in months.indexed)
                  Expanded(
                    child: Column(
                      children: [
                        Tooltip(
                          message: money(data[i]),
                          child: FittedBox(
                            child: Text(
                              NumberFormat.compact(locale: locale)
                                  .format(data[i] / 100),
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 350),
                          height: data[i] == 0
                              ? 0
                              : max(3.0, 105 * data[i] / peak),
                          margin: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            gradient: i == 5 ? gradient : null,
                            color: i == 5 ? null : lilac,
                            borderRadius: BorderRadius.circular(7),
                          ),
                        ),
                        FittedBox(
                          child: Text(DateFormat.MMM(locale).format(d)),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ]);
  }
}
