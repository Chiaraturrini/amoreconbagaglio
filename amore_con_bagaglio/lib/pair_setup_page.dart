import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pair_sync.dart';

class PairSetupPage extends StatefulWidget {
  const PairSetupPage({super.key});

  @override
  State<PairSetupPage> createState() => _PairSetupPageState();
}

class _PairSetupPageState extends State<PairSetupPage> {
  final TextEditingController _joinCtrl = TextEditingController();
  bool _creating = false;
  bool _joining = false;
  bool _activating = false;
  String? _createdId;

  @override
  void dispose() {
    _joinCtrl.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    setState(() {
      _creating = true;
      _createdId = null;
    });
    try {
      final String id = await PairSync.instance.createPairDocumentInCloud();
      if (mounted) {
        setState(() {
          _createdId = id;
          _creating = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _creating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore: $e')),
        );
      }
    }
  }

  Future<void> _join() async {
    setState(() => _joining = true);
    try {
      await PairSync.instance.joinPairWithId(_joinCtrl.text);
      if (mounted) {
        setState(() => _joining = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _joining = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$e')),
        );
      }
    }
  }

  Future<void> _copyId() async {
    final String? id = _createdId;
    if (id == null) {
      return;
    }
    await Clipboard.setData(ClipboardData(text: id));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Codice copiato')),
      );
    }
  }

  Future<void> _continueAfterCreate() async {
    final String? id = _createdId;
    if (id == null) {
      return;
    }
    setState(() => _activating = true);
    try {
      await PairSync.instance.activatePairId(id);
      if (mounted) {
        setState(() => _activating = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _activating = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final User? u = FirebaseAuth.instance.currentUser;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: <Widget>[
            const SizedBox(height: 24),
            Text(
              'La vostra coppia',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              u?.email ?? '',
              style: TextStyle(
                color: scheme.onSurface.withValues(alpha: 0.65),
              ),
            ),
            const SizedBox(height: 28),
            Text(
              'Una persona crea un codice e lo invia all\'altra. '
              'L\'altra incolla lo stesso codice qui sotto.',
              style: TextStyle(
                color: scheme.onSurface.withValues(alpha: 0.75),
                height: 1.35,
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed:
                  _creating || _joining || _activating ? null : _create,
              child: _creating
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Crea nuovo codice coppia'),
            ),
            if (_createdId != null) ...<Widget>[
              const SizedBox(height: 16),
              SelectableText(
                _createdId!,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _copyId,
                icon: const Icon(Icons.copy, size: 18),
                label: const Text('Copia codice'),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed:
                    _creating || _joining || _activating ? null : _continueAfterCreate,
                child: _activating
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Ho condiviso il codice — continua'),
              ),
            ],
            const SizedBox(height: 36),
            Text(
              'Ho già un codice',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _joinCtrl,
              decoration: const InputDecoration(
                labelText: 'Codice coppia',
                border: OutlineInputBorder(),
              ),
              autocorrect: false,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed:
                  _creating || _joining || _activating ? null : _join,
              child: _joining
                  ? const SizedBox(
                      height: 22,
                      width: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Entra con questo codice'),
            ),
          ],
        ),
      ),
    );
  }
}
