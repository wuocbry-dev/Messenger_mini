import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../shared/ui/ui.dart';
import 'auth_controller.dart';
import 'password_pages.dart';

/// Shared frame for the sign-in screens (UI-GUIDE §4.1): a centered column
/// at most 420 wide that scrolls when the keyboard opens, with an optional
/// footer pinned to the bottom when there is room.
///
/// The column is at least as tall as the screen and grows with its content
/// (error lines included), so it never overflows.
class AuthFrame extends StatelessWidget {
  const AuthFrame({super.key, required this.children, this.footer, this.appBar});

  final List<Widget> children;
  final Widget? footer;
  final PreferredSizeWidget? appBar;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: appBar,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            // Center a column at most 420 wide without loosening the height
            // constraint, so the footer can sit at the bottom.
            final side = math.max(AppSpacing.xl, (box.maxWidth - AppSpacing.formMaxWidth) / 2 + AppSpacing.xl);
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.symmetric(horizontal: side),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
                    if (footer != null)
                      Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.xl, bottom: AppSpacing.sm),
                        child: footer,
                      )
                    else
                      const SizedBox(height: AppSpacing.xl),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _user = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await context.read<AuthController>().login(_user.text, _pass.text);
    } catch (e) {
      if (mounted) AppSnack.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final height = MediaQuery.sizeOf(context).height;
    return AuthFrame(
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              'Chưa có tài khoản?',
              style: AppText.bodySmall.copyWith(color: c.textSecondary),
            ),
          ),
          AppButton.text(
            label: 'Đăng ký',
            onPressed: _busy
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RegisterPage())),
          ),
        ],
      ),
      children: [
        SizedBox(height: (height * 0.12).clamp(AppSpacing.xl, 96)),
        const Center(child: AppLogo()),
        const SizedBox(height: AppSpacing.lg),
        Text(
          'Messenger Mini',
          textAlign: TextAlign.center,
          style: AppText.display.copyWith(color: c.textPrimary),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          'Trò chuyện với bạn bè ngay',
          textAlign: TextAlign.center,
          style: AppText.bodySmall.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xxl),
        AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  controller: _user,
                  hint: 'Tên đăng nhập hoặc email',
                  icon: Icons.person_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username],
                  enabled: !_busy,
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Nhập tên đăng nhập hoặc email' : null,
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _pass,
                  hint: 'Mật khẩu',
                  icon: Icons.lock_outline_rounded,
                  password: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  enabled: !_busy,
                  onSubmitted: (_) => _submit(),
                  validator: (v) => (v == null || v.isEmpty) ? 'Nhập mật khẩu' : null,
                ),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: AppButton.text(
            label: 'Quên mật khẩu?',
            onPressed: _busy
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => ForgotPasswordPage(
                        initialEmail: _user.text.contains('@') ? _user.text.trim() : null,
                      ),
                    )),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AppButton(label: 'Đăng nhập', loading: _busy, onPressed: _submit),
      ],
    );
  }
}

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _name = TextEditingController();
  final _pass = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_username, _email, _name, _pass]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await context.read<AuthController>().register(
            username: _username.text,
            email: _email.text,
            displayName: _name.text,
            password: _pass.text,
          );
      // The auth gate swaps to the home screen; drop this route too.
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) AppSnack.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AuthFrame(
      appBar: AppBar(
        title: const Text('Tạo tài khoản'),
        shape: const Border(),
        backgroundColor: c.bg,
      ),
      children: [
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Điền vài thông tin để bắt đầu trò chuyện.',
          style: AppText.bodySmall.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xl),
        AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppTextField(
                  controller: _name,
                  hint: 'Tên hiển thị',
                  icon: Icons.badge_outlined,
                  helper: 'Tên mọi người nhìn thấy, tối đa 100 ký tự',
                  textInputAction: TextInputAction.next,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  enabled: !_busy,
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.isEmpty) return 'Nhập tên hiển thị';
                    if (t.length > 100) return 'Tối đa 100 ký tự';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _username,
                  hint: 'Tên đăng nhập',
                  icon: Icons.alternate_email_rounded,
                  helper: 'Từ 3 đến 50 ký tự',
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newUsername],
                  enabled: !_busy,
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.length < 3 || t.length > 50) return 'Từ 3 đến 50 ký tự';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _email,
                  hint: 'Email',
                  icon: Icons.mail_outline_rounded,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.email],
                  enabled: !_busy,
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(t)) return 'Email không hợp lệ';
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.md),
                AppTextField(
                  controller: _pass,
                  hint: 'Mật khẩu',
                  icon: Icons.lock_outline_rounded,
                  helper: 'Từ 8 đến 72 ký tự',
                  password: true,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.newPassword],
                  enabled: !_busy,
                  onSubmitted: (_) => _submit(),
                  validator: (v) {
                    final t = v ?? '';
                    if (t.length < 8 || t.length > 72) return 'Từ 8 đến 72 ký tự';
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppButton(label: 'Đăng ký', loading: _busy, onPressed: _submit),
      ],
    );
  }
}
