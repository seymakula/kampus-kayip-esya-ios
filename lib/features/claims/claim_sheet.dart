import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/providers/core_providers.dart';
import '../../app/theme/app_colors.dart';
import '../../data/api/app_exception.dart';
import '../../data/models/models.dart';
import '../../data/repositories/claim_repository.dart';
import 'claim_providers.dart';

/// "Bu benim": doğrulama sorusu, cevap ve isteğe bağlı not. Gönderilirse
/// oluşan talep döner; vazgeçilirse `null`.
Future<Claim?> showClaimSheet(BuildContext context, Item item) =>
    showModalBottomSheet<Claim>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => ClaimSheet(item: item),
    );

class ClaimSheet extends ConsumerStatefulWidget {
  const ClaimSheet({super.key, required this.item});

  final Item item;

  @override
  ConsumerState<ClaimSheet> createState() => _ClaimSheetState();
}

class _ClaimSheetState extends ConsumerState<ClaimSheet> {
  final _formKey = GlobalKey<FormState>();
  final _answer = TextEditingController();
  final _message = TextEditingController();

  bool _sending = false;
  String? _error;
  String? _answerServerError;
  String? _messageServerError;

  @override
  void dispose() {
    _answer.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = null;
      _answerServerError = null;
      _messageServerError = null;
    });
    if (!_formKey.currentState!.validate()) return;

    FocusScope.of(context).unfocus();
    setState(() => _sending = true);
    try {
      final claim = await ref
          .read(claimRepositoryProvider)
          .createClaim(
            widget.item.id,
            answer: _answer.text,
            message: _message.text,
          );
      if (mounted) Navigator.of(context).pop(claim);
    } on AppException catch (e) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        switch (e) {
          case ValidationException():
            _answerServerError = e.errorFor('verificationAnswer');
            _messageServerError = e.errorFor('message');
            if (_answerServerError == null && _messageServerError == null) {
              _error = e.message;
            }
          case ServerException(statusCode: 409):
            _error = 'Bu ilana zaten talep gönderdiniz.';
            // Detaydaki düğme talep durumuna dönsün.
            ref.invalidate(myClaimsProvider);
          case ServerException(statusCode: 404):
            _error = 'Bu ilan artık talep kabul etmiyor.';
          default:
            _error = e.message;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = context.palette;
    final question = widget.item.verificationQuestion;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Bu eşya senin mi?', style: theme.textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                widget.item.title,
                style: theme.textTheme.bodyMedium?.copyWith(color: p.muted),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 16),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: p.surface2,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 20,
                        color: p.accentText,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Doğrulama sorusu',
                              style: theme.textTheme.labelLarge,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              question ??
                                  'Eşyayı yalnızca sahibinin bilebileceği bir '
                                      'ayrıntıyla tarif et.',
                              key: const Key('claim-question'),
                              style: theme.textTheme.bodyLarge,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _answer,
                enabled: !_sending,
                maxLength: ClaimRules.answerMax,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: 'Cevabın',
                  helperText:
                      'Cevabını yalnızca ilanı açan kişi ve görevliler görür.',
                  helperMaxLines: 2,
                  errorText: _answerServerError,
                ),
                validator: (v) => ClaimRules.answer(v ?? ''),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _message,
                enabled: !_sending,
                maxLength: ClaimRules.messageMax,
                minLines: 2,
                maxLines: 4,
                decoration: InputDecoration(
                  labelText: 'Not (isteğe bağlı)',
                  hintText: 'ör. Dün öğleden sonra amfide düşürmüş olabilirim.',
                  helperText: 'Telefon ya da e-posta yazma; yazışma uygulama içinden olacak.',
                  helperMaxLines: 2,
                  errorText: _messageServerError,
                ),
                validator: (v) => ClaimRules.message(v ?? ''),
              ),
              const SizedBox(height: 12),
              if (_error case final error?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Icon(Icons.error_outline, size: 18, color: p.lostText),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(error, style: TextStyle(color: p.lostText)),
                      ),
                    ],
                  ),
                ),
              FilledButton.icon(
                onPressed: _sending ? null : _submit,
                icon: _sending
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(_sending ? 'Gönderiliyor…' : 'Talebi gönder'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
