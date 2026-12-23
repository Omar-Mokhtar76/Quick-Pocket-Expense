import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../core/ui.dart';
import '../data/model.dart';
import 'reports.dart';

import 'package:flutter/services.dart';

import '../data/entry_tools.dart';
import 'device.dart';

String dateLabel(DateTime d) => DateFormat.yMMMd(ar ? 'ar' : 'en').format(d);

class Entry extends StatefulWidget {
  final List<String> categories;
  final Future<void> Function(String, int, String, DateTime, String) save;
  final Expense? original;
  final Draft? imported;
  const Entry(
    this.categories,
    this.save, {
    super.key,
    this.original,
    this.imported,
  });
  @override
  State<Entry> createState() => _EntryState();
}

class _EntryState extends State<Entry> {
  String name = '', amount = '', cat = 'Other', notes = '';
  DateTime date = DateTime.now();
  bool busy = false;
  late bool manual;
  bool listening = false;
  String? stateLabel;
  void changeTitle(String value) {
    name = value;
    if (manual) return;
    final guess = suggest(value, widget.categories);
    final next = widget.categories.contains(guess)
        ? guess
        : widget.categories.first;
    if (next != cat) setState(() => cat = next);
  }

  Future<String?> chooseArabic() => showDialog<String>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('الإدخال الصوتي بالعربية'),
      content: const Text(
        'قد ترسل خدمة التعرف على الكلام في أندرويد صوتك عبر الإنترنت لمعالجته. لا تذكر بيانات حساسة. إذا لم تتوفر العربية المصرية، جرّب العربية السعودية أو اكتب يدوياً.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(c),
          child: const Text('إلغاء'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(c, 'ar-SA'),
          child: const Text('العربية (السعودية)'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(c, 'ar-EG'),
          child: const Text('العربية (مصر)'),
        ),
      ],
    ),
  );
  Future<void> speak() async {
    if (listening) return;
    FocusScope.of(context).unfocus();
    final locale = ar ? await chooseArabic() : 'en-US';
    if (!mounted || locale == null) return;
    setState(() {
      listening = true;
      stateLabel = t(
        'Listening… Use Back to cancel',
        'جارٍ الاستماع… اضغط رجوع للإلغاء',
      );
    });
    try {
      final result = await device.invokeMethod<String>('voice', locale);
      if (!mounted) return;
      if (result == null || result.trim().isEmpty) {
        stateLabel = t(
          'Voice input cancelled',
          'تم إلغاء الإدخال الصوتي أو لم تتوفر الخدمة. يمكنك تجربة لهجة عربية أخرى.',
        );
        return;
      }
      setState(() => stateLabel = t('Processing…', 'جارٍ التحليل…'));
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final draft = spoken(result);
      if (draft.title.isNotEmpty) {
        titleInput.text = draft.title.substring(
          0,
          draft.title.length.clamp(0, 100),
        );
        changeTitle(titleInput.text);
      }
      if (draft.amount != null) {
        amountInput.text = amount = (draft.amount! / 100).toStringAsFixed(2);
      }
      stateLabel = t(
        'Review the title, amount and category before saving.',
        'راجع العنوان والمبلغ والفئة قبل الحفظ.',
      );
    } on PlatformException catch (e) {
      stateLabel = e.code == 'denied'
          ? t(
              'Microphone denied. Allow it in Android settings or type instead.',
              'تم رفض الميكروفون. فعّله من إعدادات أندرويد أو اكتب يدوياً.',
            )
          : t(
              'Speech unavailable. Type your expense.',
              'تعذر التعرف على الصوت. جرّب لهجة عربية أخرى أو اكتب المصروف.',
            );
    } on MissingPluginException {
      stateLabel = t('Speech unavailable', 'الإدخال الصوتي غير متاح');
    } finally {
      if (mounted) setState(() => listening = false);
    }
  }

  bool get editing => widget.original != null;
  late final TextEditingController titleInput, amountInput, notesInput;
  @override
  void initState() {
    super.initState();
    final old = widget.original;
    manual = old != null;
    if (!widget.categories.contains(cat)) cat = widget.categories.first;
    final draft = widget.imported;
    if (draft != null) {
      name = draft.title;
      date = draft.date!;
      amount = (draft.amount! / 100).toStringAsFixed(2);
      cat = suggest(name, widget.categories);
    }
    if (old != null) {
      name = old.title;
      amount = (old.amount / 100).toStringAsFixed(2);
      cat = old.category;
      date = old.date;
      notes = old.notes;
    }
    titleInput = TextEditingController(text: name);
    amountInput = TextEditingController(text: amount);
    notesInput = TextEditingController(text: notes);
  }

  @override
  void dispose() {
    titleInput.dispose();
    amountInput.dispose();
    notesInput.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy) return;
    final value = parseMoney(amount);
    if (value == null || value <= 0 || name.trim().isEmpty) {
      tell(
        context,
        t(
          'Enter a title and positive amount with up to two decimals',
          'أدخل عنواناً ومبلغاً موجباً بمنزلتين عشريتين كحد أقصى',
        ),
      );
      return;
    }
    setState(() => busy = true);
    try {
      await widget.save(name, value, cat, date, notes);
      if (mounted) Navigator.pop(context, true);
    } on DuplicateImport {
      if (mounted) {
        setState(() => busy = false);
        tell(context, t('This expense already exists', 'المصروف موجود بالفعل'));
      }
    } catch (_) {
      if (mounted) {
        setState(() => busy = false);
        tell(context, t('Could not save expense', 'تعذر حفظ المصروف'));
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      appBar: AppBar(
        title: title(
          editing
              ? t('Edit Expense', 'تعديل المصروف')
              : t('Add Expense', 'إضافة مصروف'),
        ),
      ),
      body: AbsorbPointer(
        absorbing: busy || listening,
        child: content([
          TextField(
            controller: titleInput,
            maxLength: 100,
            onChanged: changeTitle,
            decoration: InputDecoration(
              labelText: t('Expense title', 'اسم المصروف'),
              prefixIcon: const Icon(Icons.edit_outlined),
              suffixIcon: androidDevice
                  ? IconButton(
                      tooltip: t('Voice entry', 'الإدخال الصوتي'),
                      onPressed: speak,
                      icon: const Icon(Icons.mic_rounded),
                    )
                  : null,
            ),
          ),
          if (stateLabel != null) Text(stateLabel!, semanticsLabel: stateLabel),
          TextField(
            controller: amountInput,
            textDirection: TextDirection.ltr,
            onChanged: (s) => amount = s,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: t('Amount', 'المبلغ'),
              suffixText: 'EGP',
              hintText: '0.00',
            ),
          ),
          DropdownButtonFormField<String>(
            isExpanded: true,
            key: ValueKey(cat),
            initialValue: cat,
            decoration: InputDecoration(labelText: t('Category', 'الفئة')),
            items: [
              for (final s in widget.categories)
                DropdownMenuItem(
                  value: s,
                  child: Row(
                    children: [
                      badge(s),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          category(s),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            onChanged: (s) => setState(() {
              manual = true;
              cat = s!;
            }),
          ),
          panel(
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(dateLabel(date)),
              leading: const Icon(Icons.calendar_month),
              trailing: const Icon(Icons.expand_more),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: date.isAfter(DateTime.now())
                      ? DateTime.now()
                      : date,
                  firstDate: DateTime(1900),
                  lastDate: DateTime.now(),
                );
                if (d != null && mounted) setState(() => date = d);
              },
            ),
          ),
          TextField(
            controller: notesInput,
            maxLength: 500,
            maxLines: 3,
            onChanged: (s) => notes = s,
            decoration: InputDecoration(
              labelText: t('Notes (optional)', 'ملاحظات (اختياري)'),
            ),
          ),
          action(
            widget.imported != null
                ? t('Confirm import', 'تأكيد الاستيراد')
                : editing
                ? t('Save changes', 'حفظ التعديلات')
                : t('Add Expense', 'إضافة مصروف'),
            busy ? null : submit,
          ),
        ]),
      ),
    ),
  );
}

