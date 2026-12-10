import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/errors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/contact_actions.dart';
import '../../../core/widgets/icon_bubble.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/state_views.dart';
import '../../loans/domain/loan.dart';
import '../../loans/presentation/loan_card.dart';
import '../domain/client.dart';
import '../domain/client_summary.dart';

class ClientDetailScreen extends ConsumerWidget {
  const ClientDetailScreen({super.key, required this.clientId});
  final String clientId;

  Future<void> _delete(BuildContext context, WidgetRef ref, Client client, ClientSummary summary) async {
    if (summary.balance > 0) {
      showMessage(context, 'No se puede eliminar: tiene préstamos con saldo pendiente.', error: true);
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'Eliminar cliente',
      message: 'Se eliminará a ${client.fullName}. Sus préstamos pagados seguirán contando en los reportes.',
    );
    if (!ok || !context.mounted) return;
    try {
      await ref.read(clientUseCasesProvider).delete(client.id);
      if (context.mounted) {
        context.pop();
        showMessage(context, 'Cliente eliminado');
      }
    } on DomainException catch (e) {
      if (context.mounted) showMessage(context, e.message, error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final portfolio = ref.watch(portfolioProvider);
    return portfolio.when(
      loading: () => Scaffold(appBar: AppBar(), body: const LoadingView()),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(message: '$e')),
      data: (p) {
        final client = p.client(clientId);
        if (client == null) {
          return Scaffold(appBar: AppBar(), body: const ErrorView(message: 'Este cliente ya no existe.'));
        }
        final loans = p.loansOf(clientId)
          ..sort((a, b) {
            final aPaid = a.ledger.status == LoanStatus.paid ? 1 : 0;
            final bPaid = b.ledger.status == LoanStatus.paid ? 1 : 0;
            return aPaid != bPaid ? aPaid - bPaid : b.loan.startDate.compareTo(a.loan.startDate);
          });
        final summary = summarizeClient(client, loans);
        final palette = context.palette;
        return Scaffold(
          appBar: AppBar(
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Más opciones',
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (value) {
                  if (value == 'edit') context.push('/clientes/$clientId/editar');
                  if (value == 'delete') _delete(context, ref, client, summary);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Editar')),
                  PopupMenuItem(value: 'delete', child: Text('Eliminar')),
                ],
              ),
            ],
          ),
          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'new-loan',
            onPressed: () => context.push('/prestamos/nuevo?cliente=$clientId'),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Nuevo préstamo'),
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, 104),
            children: [
              _ProfileHeader(client: client, onEdit: () => context.push('/clientes/$clientId/editar')),
              const SizedBox(height: 20),
              FadeSlideIn(
                child: Row(
                  children: [
                    Expanded(child: _Amount(label: 'Saldo total', cents: summary.balance, icon: Icons.account_balance_wallet_rounded)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _Amount(
                        label: 'Vencido',
                        cents: summary.overdueAmount,
                        icon: Icons.warning_amber_rounded,
                        color: summary.overdueAmount > 0 ? palette.danger : null,
                      ),
                    ),
                  ],
                ),
              ),
              _ContactCard(client: client),
              SectionTitle('Préstamos', count: loans.isEmpty ? null : loans.length),
              if (loans.isEmpty)
                EmptyState(
                  icon: Icons.request_quote_rounded,
                  title: 'Sin préstamos',
                  message: 'Este cliente aún no tiene préstamos.',
                  actionLabel: 'Nuevo préstamo',
                  onAction: () => context.push('/prestamos/nuevo?cliente=$clientId'),
                )
              else
                for (final (i, v) in loans.indexed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: FadeSlideIn(index: i + 1, child: LoanCard(view: v)),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _ProfileHeader extends StatelessWidget {
  const _ProfileHeader({required this.client, required this.onEdit});
  final Client client;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final phone = client.phone;
    return Column(
      children: [
        ClientAvatar(name: client.fullName, size: 76),
        const SizedBox(height: 12),
        Text(client.fullName, textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
        if (phone != null) ...[
          const SizedBox(height: 2),
          Text(phone, style: TextStyle(color: p.textSecondary, fontSize: 14, fontFeatures: tabularFigures)),
        ],
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (phone != null) ...[
              _QuickButton(icon: Icons.call_rounded, label: 'Llamar', onTap: () => launchCall(context, phone)),
              _QuickButton(
                icon: Icons.chat_rounded,
                label: 'WhatsApp',
                onTap: () => launchWhatsApp(context, phone),
                color: p.success,
                background: p.successBg,
              ),
            ],
            _QuickButton(icon: Icons.edit_rounded, label: 'Editar', onTap: onEdit, color: p.text, background: p.surfaceElevated),
          ],
        ),
      ],
    );
  }
}

/// Round action with a caption below (profile header).
class _QuickButton extends StatelessWidget {
  const _QuickButton({required this.icon, required this.label, required this.onTap, this.color, this.background});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.field),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Column(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: background ?? p.primaryContainer, shape: BoxShape.circle),
                child: Icon(icon, color: color ?? p.primary, size: 22),
              ),
              const SizedBox(height: 6),
              Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w500, color: p.text)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({required this.client});
  final Client client;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rows = <(IconData, String, String)>[
      if (client.documentId != null) (Icons.badge_rounded, 'Documento', client.documentId!),
      if (client.address != null) (Icons.place_rounded, 'Dirección', client.address!),
      if (client.notes != null) (Icons.sticky_note_2_rounded, 'Notas', client.notes!),
    ];
    if (rows.isEmpty && client.phone == null) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Callout(text: 'Sin datos de contacto. Puedes agregarlos en Editar.', tone: ChipTone.neutral),
      );
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SectionCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          children: [
            for (final (i, r) in rows.indexed) ...[
              if (i > 0) const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(r.$1, size: 20, color: p.textSecondary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(r.$2, style: TextStyle(color: p.textSecondary, fontSize: 12.5)),
                          const SizedBox(height: 2),
                          Text(r.$3, style: TextStyle(color: p.text, fontSize: 14.5)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({required this.label, required this.cents, required this.icon, this.color});
  final String label;
  final int cents;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SectionCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color ?? p.textSecondary),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(color: p.textSecondary, fontSize: 13, fontWeight: FontWeight.w500)),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: MoneyText(cents, style: figureStyle(size: 22, weight: FontWeight.w800, color: color ?? p.text)),
          ),
        ],
      ),
    );
  }
}
