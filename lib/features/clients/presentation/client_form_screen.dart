import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/errors.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/client.dart';

/// Create ([clientId] null) or edit a client.
class ClientFormScreen extends ConsumerStatefulWidget {
  const ClientFormScreen({super.key, this.clientId});

  final String? clientId;

  @override
  ConsumerState<ClientFormScreen> createState() => _ClientFormScreenState();
}

class _ClientFormScreenState extends ConsumerState<ClientFormScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _document = TextEditingController();
  final _address = TextEditingController();
  final _notes = TextEditingController();
  bool _loaded = false;
  bool _busy = false;

  bool get _editing => widget.clientId != null;

  @override
  void initState() {
    super.initState();
    if (!_editing) {
      _loaded = true;
      return;
    }
    ref.read(clientsRepositoryProvider).findById(widget.clientId!).then((client) {
      if (!mounted || client == null) return;
      setState(() {
        _name.text = client.fullName;
        _phone.text = client.phone ?? '';
        _document.text = client.documentId ?? '';
        _address.text = client.address ?? '';
        _notes.text = client.notes ?? '';
        _loaded = true;
      });
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _phone, _document, _address, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final input = ClientInput(
      fullName: _name.text,
      phone: _phone.text,
      documentId: _document.text,
      address: _address.text,
      notes: _notes.text,
    );
    try {
      final useCases = ref.read(clientUseCasesProvider);
      if (_editing) {
        await useCases.update(widget.clientId!, input);
        if (mounted) context.pop();
      } else {
        final client = await useCases.create(input);
        if (mounted) context.pushReplacement('/clientes/${client.id}');
      }
    } on DomainException catch (e) {
      if (mounted) showMessage(context, e.message, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Editar cliente' : 'Nuevo cliente')),
      body: !_loaded
          ? const LoadingView()
          : Form(
              key: _form,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
                children: [
                  TextFormField(
                    controller: _name,
                    autofocus: !_editing,
                    textCapitalization: TextCapitalization.words,
                    maxLength: 150,
                    decoration: const InputDecoration(labelText: 'Nombre completo', counterText: '', prefixIcon: Icon(Icons.person_rounded)),
                    validator: (v) => (v ?? '').trim().isEmpty ? 'Escribe el nombre' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    maxLength: 30,
                    decoration: const InputDecoration(labelText: 'Teléfono (opcional)', counterText: '', prefixIcon: Icon(Icons.call_rounded)),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _document,
                    maxLength: 30,
                    decoration: const InputDecoration(labelText: 'Documento (opcional)', counterText: '', prefixIcon: Icon(Icons.badge_rounded)),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _address,
                    maxLength: 255,
                    decoration: const InputDecoration(labelText: 'Dirección (opcional)', counterText: '', prefixIcon: Icon(Icons.place_rounded)),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notes,
                    maxLength: 2000,
                    minLines: 2,
                    maxLines: 5,
                    decoration: const InputDecoration(labelText: 'Notas (opcional)', counterText: ''),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: _busy ? null : _save,
                    child: Text(_editing ? 'Guardar cambios' : 'Crear cliente'),
                  ),
                ],
              ),
            ),
    );
  }
}
