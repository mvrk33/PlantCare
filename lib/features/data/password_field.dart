import 'package:material_ui/material_ui.dart';

class PasswordField extends StatefulWidget {
  const PasswordField({
    required this.controller,
    required this.label,
    this.onDone,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final VoidCallback? onDone;

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  var _isHidden = true;

  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.controller,
    obscureText: _isHidden,
    autocorrect: false,
    enableSuggestions: false,
    enableIMEPersonalizedLearning: false,
    decoration: InputDecoration(
      labelText: widget.label,
      suffixIcon: IconButton(
        tooltip: _isHidden ? 'Show the password' : 'Hide the password',
        icon: Icon(
          _isHidden ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        ),
        onPressed: () => setState(() => _isHidden = !_isHidden),
      ),
    ),
    onSubmitted: (_) => widget.onDone?.call(),
  );
}

/// Shows that something takes a while, and cannot be pressed meanwhile.
class BusyButton extends StatelessWidget {
  const BusyButton({
    required this.text,
    required this.busyText,
    required this.isBusy,
    required this.onPressed,
    super.key,
  });

  final String text;
  final String busyText;
  final bool isBusy;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: isBusy ? null : onPressed,
    child: isBusy
        ? Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox.square(
                dimension: 18,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              ),
              const SizedBox(width: 12),
              Flexible(child: Text(busyText)),
            ],
          )
        : Text(text),
  );
}
