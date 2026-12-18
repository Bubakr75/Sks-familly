import 'package:flutter/material.dart';
import '../services/auth_service.dart';

Future<void> showPasswordReset(BuildContext context, String email) =>
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PasswordResetDialog(
        email: email,
        send: AuthService().requestPasswordReset,
      ),
    );

class PasswordResetDialog extends StatefulWidget {
  const PasswordResetDialog(
      {super.key, required this.email, required this.send});
  final String email;
  final Future<void> Function(String) send;

  @override
  State<PasswordResetDialog> createState() => _PasswordResetDialogState();
}

class _PasswordResetDialogState extends State<PasswordResetDialog> {
  late final _email = TextEditingController(text: widget.email.trim());
  bool _sending = false;
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_sending || _done) return;
    if (_email.text.trim().isEmpty) {
      setState(() => _error = 'Indique ton adresse e-mail.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _sending = true;
    });
    try {
      await widget.send(_email.text.trim());
      if (mounted) setState(() => _done = true);
    } on DurableAuthException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Envoi impossible. Réessaie plus tard.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        scrollable: true,
        title: Text(_done ? 'Consulte tes e-mails' : 'Mot de passe oublié ?'),
        content: _done
            ? const Text(
                'Si un compte correspond à cette adresse, tu recevras un lien. Vérifie aussi les indésirables. Choisis un mot de passe de 10 caractères minimum, puis reviens te connecter.')
            : Column(mainAxisSize: MainAxisSize.min, children: [
                const Text(
                    'Reçois un lien pour changer le mot de passe de ton compte. Le PIN et le code famille resteront inchangés.'),
                const SizedBox(height: 16),
                TextField(
                  controller: _email,
                  enabled: !_sending,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  autofillHints: const [AutofillHints.email],
                  decoration: InputDecoration(
                      labelText: 'Adresse e-mail',
                      errorText: _error,
                      errorMaxLines: 5),
                  onSubmitted: (_) => _submit(),
                ),
              ]),
        actions: [
          TextButton(
              onPressed: _sending ? null : () => Navigator.pop(context),
              child: Text(_done ? 'Fermer' : 'Annuler')),
          if (!_done)
            FilledButton(
                onPressed: _sending ? null : _submit,
                child: Text(_sending ? 'Envoi en cours…' : 'Envoyer le lien')),
        ],
      );
}