Widget transaction(Expense e, {VoidCallback? remove, VoidCallback? edit}) =>
    ListTile(
      onTap: edit,
      contentPadding: EdgeInsets.zero,
      leading: badge(e.category),
      isThreeLine: remove != null,
      title: Text(
        e.title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
      subtitle: Text(
        [
          category(e.category),
          if (remove == null) dateLabel(e.date),
          if (e.notes.isNotEmpty) e.notes,
        ].join(' · '),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: FittedBox(
        fit: BoxFit.scaleDown,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 105),
              child: FittedBox(child: title(money(e.amount), 14)),
            ),
            if (remove != null)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: t('Edit expense', 'تعديل المصروف'),
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 36,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: edit,
                    icon: const Icon(Icons.edit_outlined, size: 19),
                  ),
                  IconButton(
                    tooltip: t('Delete expense', 'حذف المصروف'),
                    constraints: const BoxConstraints.tightFor(
                      width: 44,
                      height: 36,
                    ),
                    padding: EdgeInsets.zero,
                    onPressed: remove,
                    icon: const Icon(Icons.delete_outline, size: 19),
                  ),
                ],
              ),
          ],
        ),
      ),
    );

class History extends StatefulWidget {
  final List<Expense> rows;
  final List<String> categories;
  final ValueChanged<String> remove;
  final ValueChanged<Expense> edit;
  const History(
    this.rows,
    this.categories,
    this.remove,
    this.edit, {
    super.key,
  });
  @override
  State<History> createState() => _HistoryState();
}

class _HistoryState extends State<History> {
  String query = '', filter = '';
  @override
  Widget build(BuildContext context) {
    final rows = widget.rows
        .where(
          (e) =>
              (filter.isEmpty || filter == e.category) &&
              '${e.title} ${e.notes} ${category(e.category)}'
                  .toLowerCase()
                  .contains(query),
        )
        .toList();
    return content([
      TextField(
        onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: t('Search expenses', 'ابحث عن مصروف'),
        ),
      ),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (final s in ['', ...widget.categories])
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 8),
                child: ChoiceChip(
                  showCheckmark: false,
                  label: Text(s.isEmpty ? t('All', 'الكل') : category(s)),
                  selected: filter == s,
                  onSelected: (_) => setState(() => filter = s),
                ),
              ),
          ],
        ),
      ),
      spending(t('Total expenses', 'إجمالي المصروفات'), rows.total),
      if (rows.isEmpty) Text(t('No expenses found', 'لا توجد مصروفات')),
      for (final (i, e) in rows.indexed) ...[
        if (i == 0 || day(rows[i - 1].date) != day(e.date))
          title(dateLabel(e.date), 16),
        panel(
          transaction(
            e,
            edit: () => widget.edit(e),
            remove: () async {
              final yes = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: Text(t('Delete expense?', 'حذف المصروف؟')),
                  content: Text(e.title),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(c),
                      child: Text(t('Cancel', 'إلغاء')),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(c, true),
                      child: Text(t('Delete', 'حذف')),
                    ),
                  ],
                ),
              );
              if (yes == true && mounted) widget.remove(e.id);
            },
          ),
        ),
      ],
    ]);
  }
}
