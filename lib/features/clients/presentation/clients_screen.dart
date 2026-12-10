import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/di/providers.dart';
import '../../../core/sync/sync_controller.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_avatar.dart';
import '../../../core/widgets/list_row.dart';
import '../../../core/widgets/money_text.dart';
import '../../../core/widgets/motion.dart';
import '../../../core/widgets/page_header.dart';
import '../../../core/widgets/state_views.dart';
import '../../../core/widgets/status_chip.dart';
import '../../../core/widgets/sync_indicator.dart';
import '../domain/client_summary.dart';

class ClientSearch extends Notifier<String> {
  @override
  String build() => '';

  void set(String value) => state = value;
}

final clientSearchProvider = NotifierProvider<ClientSearch, String>(ClientSearch.new);

final clientListProvider = Provider<AsyncValue<List<ClientSummary>>>((ref) {
  final search = ref.watch(clientSearchProvider);
  return ref.watch(portfolioProvider).whenData((p) => buildClientList(p, search));
});

class ClientsScreen extends ConsumerWidget {
  const ClientsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final clients = ref.watch(clientListProvider);
    final search = ref.watch(clientSearchProvider);
    final total = ref.watch(portfolioProvider).value?.clients.length;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
              child: PageHeader(
                title: 'Clientes',
                subtitle: total == null ? null : '$total ${total == 1 ? 'cliente' : 'clientes'}',
                trailing: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 190), child: const SyncIndicator()),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, 12),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: 'Buscar por nombre, teléfono o documento',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                textInputAction: TextInputAction.search,
                onChanged: ref.read(clientSearchProvider.notifier).set,
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.read(syncControllerProvider.notifier).sync(),
                child: clients.when(
                  loading: () => const LoadingView(header: false),
                  error: (e, _) => ErrorView(message: '$e'),
                  data: (list) {
                    if (list.isEmpty) {
                      return ListView(children: [
                        const SizedBox(height: 48),
                        search.isEmpty
                            ? EmptyState(
                                icon: Icons.people_alt_rounded,
                                title: 'Aún no tienes clientes',
                                message: 'Agrega el primero para registrar sus préstamos y cobros.',
                                actionLabel: 'Nuevo cliente',
                                onAction: () => context.push('/clientes/nuevo'),
                              )
                            : EmptyState(
                                icon: Icons.search_off_rounded,
                                tone: ChipTone.neutral,
                                title: 'Sin resultados',
                                message: 'Ningún cliente coincide con "$search".',
                              ),
                      ]);
                    }
                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(AppSpace.page, 4, AppSpace.page, 104),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => FadeSlideIn(index: i, child: ClientTile(summary: list[i])),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ClientTile extends StatelessWidget {
  const ClientTile({super.key, required this.summary});
  final ClientSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final p = context.palette;
    return ListRow(
      card: true,
      onTap: () => context.push('/clientes/${s.client.id}'),
      leading: ClientAvatar(name: s.client.fullName),
      title: Text(s.client.fullName),
      subtitle: Text(
        s.activeLoans == 0
            ? 'Sin préstamos activos'
            : '${s.activeLoans} ${s.activeLoans == 1 ? 'préstamo activo' : 'préstamos activos'}',
      ),
      trailing: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (s.balance > 0) MoneyText(s.balance, style: figureStyle(size: 16, weight: FontWeight.w700, color: p.text)),
          if (s.overdueAmount > 0) ...[
            const SizedBox(height: 6),
            StatusChip(label: 'Vencido ${formatMoney(s.overdueAmount)}', tone: ChipTone.danger),
          ],
        ],
      ),
    );
  }
}
