import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// Form field on a soft fill, primary outline on focus, error line below.
/// With `password: true` it gets a show/hide toggle.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    required this.hint,
    this.controller,
    this.icon,
    this.helper,
    this.validator,
    this.password = false,
    this.keyboardType,
    this.textInputAction,
    this.onSubmitted,
    this.onChanged,
    this.autofillHints,
    this.enabled = true,
    this.autofocus = false,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
    this.focusNode,
    this.trailing,
    this.validateOnChange = false,
  });

  final String hint;
  final TextEditingController? controller;
  final IconData? icon;

  /// Constraint hint shown under the field until there is an error.
  final String? helper;
  final FormFieldValidator<String>? validator;
  final bool password;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final Iterable<String>? autofillHints;
  final bool enabled;
  final bool autofocus;
  final int? maxLength;
  final TextCapitalization textCapitalization;
  final FocusNode? focusNode;

  /// Widget at the end of the field (not used with [password]).
  final Widget? trailing;

  /// Re-validate on every keystroke once the user has typed.
  final bool validateOnChange;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return TextFormField(
      controller: widget.controller,
      focusNode: widget.focusNode,
      enabled: widget.enabled,
      autofocus: widget.autofocus,
      obscureText: widget.password && _hidden,
      enableSuggestions: !widget.password,
      autocorrect: !widget.password,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      onFieldSubmitted: widget.onSubmitted,
      onChanged: widget.onChanged,
      autofillHints: widget.autofillHints,
      validator: widget.validator,
      autovalidateMode: widget.validateOnChange ? AutovalidateMode.onUserInteraction : null,
      maxLength: widget.maxLength,
      maxLengthEnforcement: MaxLengthEnforcement.enforced,
      style: AppText.body.copyWith(color: c.textPrimary),
      decoration: InputDecoration(
        hintText: widget.hint,
        helperText: widget.helper,
        helperMaxLines: 2,
        errorMaxLines: 2,
        counterText: '',
        constraints: const BoxConstraints(minHeight: 52),
        prefixIcon: widget.icon == null ? null : Icon(widget.icon, size: 20),
        suffixIcon: widget.password
            ? IconButton(
                tooltip: _hidden ? 'Hiện mật khẩu' : 'Ẩn mật khẩu',
                icon: Icon(_hidden ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 20),
                onPressed: () => setState(() => _hidden = !_hidden),
              )
            : widget.trailing,
      ),
    );
  }
}

/// Pill search box with a clear button.
class AppSearchField extends StatefulWidget {
  const AppSearchField({
    super.key,
    this.hint = 'Tìm kiếm',
    this.controller,
    this.onChanged,
  });

  final String hint;
  final TextEditingController? controller;
  final ValueChanged<String>? onChanged;

  @override
  State<AppSearchField> createState() => _AppSearchFieldState();
}

class _AppSearchFieldState extends State<AppSearchField> {
  late final TextEditingController _controller = widget.controller ?? TextEditingController();

  @override
  void dispose() {
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _controller,
      builder: (context, value, _) => TextField(
        controller: _controller,
        onChanged: widget.onChanged,
        textInputAction: TextInputAction.search,
        style: AppText.body.copyWith(color: c.textPrimary),
        decoration: InputDecoration(
          hintText: widget.hint,
          isDense: true,
          constraints: const BoxConstraints(minHeight: 44),
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          prefixIcon: Icon(Icons.search_rounded, size: 20, color: c.textMuted),
          prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          suffixIcon: value.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Xóa tìm kiếm',
                  icon: Icon(Icons.close_rounded, size: 18, color: c.textSecondary),
                  onPressed: () {
                    _controller.clear();
                    widget.onChanged?.call('');
                  },
                ),
          border: const OutlineInputBorder(borderRadius: AppRadius.pillAll, borderSide: BorderSide.none),
          enabledBorder:
              const OutlineInputBorder(borderRadius: AppRadius.pillAll, borderSide: BorderSide.none),
          focusedBorder: OutlineInputBorder(
            borderRadius: AppRadius.pillAll,
            borderSide: BorderSide(color: c.primary, width: 1.5),
          ),
        ),
      ),
    );
  }
}
