// Copyright (c) 2026 khata.ai. All rights reserved.
// Proprietary and confidential. Unauthorized copying, modification,
// distribution, or reuse of this file, via any medium, is strictly prohibited.

import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../data/khata_store.dart';

Future<void> showGeminiKeyDialog(BuildContext context, KhataStore store) {
  return showDialog<void>(
    context: context,
    builder: (_) => _GeminiKeyDialog(store: store),
  );
}

class _GeminiKeyDialog extends StatefulWidget {
  const _GeminiKeyDialog({required this.store});

  final KhataStore store;

  @override
  State<_GeminiKeyDialog> createState() => _GeminiKeyDialogState();
}

class _GeminiKeyDialogState extends State<_GeminiKeyDialog> {
  late final TextEditingController _ctrl;
  bool _obscure = true;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.store.geminiApiKey);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kc = context.khata;
    final hasExisting = widget.store.hasGeminiKey;

    return AlertDialog(
      backgroundColor: kc.surface,
      title: Row(
        children: [
          Icon(Icons.auto_awesome_rounded, color: kc.primary, size: 22),
          const SizedBox(width: 8),
          const Expanded(child: Text('Gemini AI Brain')),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Optional: paste a free Gemini API key from aistudio.google.com to handle complex Hinglish, multi-turn edits, and natural splits. Stored only on this device.',
              style: TextStyle(fontSize: 12.5, height: 1.4, color: kc.inkMuted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              decoration: InputDecoration(
                labelText: 'Gemini API key',
                hintText: 'AIza...',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (hasExisting)
          TextButton(
            onPressed: () async {
              await widget.store.setGeminiApiKey('');
              if (!context.mounted) return;
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Gemini key removed — switched to Offline Parser'),
                ),
              );
            },
            child: Text('Disable', style: TextStyle(color: kc.danger)),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: kc.primary,
            foregroundColor: kc.primaryFg,
          ),
          onPressed: () async {
            final key = _ctrl.text.trim();
            await widget.store.setGeminiApiKey(key);
            if (!context.mounted) return;
            Navigator.pop(context);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  key.isEmpty
                      ? 'Using Offline Parser'
                      : 'Gemini AI enabled (gemini-2.5-flash)',
                ),
              ),
            );
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
