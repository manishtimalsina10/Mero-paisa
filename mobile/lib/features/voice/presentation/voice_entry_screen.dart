import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../../../core/network/api_exception.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/empty_prerequisite_card.dart';
import '../../accounts/presentation/accounts_providers.dart';
import '../../categories/presentation/categories_providers.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../../transactions/presentation/transactions_providers.dart';
import '../domain/parsed_transaction.dart';
import 'voice_providers.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../../shared/widgets/guest_locked_view.dart';

enum _Stage { idle, listening, processing, preview }

/// Voice transaction entry: on-device speech recognition (no cloud STT
/// account/cost needed) feeds the transcript to the backend's rule-based
/// parser, and the result always lands in an editable preview -- nothing is
/// saved until the user confirms, per the "never auto-save an uncertain
/// voice interpretation" requirement. If recognition is unavailable (no mic
/// permission, no recognizer on the device), the screen drops straight into
/// the same manual-entry preview with nothing pre-filled.
class VoiceEntryScreen extends ConsumerStatefulWidget {
  const VoiceEntryScreen({super.key});

  @override
  ConsumerState<VoiceEntryScreen> createState() => _VoiceEntryScreenState();
}

class _VoiceEntryScreenState extends ConsumerState<VoiceEntryScreen> {
  final _speech = stt.SpeechToText();
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();

  _Stage _stage = _Stage.idle;
  String _transcript = '';
  bool _speechAvailable = false;
  String? _error;

