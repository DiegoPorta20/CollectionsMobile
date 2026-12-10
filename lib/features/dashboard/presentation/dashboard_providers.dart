import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/di/providers.dart';
import '../../agenda/domain/agenda.dart';
import '../domain/dashboard.dart';

class PeriodSelection {
  const PeriodSelection(this.preset, [this.custom]);
  final PeriodPreset preset;
  final DateRange? custom;
}

class PeriodController extends Notifier<PeriodSelection> {
  @override
  PeriodSelection build() => const PeriodSelection(PeriodPreset.thisMonth);

  void select(PeriodPreset preset) => state = PeriodSelection(preset, state.custom);

  void custom(DateRange range) => state = PeriodSelection(PeriodPreset.custom, range);
}

final periodProvider = NotifierProvider<PeriodController, PeriodSelection>(PeriodController.new);

final dashboardRangeProvider = Provider<DateRange>((ref) {
  final selection = ref.watch(periodProvider);
  return rangeFor(selection.preset, ref.watch(todayProvider), custom: selection.custom);
});

/// Dashboard computed locally from the device database.
final dashboardProvider = Provider<AsyncValue<Dashboard>>((ref) {
  final range = ref.watch(dashboardRangeProvider);
  return ref.watch(portfolioProvider).whenData((p) => buildDashboard(p.views, range, p.clients.length, p.data.movements));
});

/// "Cobrar hoy": installments due today or earlier.
final dueTodayProvider = Provider<AsyncValue<List<AgendaItem>>>((ref) {
  return ref.watch(portfolioProvider).whenData((p) => buildAgenda(p.views, p.today, p.today));
});
