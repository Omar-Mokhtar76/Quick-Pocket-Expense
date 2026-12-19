import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../core/ui.dart';

class Access extends StatefulWidget {
  final User? user;
  const Access(this.user, {super.key});
  @override
  State<Access> createState() => _AccessState();
}

class _AccessState extends State<Access> {
  int page = prefs.getBool('started') == true ? 1 : 0, slide = 0;
  bool remember = prefs.getBool('remember') ?? true, busy = false;
  final fields = List.generate(4, (_) => TextEditingController());
  final hidden = [false, false, true, true];
  FirebaseAuth get auth => FirebaseAuth.instance;
  @override
  void dispose() {
    for (final f in fields) {
      f.dispose();
    }
    super.dispose();
  }

  void go(int p) {
    if (busy) return;
    hidden[2] = hidden[3] = true;
    fields[2].clear();
    fields[3].clear();
    setState(() => page = p);
  }

  Future<void> run(Future<void> Function() fn) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await fn();
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        tell(context, switch (e.code) {
          'email-already-in-use' => t(
            'Email already registered',
            'البريد مسجل بالفعل',
          ),
          'weak-password' => t(
            'Choose a stronger password',
            'اختر كلمة مرور أقوى',
          ),
          'invalid-email' => t('Invalid email', 'البريد غير صالح'),
          'too-many-requests' => t('Please try again later', 'حاول لاحقاً'),
          'network-request-failed' => t(
            'Check your connection',
            'تحقق من اتصالك',
          ),
          _ => t(
            'Check your email and password',
            'تحقق من البريد وكلمة المرور',
          ),
        });
      }
    } catch (_) {
      if (mounted) {
        tell(context, t('Unable to complete the request', 'تعذر إتمام الطلب'));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void submit() => run(() async {
    final name = fields[0].text.trim(),
        email = fields[1].text.trim(),
        pass = fields[2].text;
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      tell(context, t('Enter a valid email', 'أدخل بريداً صحيحاً'));
      return;
    }
    if (page == 3) {
      await auth.setLanguageCode(ar ? 'ar' : 'en');
      await auth.sendPasswordResetEmail(email: email);
      if (mounted) {
        tell(context, t('Check your inbox', 'راجع بريدك'));
        setState(() => page = 1);
      }
      return;
    }
    if (pass.isEmpty ||
        page == 2 &&
            (name.isEmpty || pass.length < 6 || pass != fields[3].text)) {
      tell(
        context,
        t(
          'Enter your details and matching passwords (6+ characters)',
          'أكمل البيانات وطابق كلمتي المرور (٦ أحرف على الأقل)',
        ),
      );
      return;
    }
    await prefs.setBool('remember', remember);
    await auth.setLanguageCode(ar ? 'ar' : 'en');
    if (page == 2) {
      final result = await auth.createUserWithEmailAndPassword(
        email: email,
        password: pass,
      );
      final account = result.user!;
      try {
        await account.updateDisplayName(name);
      } finally {
        await account.sendEmailVerification();
      }
    } else {
      await auth.signInWithEmailAndPassword(email: email, password: pass);
    }
  });
  Widget field(int i, String label, IconData icon) => TextField(
    controller: fields[i],
    key: ValueKey(i),
    autocorrect: i == 0,
    enableSuggestions: i == 0,
    textDirection: i == 0 ? null : TextDirection.ltr,
    textInputAction: TextInputAction.next,
    obscureText: hidden[i],
    keyboardType: i == 1 ? TextInputType.emailAddress : null,
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      suffixIcon: i < 2
          ? null
          : IconButton(
              onPressed: () => setState(() => hidden[i] = !hidden[i]),
              icon: Icon(
                hidden[i]
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
              ),
            ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final user = widget.user;
    final login = t('Login', 'تسجيل الدخول'),
        signup = t('Sign Up', 'إنشاء حساب'),
        reset = t('Reset password', 'إعادة تعيين كلمة المرور');
    final heading = user != null
        ? t('Verify email', 'تأكيد البريد')
        : ['', login, signup, reset][page];
    return Scaffold(
      appBar: AppBar(
        leading: user == null && page > 0
            ? BackButton(onPressed: () => go(page == 1 ? 0 : 1))
            : null,
        title: title(heading),
        actions: [
          TextButton(
            onPressed: () => change('ar', !ar),
            child: Text(ar ? 'English' : 'العربية'),
          ),
        ],
      ),
      body: content(
        user != null
            ? [
                const Icon(
                  Icons.mark_email_unread_outlined,
                  size: 96,
                  color: purple,
                ),
                Text(
                  t(
                    'Check your inbox or resend the verification link to',
                    'تحقق من بريدك أو أعد إرسال رابط التحقق إلى',
                  ),
                ),
                Text(user.email ?? ''),
                action(
                  t('I verified my email', 'أكدت بريدي'),
                  busy
                      ? null
                      : () => run(() async {
                          await user.reload();
                          if (auth.currentUser?.emailVerified == true) {
                            await auth.currentUser!.getIdToken(true);
                          } else if (context.mounted) {
                            tell(
                              context,
                              t('Verification pending', 'لم يتم التأكيد بعد'),
                            );
                          }
                        }),
                ),
                TextButton(
                  onPressed: () => run(() async {
                    await auth.setLanguageCode(ar ? 'ar' : 'en');
                    await user.sendEmailVerification();
                    if (context.mounted) {
                      tell(context, t('Email sent', 'تم الإرسال'));
                    }
                  }),
                  child: Text(
                    t('Resend verification', 'إعادة إرسال رابط التحقق'),
                  ),
                ),
                TextButton(
                  onPressed: busy ? null : () => run(auth.signOut),
                  child: Text(t('Sign out', 'خروج')),
                ),
              ]
            : page == 0
            ? [
                SizedBox(
                  height: MediaQuery.sizeOf(context).height * .55,
                  child: PageView(
                    onPageChanged: (v) => setState(() => slide = v),
                    children: [
                      for (var i = 0; i < 3; i++)
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: FittedBox(
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      width: 238,
                                      height: 238,
                                      decoration: const BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: RadialGradient(
                                          colors: [lilac, Color(0x008b6dff)],
                                        ),
                                      ),
                                    ),
                                    Transform.rotate(
                                      angle: -.4,
                                      child: const Icon(
                                        Icons.credit_card_rounded,
                                        size: 146,
                                        color: Color(0xffffc867),
                                      ),
                                    ),
                                    Container(
                                      margin: const EdgeInsets.only(top: 48),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 25,
                                        vertical: 12,
                                      ),
                                      decoration: BoxDecoration(
                                        gradient: gradient,
                                        borderRadius: BorderRadius.circular(32),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x556a5ae0),
                                            blurRadius: 24,
                                            offset: Offset(0, 12),
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        [
                                          Icons.account_balance_wallet_rounded,
                                          Icons.track_changes,
                                          Icons.bar_chart_rounded,
                                        ][i],
                                        size: 94,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Text(
                              [
                                'Quick Pocket\nExpense',
                                t('Monthly budget', 'ميزانية الشهر'),
                                t('Spending reports', 'تقارير الإنفاق'),
                              ][i],
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 29,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              [
                                t(
                                  'Track your expenses, set your monthly\nbudget and manage your money easily.',
                                  'سجّل مصروفاتك وحدّد ميزانيتك الشهرية\nوأدر أموالك بسهولة.',
                                ),
                                t(
                                  'See how much you have left.',
                                  'تابع المبلغ المتبقي.',
                                ),
                                t(
                                  'Explore your spending by category.',
                                  'اكتشف إنفاقك حسب الفئة.',
                                ),
                              ][i],
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < 3; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        height: 8,
                        width: i == slide ? 22 : 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: i == slide ? purple : lilac,
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                action(t('Get Started →', 'ابدأ الآن ←'), () {
                  prefs.setBool('started', true);
                  go(1);
                }),
              ]
            : [
                const SizedBox(height: 24),
                Center(
                  child: title(
                    page == 1
                        ? t('Welcome back 👋', 'مرحباً بعودتك 👋')
                        : heading,
                    25,
                  ),
                ),
                Center(
                  child: Text(
                    page == 3
                        ? t(
                            'Receive a reset link by email',
                            'استلم الرابط عبر البريد',
                          )
                        : 'Quick Pocket Expense',
                  ),
                ),
                const SizedBox(height: 12),
                if (page == 2)
                  field(
                    0,
                    t('Full name', 'الاسم الكامل'),
                    Icons.person_outline,
                  ),
                field(1, t('Email', 'البريد الإلكتروني'), Icons.mail_outline),
                if (page != 3)
                  field(2, t('Password', 'كلمة المرور'), Icons.lock_outline),
                if (page == 2)
                  field(
                    3,
                    t('Confirm password', 'تأكيد كلمة المرور'),
                    Icons.lock_outline,
                  ),
                if (page == 1)
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Checkbox(
                            value: remember,
                            onChanged: (v) => setState(() => remember = v!),
                          ),
                          Text(t('Remember me', 'تذكرني')),
                        ],
                      ),
                      TextButton(
                        onPressed: () => go(3),
                        child: Text(t('Forgot password?', 'نسيت كلمة المرور؟')),
                      ),
                    ],
                  ),
                action(heading, busy ? null : submit),
                TextButton(
                  onPressed: () => go(page == 1 ? 2 : 1),
                  child: Text(
                    page == 1
                        ? t('New here?  Sign Up', 'مستخدم جديد؟ أنشئ حساباً')
                        : login,
                  ),
                ),
              ],
      ),
    );
  }
}
