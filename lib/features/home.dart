import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/ui.dart';
import '../data/model.dart';
import '../data/store.dart';
import 'expenses.dart';
import 'reports.dart';
import 'avatar.dart';
import 'device.dart';
import 'tracking.dart';
import '../data/entry_tools.dart';

class Home extends StatefulWidget {
  final Store store;
  const Home(this.store, {super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  late final db = widget.store;
  late Stream<Data> profile = db.profile;
  late Stream<List<Expense>> records = db.records;
  int attempt = 0;
  int parentPage = 0;
  void retry() => setState(() {
    profile = db.profile;
    records = db.records;
    attempt++;
  });
  late final Timer timer;
  int page = 0;
  late Data user;
  late List<Expense> rows, current;
  late List<String> categories;
  late Map<String, String> messages;
  late String name;
  late int limit, spent, level;
  bool get enabled => user['notifications'] != false;
  String keyFor(String id) => '${db.uid}.$id';
  bool read(String id) => prefs.getInt(keyFor(id)) != null;
  @override
  void initState() {
    super.initState();
    timer = Timer.periodic(const Duration(minutes: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    timer.cancel();
    super.dispose();
  }

  void go(int p) => setState(() {
    if (p > 4 && page <= 4) {
      parentPage = page;
    }
    page = p;
  });
  Future<void> perform(Future<void> Function() fn, [String? success]) async {
    try {
      await fn();
      if (mounted && success != null) tell(context, success);
    } catch (_) {
      if (mounted) {
        tell(
          context,
          t(
            'Could not complete this request. Check your connection and permissions.',
            'تعذر إتمام الطلب. تحقق من الاتصال والأذونات.',
          ),
        );
      }
    }
  }

  String? scheduled;
  int? previousLevel;
  late String warningId;
  void syncAlerts(DateTime week) {
    final next = DateTime(week.year, week.month, week.day + 7);
    final total = rows.during(week, next).total;
    final signature = '$week/$total/$ar/$enabled';
    if (signature != scheduled) {
      scheduled = signature;
      if (enabled) {
        unawaited(
          alertCall('schedule', {
            'when': next.millisecondsSinceEpoch,
            'body':
                '${t("Weekly spending", "الإنفاق الأسبوعي")} · ${money(total)}',
          }),
        );
      } else {
        unawaited(alertCall('clear'));
      }
    }
    if (enabled && previousLevel != null && level > previousLevel!) {
      final id = warningId;
      unawaited(sendOnce(id, warningLabel));
    }
    previousLevel = level;
  }

  Future<void> sendOnce(String id, String body) async {
    final key = keyFor('system-$id');
    if (!mounted || !enabled || prefs.getBool(key) == true) return;
    if (!await systemAllowed() ||
        !mounted ||
        !enabled ||
        id != warningId ||
        prefs.getBool(key) == true) {
      return;
    }
    await prefs.setBool(key, true);
    if (mounted && enabled) await alertCall('show', {'id': id, 'body': body});
  }

  Future<void> notifySaved() async {
    if (prefs.getBool(keyFor('askedAlerts')) != true) {
      await prefs.setBool(keyFor('askedAlerts'), true);
      if (mounted && enabled) await requestAlerts();
    }
    if (!mounted || !enabled) return;
    await alertCall('show', {
      'id': 'expense',
      'body': t('Expense added successfully', 'تمت إضافة المصروف بنجاح'),
    });
    if (mounted && level > 0) {
      await sendOnce(warningId, warningLabel);
    }
  }

  Future<void> requestAlerts() async {
    final allowed = await allowAlerts(context);
    if (!mounted) return;
    if (!allowed) {
      tell(
        context,
        t(
          'Android alerts are off. Check app notification settings.',
          'إشعارات أندرويد متوقفة. راجع إعدادات التطبيق.',
        ),
      );
    }
    setState(() => scheduled = null);
  }

  Future<void> tracking() async {
    final draft = await Navigator.push<Draft>(
      context,
      MaterialPageRoute(builder: (_) => Tracking(db.uid)),
    );
    if (draft != null && mounted) await openExpense(null, draft);
  }

  void derive(Data data, List<Expense> all) {
    user = data;
    rows = all;
    name = data['displayName'] ?? db.name;
    if (name.isEmpty) name = db.email.split('@').first;
    categories = {
      ...defaults,
      ...List<String>.from(data['customCategories'] ?? []),
    }.toList();
    final now = DateTime.now();
    current = all.during(month(now), month(now, 1));
    spent = current.total;
    limit = cents(data['monthlyBudget'] ?? 0);
    level = warning(spent, limit);
    warningId = budgetKey(now, level);
    final week = monday(now);
    syncAlerts(week);
    messages = enabled
        ? {
            if (level > 0) warningId: warningLabel,
            'week-$week':
                '${t('This week so far', 'هذا الأسبوع حتى الآن')} · ${money(rows.during(week, DateTime(week.year, week.month, week.day + 7)).total)}',
            for (final e in rows)
              if (prefs.getBool(keyFor('added-${e.id}')) == true)
                e.id: '${t('Expense added', 'تمت إضافة المصروف')} · ${e.title}',
          }
        : {};
    messages.removeWhere((k, _) => prefs.getInt(keyFor(k)) == 2);
  }

  String get warningLabel => budgetMessage(spent, limit);
  Future<void> add() => openExpense();
  Future<void> openExpense([Expense? original, Draft? imported]) async {
    final options = {
      ...categories,
      if (original != null) original.category,
    }.toList();
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => Entry(
          options,
          (title, amount, category, date, notes) async {
            if (!mounted) throw StateError('Session ended');
            final expenseId =
                original?.id ??
                (imported == null
                    ? db.nextId()
                    : importId(title, amount, date));
            final expense = Expense(
              expenseId,
              title,
              amount,
              category,
              date,
              notes,
            );
            if (original != null) {
              await db.revise(expense);
              return;
            }
            if (imported != null) {
              if (rows.any(
                (e) => importId(e.title, e.amount, e.date) == expenseId,
              )) {
                throw const DuplicateImport();
              }
              await db.importExpense(expense);
            } else {
              await db.add(expense);
            }
            if (mounted && enabled) {
              // Local notification storage must not cause a second submission.
              try {
                await prefs.setBool(keyFor('added-$expenseId'), true);
              } catch (_) {
                if (mounted) {
                  tell(
                    context,
                    t('Notification unavailable', 'تعذر عرض الإشعار'),
                  );
                }
              }
            }
          },
          original: original,
          imported: imported,
        ),
      ),
    );
    if (saved == true && mounted) {
      if (original == null && enabled && androidDevice) {
        unawaited(notifySaved());
      }
      setState(() {});
      tell(
        context,
        original == null
            ? t('Expense added successfully', 'تمت إضافة المصروف بنجاح')
            : t('Expense updated', 'تم تحديث المصروف'),
      );
    }
  }

  Future<void> edit(String field, String label) async {
    final budget = field == 'monthlyBudget',
        custom = field == 'customCategories';
    String value = budget
        ? (limit / 100).toStringAsFixed(2)
        : custom
        ? ''
        : name;
    final form = GlobalKey<FormState>();
    final result = await showDialog<String>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(label),
        content: Form(
          key: form,
          child: TextFormField(
            initialValue: value,
            autofocus: true,
            maxLength: budget ? 13 : 40,
            keyboardType: budget
                ? const TextInputType.numberWithOptions(decimal: true)
                : null,
            onChanged: (v) => value = v.trim(),
            validator: (_) =>
                value.isEmpty ||
                    budget && parseMoney(value) == null ||
                    custom &&
                        categories.any(
                          (s) =>
                              s.toLowerCase() == value.toLowerCase() ||
                              category(s) == value,
                        )
                ? t('Enter a valid, unique value', 'أدخل قيمة صحيحة وغير مكررة')
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: Text(t('Cancel', 'إلغاء')),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(c, value);
            },
            child: Text(t('Save', 'حفظ')),
          ),
        ],
      ),
    );
    if (result != null && mounted) {
      await perform(
        () => db.update({
          field: budget
              ? parseMoney(result)! / 100
              : custom
              ? FieldValue.arrayUnion([result])
              : result,
        }),
        t('Saved', 'تم الحفظ'),
      );
    }
  }

  Widget budgetCard() => panel(
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        Text(t('Monthly budget', 'الميزانية الشهرية')),
        title(money(limit), 23),
        LinearProgressIndicator(
          value: limit > 0 ? (spent / limit).clamp(0, 1) : 0,
          color: level >= 2
              ? Theme.of(context).colorScheme.error
              : level == 1
              ? Colors.orange.shade700
              : null,
          minHeight: 9,
          borderRadius: BorderRadius.circular(12),
        ),
        Text(
          '${money(spent)} ${t('spent', 'منفق')}  ·  ${usagePercent(spent, limit)}%',
        ),
        if (limit > 0)
          title('${t('Remaining', 'المتبقي')}  ${money(limit - spent)}', 16)
        else
          Text(t('No limit set', 'لم تحدد حداً بعد')),
        if (level > 0)
          Text(
            '⚠ $warningLabel',
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontWeight: FontWeight.bold,
            ),
          ),
      ],
    ),
  );
  Widget shortcut(IconData icon, String label, VoidCallback tap) => Expanded(
    child: InkWell(
      key: ValueKey(label),
      onTap: tap,
      borderRadius: BorderRadius.circular(22),
      child: panel(
        Column(
          spacing: 7,
          children: [
            CircleAvatar(
              backgroundColor: lilac,
              child: Icon(icon, color: purple),
            ),
            title(label, 14),
          ],
        ),
      ),
    ),
  );
  Widget link(IconData icon, String label, VoidCallback tap) => ListTile(
    leading: Icon(icon),
    title: Text(label),
    trailing: const Icon(Icons.arrow_forward_ios_rounded, size: 16),
    onTap: tap,
  );
  Widget get logout => link(
    Icons.logout,
    t('Sign out', 'تسجيل الخروج'),
    () => perform(FirebaseAuth.instance.signOut),
  );
  Widget dashboard() => content([
    Row(
      children: [
        ProfileAvatar(user['avatarBase64']),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title('${t('Hello,', 'مرحباً،')} ${name.split(' ').first} 👋'),
              Text(t('Manage your expenses', 'تابع مصروفاتك بسهولة')),
            ],
          ),
        ),
        IconButton(
          tooltip: t('Notifications', 'الإشعارات'),
          onPressed: () => go(7),
          icon: Badge(
            isLabelVisible: messages.keys.any((id) => !read(id)),
            child: const Icon(Icons.notifications_outlined),
          ),
        ),
      ],
    ),
    spending(
      '${t('This month', 'هذا الشهر')} · ${t('Total expenses', 'إجمالي المصروفات')}',
      spent,
    ),
    Row(
      spacing: 14,
      children: [
        shortcut(Icons.add, t('Add Expense', 'إضافة مصروف'), add),
        shortcut(Icons.list_alt, t('History', 'السجل'), () => go(1)),
      ],
    ),
    Row(
      spacing: 14,
      children: [
        shortcut(Icons.bar_chart, t('Reports', 'التقارير'), () => go(3)),
        shortcut(Icons.track_changes, t('Budget', 'الميزانية'), () => go(5)),
      ],
    ),
    InkWell(
      onTap: () => go(5),
      borderRadius: BorderRadius.circular(22),
      child: budgetCard(),
    ),
    breakdown(current),
    title(t('Recent transactions', 'أحدث المعاملات')),
    if (rows.isEmpty)
      action(t('Add your first expense', 'أضف مصروفك الأول'), add),
    for (final e in rows.take(4))
      panel(transaction(e, edit: () => openExpense(e))),
  ]);
  Widget view(List<String> labels) {
    final notifications = labels[7], settings = labels[6];
    return switch (page) {
      0 => dashboard(),
      1 => History(
        rows,
        categories,
        (id) => perform(
          () => db.remove(id),
          t('Expense deleted', 'تم حذف المصروف'),
        ),
        openExpense,
      ),
      3 => Reports(rows),
      4 => content([
        panel(
          Column(
            spacing: 8,
            children: [
              ProfileAvatar(user['avatarBase64'], save: db.saveAvatar),
              title(name, 22),
              Text(db.email),
            ],
          ),
          hero: true,
        ),
        panel(
          Column(
            children: [
              link(
                Icons.person_outline,
                t('Edit profile', 'تعديل الملف'),
                () => edit('displayName', t('Full name', 'الاسم الكامل')),
              ),
              link(Icons.track_changes, labels[5], () => go(5)),
              link(Icons.category_outlined, labels[8], () => go(8)),
              link(Icons.notifications_outlined, notifications, () => go(7)),
              link(Icons.settings_outlined, settings, () => go(6)),
              logout,
            ],
          ),
        ),
      ]),
      5 => content([
        const Icon(Icons.track_changes, size: 96, color: purple),
        budgetCard(),
        action(
          t('Edit budget', 'تعديل الميزانية'),
          () => edit(
            'monthlyBudget',
            t('Monthly limit (EGP)', 'الحد الشهري (EGP)'),
          ),
        ),
      ]),
      6 => content([
        panel(
          Column(
            children: [
              SwitchListTile(
                title: Text(t('Arabic', 'العربية')),
                value: ar,
                onChanged: (v) => change('ar', v),
              ),
              SwitchListTile(
                title: Text(t('Dark mode', 'الوضع الداكن')),
                value: dark,
                onChanged: (v) => change('dark', v),
              ),
              SwitchListTile(
                title: Text(notifications),
                value: enabled,
                onChanged: (v) => perform(() async {
                  await db.update({'notifications': v});
                  if (v && mounted && androidDevice) await requestAlerts();
                }),
              ),
              if (enabled && androidDevice)
                link(
                  Icons.notifications_active_outlined,
                  t('Allow Android alerts', 'السماح بإشعارات أندرويد'),
                  requestAlerts,
                ),
              link(
                Icons.receipt_long_outlined,
                t('Automatic Tracking', 'التتبع التلقائي'),
                tracking,
              ),
              link(Icons.lock_outline, labels[9], () => go(9)),
              link(
                Icons.info_outline,
                t('About', 'عن التطبيق'),
                () => showAboutDialog(
                  context: context,
                  applicationName: 'Quick Pocket Expense',
                  applicationVersion: '1.0.0',
                  children: [
                    Text(
                      t(
                        'Personal expense tracker in Egyptian pounds.',
                        'متابعة المصروفات الشخصية بالجنيه المصري.',
                      ),
                    ),
                  ],
                ),
              ),
              logout,
            ],
          ),
        ),
      ]),
      7 => content([
        if (messages.isEmpty)
          Text(
            enabled
                ? t('No notifications', 'لا توجد إشعارات')
                : t('Notifications are off', 'الإشعارات متوقفة'),
          ),
        if (messages.isNotEmpty)
          TextButton(
            onPressed: () async {
              unawaited(alertCall('dismiss'));
              for (final id in messages.keys.toList()) {
                await prefs.setInt(keyFor(id), 2);
              }
              if (mounted) setState(() {});
            },
            child: Text(t('Clear notifications', 'مسح الإشعارات')),
          ),
        for (final e in messages.entries)
          panel(
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                read(e.key) ? Icons.done_all : Icons.notifications_active,
                color: purple,
              ),
              title: Text(e.value),
              subtitle: Text(
                read(e.key)
                    ? t('Read', 'مقروء')
                    : t('Mark as read', 'تحديد كمقروء'),
              ),
              onTap: () async {
                await prefs.setInt(keyFor(e.key), 1);
                if (mounted) setState(() {});
              },
            ),
          ),
      ]),
      8 => content([
        action(
          t('Add category', 'إضافة فئة'),
          () => edit('customCategories', t('Category name', 'اسم الفئة')),
        ),
        panel(
          Column(
            children: [
              for (final s in categories)
                ListTile(leading: badge(s), title: Text(category(s))),
            ],
          ),
        ),
      ]),
      _ => content([
        panel(
          Column(
            spacing: 12,
            children: [
              title(t('Account information', 'معلومات الحساب')),
              Text(db.email),
              Text(t('Verified email', 'بريد مؤكد')),
              Text(
                t(
                  'Expenses are saved under your Firebase account. Sign out on shared devices.',
                  'تُحفظ مصروفاتك في حسابك على فايربيس. سجّل الخروج على الأجهزة المشتركة.',
                ),
              ),
            ],
          ),
        ),
        action(
          t('Send password reset email', 'إرسال رابط تغيير كلمة المرور'),
          () => perform(
            () => FirebaseAuth.instance.sendPasswordResetEmail(email: db.email),
            t('Check your inbox', 'راجع بريدك'),
          ),
        ),
      ]),
    };
  }

  Widget waiting(bool error) => Scaffold(
    body: Center(
      child: error
          ? Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  t('Unable to load account data', 'تعذر تحميل بيانات الحساب'),
                ),
                FilledButton(
                  onPressed: retry,
                  child: Text(t('Retry', 'إعادة المحاولة')),
                ),
                logout,
              ],
            )
          : const CircularProgressIndicator(),
    ),
  );
  @override
  Widget build(BuildContext context) {
    Localizations.localeOf(context);
    final labels = [
      t('Home', 'الرئيسية'),
      t('Expenses', 'المصروفات'),
      t('Add', 'إضافة'),
      t('Reports', 'التقارير'),
      t('Profile', 'حسابي'),
      t('Monthly budget', 'الميزانية الشهرية'),
      t('Settings', 'الإعدادات'),
      t('Notifications', 'الإشعارات'),
      t('Categories', 'الفئات'),
      t('Privacy and security', 'الخصوصية والأمان'),
    ];
    void back() => go(
      page == 9
          ? 6
          : page > 4
          ? parentPage
          : 0,
    );
    return StreamBuilder<Data>(
      key: ValueKey(attempt),
      stream: profile,
      builder: (_, p) {
        if (!p.hasData) return waiting(p.hasError);
        return StreamBuilder<List<Expense>>(
          stream: records,
          builder: (_, r) {
            if (!r.hasData) return waiting(r.hasError);
            derive(p.data!, r.data!);
            return PopScope(
              canPop: page == 0,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop) back();
              },
              child: Scaffold(
                appBar: page == 0
                    ? null
                    : AppBar(
                        leading: BackButton(onPressed: back),
                        title: title(labels[page]),
                        actions: page == 4
                            ? [
                                IconButton(
                                  tooltip: labels[6],
                                  onPressed: () => go(6),
                                  icon: const Icon(Icons.settings_outlined),
                                ),
                              ]
                            : null,
                      ),
                body: SafeArea(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: KeyedSubtree(
                      key: ValueKey(page),
                      child: view(labels),
                    ),
                  ),
                ),
                bottomNavigationBar: page > 4
                    ? null
                    : NavigationBar(
                        selectedIndex: page,
                        onDestinationSelected: (i) => i == 2 ? add() : go(i),
                        destinations: [
                          for (final (i, icon) in [
                            Icons.home_rounded,
                            Icons.account_balance_wallet_outlined,
                            Icons.add,
                            Icons.bar_chart,
                            Icons.person_outline,
                          ].indexed)
                            NavigationDestination(
                              icon: i == 2
                                  ? const CircleAvatar(
                                      backgroundColor: purple,
                                      child: Icon(
                                        Icons.add,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(icon),
                              label: labels[i],
                            ),
                        ],
                      ),
              ),
            );
          },
        );
      },
    );
  }
}

String budgetMessage(int spent, int limit) {
  final percent = usagePercent(spent, limit);
  return switch (warning(spent, limit)) {
    1 => t(
      'You have used $percent% of your monthly budget.',
      'لقد استهلكت $percent% من ميزانيتك الشهرية.',
    ),
    2 => t(
      'You have reached your monthly budget (100%).',
      'لقد بلغت ميزانيتك الشهرية (100%).',
    ),
    3 => t(
      'You have exceeded your monthly budget.',
      'لقد تجاوزت ميزانيتك الشهرية.',
    ),
    _ => '',
  };
}