  String _type = 'expense';
  String? _accountId;
  String? _categoryId;
  DateTime _date = DateTime.now();
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    // Voice entry is locked in offline guest mode, so don't ask for the mic.
    if (!ref.read(isGuestProvider)) _initSpeech();
  }

  Future<void> _initSpeech() async {
    final available = await _speech.initialize(onError: (_) {}, onStatus: (_) {});
    if (mounted) setState(() => _speechAvailable = available);
  }

  @override
  void dispose() {
    _speech.stop();
    _amountController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _startListening() async {
    if (!_speechAvailable) {
      // No recognizer available on this device -- go straight to manual entry.
      setState(() => _stage = _Stage.preview);
      return;
    }
    final isNepali = Localizations.localeOf(context).languageCode == 'ne';
    setState(() {
      _stage = _Stage.listening;
      _transcript = '';
    });
    await _speech.listen(
      localeId: isNepali ? 'ne_NP' : 'en_US',
      onResult: (result) {
        setState(() => _transcript = result.recognizedWords);
        if (result.finalResult) _finishListening();
      },
    );
  }

  Future<void> _finishListening() async {
    await _speech.stop();
    if (_transcript.trim().isEmpty) {
      setState(() => _stage = _Stage.preview);
      return;
    }
    setState(() => _stage = _Stage.processing);
    try {
      final parsed = await ref.read(voiceApiProvider).parse(_transcript);
      _applyParsedResult(parsed);
    } catch (_) {
      // Parsing failed -- the preview still opens, just empty; manual entry
      // always works regardless of what went wrong upstream.
    } finally {
      if (mounted) setState(() => _stage = _Stage.preview);
    }
  }

  void _applyParsedResult(ParsedTransaction parsed) {
    if (parsed.type == 'income' || parsed.type == 'expense') _type = parsed.type!;
    if (parsed.amount != null) _amountController.text = parsed.amount!;
    if (parsed.transactionDate != null) _date = DateTime.parse(parsed.transactionDate!);
    _descriptionController.text = parsed.rawText;

    final categories = ref.read(categoriesByKindProvider(_type)).valueOrNull;
    if (categories != null && parsed.categorySuggestion != null) {
      final match = categories.where(
        (c) => c.name.toLowerCase() == parsed.categorySuggestion!.toLowerCase(),
      );
      if (match.isNotEmpty) _categoryId = match.first.id;
    }
  }

  Future<void> _stopListeningManually() async {
    await _speech.stop();
    await _finishListening();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    if (!_formKey.currentState!.validate() || _accountId == null || _categoryId == null) {
      setState(() => _error = _accountId == null || _categoryId == null ? l10n.errorSelectAccountAndCategory : null);
      return;
    }
    setState(() {
      _isSubmitting = true;
      _error = null;
    });
    try {
      await ref.read(transactionsApiProvider).create(
            type: _type,
            amount: _amountController.text.trim(),
            accountId: _accountId!,
            categoryId: _categoryId!,
            description: _descriptionController.text.trim(),
            transactionDate: _date,
          );
      ref.invalidate(accountsListProvider);
      ref.invalidate(dashboardProvider);
      ref.read(transactionsListProvider.notifier).refresh();
      if (mounted) Navigator.of(context).pop();
    } on DioException catch (e) {
      setState(() => _error = ApiException.fromDioException(e).toString());
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Server-only feature: in offline guest mode show the sign-in prompt
    // instead, before any network-backed provider is watched.
    if (ref.watch(isGuestProvider)) return GuestLockedScaffold(title: AppLocalizations.of(context).voiceTransaction);
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.voiceTransaction)),
      body: switch (_stage) {
        _Stage.idle => _IdlePane(onStart: _startListening),
        _Stage.listening => _ListeningPane(transcript: _transcript, onStop: _stopListeningManually),
        _Stage.processing => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(l10n.understandingWhatYouSaid),
          ])),
        _Stage.preview => _buildPreviewForm(context, l10n),
      },
    );
  }

  Widget _buildPreviewForm(BuildContext context, AppLocalizations l10n) {
    final accountsAsync = ref.watch(accountsListProvider);
    final categoriesAsync = ref.watch(categoriesByKindProvider(_type));

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_transcript.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Text(
                  l10n.heardYouSay(_transcript),
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
                ),
              ),
            Text(l10n.reviewBeforeSaving, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            SegmentedButton<String>(
              segments: [
                ButtonSegment(value: 'expense', label: Text(l10n.expense)),
                ButtonSegment(value: 'income', label: Text(l10n.income)),
              ],
              selected: {_type},
              onSelectionChanged: (s) => setState(() {
                _type = s.first;
                _categoryId = null;
              }),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: l10n.amountNpr, prefixText: 'रु. '),
              validator: (v) {
                final parsed = double.tryParse(v ?? '');
                if (parsed == null || parsed <= 0) return l10n.errorEnterValidAmount;
                return null;
              },
            ),
            const SizedBox(height: 12),
            accountsAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(l10n.couldNotLoadAccounts(e.toString())),
              data: (accounts) {
                if (accounts.isEmpty) {
                  return EmptyPrerequisiteCard(
                    message: l10n.noAccountsYet,
                    actionLabel: l10n.addAccount,
                    onTap: () => context.push('/accounts'),
                  );
                }
                return DropdownButtonFormField<String>(
                  initialValue: _accountId,
                  decoration: InputDecoration(labelText: l10n.account),
                  items: accounts.map((a) => DropdownMenuItem(value: a.id, child: Text(a.name))).toList(),
                  onChanged: (value) => setState(() => _accountId = value),
                );
              },
            ),
            const SizedBox(height: 12),
            categoriesAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (e, _) => Text(l10n.couldNotLoadCategories(e.toString())),
              data: (categories) {
                if (categories.isEmpty) {
                  return EmptyPrerequisiteCard(
                    message: l10n.noCategoriesYet,
                    actionLabel: l10n.newCategory,
                    onTap: () => context.push('/categories'),
                  );
                }
                return DropdownButtonFormField<String>(
                  initialValue: categories.any((c) => c.id == _categoryId) ? _categoryId : null,
                  decoration: InputDecoration(labelText: l10n.category),
                  items: categories.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))).toList(),
                  onChanged: (value) => setState(() => _categoryId = value),
                );
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _descriptionController,
              decoration: InputDecoration(labelText: l10n.descriptionOptional),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _isSubmitting ? null : _save,
              child: _isSubmitting
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(l10n.save),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _isSubmitting ? null : () => setState(() => _stage = _Stage.idle),
              child: Text(l10n.tryAgain),
            ),
          ],
        ),
      ),
    );
  }
}

class _IdlePane extends StatelessWidget {
  final VoidCallback onStart;
  const _IdlePane({required this.onStart});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.mic_none, size: 72, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text(l10n.voicePrompt, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            const SizedBox(height: 24),
            FilledButton.icon(onPressed: onStart, icon: const Icon(Icons.mic), label: Text(l10n.startSpeaking)),
          ],
        ),
      ),
    );
  }
}

class _ListeningPane extends StatelessWidget {
  final String transcript;
  final VoidCallback onStop;
  const _ListeningPane({required this.transcript, required this.onStop});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.mic, size: 72, color: Theme.of(context).colorScheme.error),
            const SizedBox(height: 16),
            Text(l10n.listening, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            Text(
              transcript.isEmpty ? '...' : transcript,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(onPressed: onStop, icon: const Icon(Icons.stop), label: Text(l10n.stop)),
          ],
        ),
      ),
    );
  }
}
