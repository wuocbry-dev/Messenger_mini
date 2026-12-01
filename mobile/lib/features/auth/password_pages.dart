import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../shared/ui/ui.dart';
import 'auth_controller.dart';
import 'auth_pages.dart';

final _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Asks for an email and requests a reset link (UI-GUIDE §4.1).
///
/// With [changingPassword] it is the "Đổi mật khẩu" flow from Settings: the
/// backend has no direct change-password API, so the signed-in user goes
/// through the same email link with their address filled in.
class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key, this.initialEmail, this.changingPassword = false});

  final String? initialEmail;
  final bool changingPassword;

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.initialEmail ?? '');
  bool _busy = false;

  /// Email the link was sent to; switches the page to its "check your inbox" state.
  String? _sentTo;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await context.read<AuthController>().requestPasswordReset(_email.text);
      if (mounted) setState(() => _sentTo = _email.text.trim());
    } catch (e) {
      if (mounted) AppSnack.error(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openReset() {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ResetPasswordPage(changingPassword: widget.changingPassword),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final title = widget.changingPassword ? 'Đổi mật khẩu' : 'Quên mật khẩu';
    final appBar = AppBar(title: Text(title), shape: const Border(), backgroundColor: c.bg);

    if (_sentTo != null) {
      return AuthFrame(
        appBar: appBar,
        footer: Center(
          child: AppButton.text(label: 'Gửi lại email', loading: _busy, onPressed: _submit),
        ),
        children: [
          const SizedBox(height: AppSpacing.xxl),
          Center(
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(color: c.primarySoft, shape: BoxShape.circle),
              child: Icon(Icons.mark_email_read_outlined, size: 32, color: c.primary),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Kiểm tra email của bạn',
            textAlign: TextAlign.center,
            style: AppText.title.copyWith(color: c.textPrimary),
          ),
          const SizedBox(height: AppSpacing.sm),
          // Neutral on purpose: the app never says whether the address has an account.
          Text(
            'Nếu $_sentTo đã đăng ký, chúng tôi vừa gửi một liên kết đặt lại mật khẩu. '
            'Liên kết có hiệu lực trong 30 phút và chỉ dùng được một lần.',
            textAlign: TextAlign.center,
            style: AppText.bodySmall.copyWith(color: c.textSecondary),
          ),
          const SizedBox(height: AppSpacing.xl),
          AppButton(label: 'Nhập mã đặt lại', icon: Icons.key_rounded, onPressed: _openReset),
        ],
      );
    }

    return AuthFrame(
      appBar: appBar,
      footer: Center(
        child: AppButton.text(label: 'Tôi đã có mã', onPressed: _busy ? null : _openReset),
      ),
      children: [
        const SizedBox(height: AppSpacing.sm),
        Text(
          widget.changingPassword
              ? 'Chúng tôi sẽ gửi liên kết đổi mật khẩu tới email của bạn. Đổi xong, bạn cần đăng nhập lại.'
              : 'Nhập email đã đăng ký. Chúng tôi sẽ gửi cho bạn một liên kết để đặt mật khẩu mới.',
          style: AppText.bodySmall.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xl),
        Form(
          key: _form,
          child: AppTextField(
            controller: _email,
            hint: 'Email',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            enabled: !_busy,
            onSubmitted: (_) => _submit(),
            validator: (v) => _emailPattern.hasMatch(v?.trim() ?? '') ? null : 'Email không hợp lệ',
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppButton(label: 'Gửi liên kết', loading: _busy, onPressed: _submit),
      ],
    );
  }
}

/// New password from the token in the reset email. The user pastes the
/// whole link or just the token.
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key, this.changingPassword = false, this.initialToken});

  final bool changingPassword;
  final String? initialToken;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  final _form = GlobalKey<FormState>();
  late final _token = TextEditingController(text: widget.initialToken ?? '');
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_token, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) {
      if (mounted) AppSnack.show(context, 'Bộ nhớ tạm đang trống.');
      return;
    }
    _token.text = text;
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    final auth = context.read<AuthController>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await auth.resetPassword(token: parseResetToken(_token.text), newPassword: _password.text);
      // Back to the first route: the login page, or (signed in) Settings,
      // which the sign-out below replaces with the login page.
      navigator.popUntil((r) => r.isFirst);
      if (widget.changingPassword) await auth.signOutLocally();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Đã đặt mật khẩu mới. Hãy đăng nhập lại.')));
    } catch (e) {
      if (mounted) {
        AppSnack.error(context, e);
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return AuthFrame(
      appBar: AppBar(title: const Text('Đặt mật khẩu mới'), shape: const Border(), backgroundColor: c.bg),
      children: [
        const SizedBox(height: AppSpacing.sm),
        Text(
          'Mở email đặt lại mật khẩu, sao chép liên kết (hoặc mã sau "token=") và dán vào ô bên dưới.',
          style: AppText.bodySmall.copyWith(color: c.textSecondary),
        ),
        const SizedBox(height: AppSpacing.xl),
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                controller: _token,
                hint: 'Liên kết hoặc mã đặt lại',
                icon: Icons.key_rounded,
                textInputAction: TextInputAction.next,
                enabled: !_busy,
                trailing: IconButton(
                  tooltip: 'Dán',
                  icon: const Icon(Icons.content_paste_rounded, size: 20),
                  onPressed: _busy ? null : _paste,
                ),
                validator: (v) {
                  final token = parseResetToken(v ?? '');
                  if (token.isEmpty) return 'Dán liên kết hoặc mã từ email';
                  if (token.length > 128) return 'Mã không hợp lệ';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _password,
                hint: 'Mật khẩu mới',
                icon: Icons.lock_outline_rounded,
                helper: 'Từ 8 đến 72 ký tự',
                password: true,
                textInputAction: TextInputAction.next,
                autofillHints: const [AutofillHints.newPassword],
                enabled: !_busy,
                validator: (v) {
                  final t = v ?? '';
                  if (t.length < 8 || t.length > 72) return 'Từ 8 đến 72 ký tự';
                  return null;
                },
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                controller: _confirm,
                hint: 'Nhập lại mật khẩu mới',
                icon: Icons.lock_outline_rounded,
                password: true,
                textInputAction: TextInputAction.done,
                enabled: !_busy,
                onSubmitted: (_) => _submit(),
                validator: (v) => v == _password.text ? null : 'Mật khẩu nhập lại không khớp',
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xl),
        AppButton(label: 'Đặt mật khẩu mới', loading: _busy, onPressed: _submit),
      ],
    );
  }
}
