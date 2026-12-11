import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/money.dart';
import '../l10n/strings.dart';

String money(BuildContext context, int fils) =>
    formatFils(fils, locale: S.of(context).lang);

String fmtDate(BuildContext context, DateTime d) =>
    DateFormat('d MMM yyyy', S.of(context).lang).format(d);

/// Amount input that validates with [parseFils].
class AmountField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final bool allowNegative;
  final bool required;
  final String? helper;
  const AmountField(
      {super.key,
      required this.controller,
      required this.label,
      this.allowNegative = false,
      this.required = true,
      this.helper});

  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.numberWithOptions(
            decimal: true, signed: allowNegative),
        decoration: InputDecoration(
            labelText: label,
            helperText: helper,
            suffixText: S.of(context).isAr ? 'د.ك' : 'KWD'),
        validator: (v) {
          if (v == null || v.trim().isEmpty) {
            return required ? context.t('required') : null;
          }
          try {
            parseFils(v, allowNegative: allowNegative);
            return null;
          } on FormatException {
            return context.t('invalidAmount');
          }
        },
      );
}

String filsToInput(int fils) => formatFilsPlain(fils).replaceAll(',', '');

class DateField extends StatelessWidget {
  final DateTime? value;
  final String label;
  final ValueChanged<DateTime?> onChanged;
  final bool clearable;
  const DateField(
      {super.key,
      required this.value,
      required this.label,
      required this.onChanged,
      this.clearable = false});

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () async {
          final d = await showDatePicker(
              context: context,
              initialDate: value ?? DateTime.now(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100));
          if (d != null) onChanged(d);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            suffixIcon: clearable && value != null
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () => onChanged(null))
                : const Icon(Icons.calendar_today_outlined),
          ),
          child: Text(value == null
              ? context.t('noDate')
              : fmtDate(context, value!)),
        ),
      );
}

Future<bool> confirm(BuildContext context, String message,
    {String? okLabel, bool danger = true}) async {
  final r = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      content: Text(message),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(c.t('cancel'))),
        FilledButton(
          style: danger
              ? FilledButton.styleFrom(
                  backgroundColor: Theme.of(c).colorScheme.error)
              : null,
          onPressed: () => Navigator.pop(c, true),
          child: Text(okLabel ?? c.t('ok')),
        ),
      ],
    ),
  );
  return r ?? false;
}

void snack(BuildContext context, String message) =>
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));

/// Runs [action]; maps StateError codes to friendly messages.
///
/// Offline, Firestore keeps a write queued and its future only completes once
/// the server confirms. After [queuedAfter] we treat the write as accepted so
/// the screen can close; it syncs when the connection returns.
Future<bool> guarded(BuildContext context, Future<void> Function() action,
    {Map<String, String> errors = const {},
    Duration queuedAfter = const Duration(seconds: 3)}) async {
  try {
    await action().timeout(queuedAfter);
    return true;
  } on TimeoutException {
    return true;
  } on StateError catch (e) {
    if (context.mounted) {
      snack(context, context.t(errors[e.message] ?? 'errGeneric'));
    }
  } catch (_) {
    if (context.mounted) snack(context, context.t('errGeneric'));
  }
  return false;
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  const EmptyState({super.key, required this.icon, required this.text});
  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 56, color: Theme.of(context).colorScheme.outline),
            const SizedBox(height: 12),
            Text(text,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyLarge),
          ]),
        ),
      );
}

class Loading extends StatelessWidget {
  const Loading({super.key});
  @override
  Widget build(BuildContext context) =>
      const Center(child: CircularProgressIndicator());
}

/// Standard form page: title, fields, save button (one save at a time).
class FormPage extends StatefulWidget {
  final String title;
  final GlobalKey<FormState> formKey;
  final List<Widget> children;
  final Future<void> Function() onSave;
  final List<Widget>? actions;
  const FormPage(
      {super.key,
      required this.title,
      required this.formKey,
      required this.children,
      required this.onSave,
      this.actions});

  @override
  State<FormPage> createState() => _FormPageState();
}

class _FormPageState extends State<FormPage> {
  bool _saving = false;

  Future<void> _save() async {
    if (_saving || !widget.formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await widget.onSave();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title), actions: widget.actions),
        body: Form(
          key: widget.formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final c in widget.children)
                Padding(padding: const EdgeInsets.only(bottom: 14), child: c),
              FilledButton(
                key: const Key('saveButton'),
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(context.t('save')),
              ),
            ],
          ),
        ),
      );
}

Future<void> openLink(String url) =>
    launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
