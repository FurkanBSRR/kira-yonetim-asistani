import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/features/contracts/data/contract_repository.dart';
import 'package:rental_contract_app/features/contracts/domain/contract.dart';
import 'package:rental_contract_app/features/contracts/domain/contract_reminders.dart';

import '../../helpers/test_app.dart';

Contract mockContract(String id) =>
    Contract.fromMap(id, MockData.contracts.firstWhere((c) => c['id'] == id));

void main() {
  // contract_001: Ahmet → Mehmet, aktif, 01.03.2026 – 01.03.2027.
  // contract_002: Ayşe → Zeynep, aktif, 01.01.2026 – 31.12.2026.
  final Contract c1 = mockContract('contract_001');
  final Contract c2 = mockContract('contract_002');
  final DateTime now = DateTime(2026, 12, 3, 12, 0);

  group('Bitiş ve 15 gün kuralı', () {
    test('kalan gün, yaklaşan bitiş ve fesih bildirimi son günü', () {
      expect(daysUntilEnd(c2, now), 28);
      expect(isEndingSoon(c2, now), isTrue);
      expect(isEndingSoon(c1, now), isFalse);
      expect(
        endingSoonMessage(c2, now),
        'Sözleşme 28 gün sonra bitiyor (31.12.2026).',
      );
      expect(tenantNoticeDeadline(c2), DateTime(2026, 12, 16));
      expect(tenantNoticeRuleText(c2), contains('16.12.2026'));
      expect(tenantNoticeRuleText(c2), contains('m. 347'));
    });

    test('bitiş günü gelince süresi dolar (aktif → expired)', () {
      expect(shouldExpire(c2, DateTime(2026, 12, 30, 23, 59)), isFalse);
      expect(shouldExpire(c2, DateTime(2026, 12, 31, 0, 1)), isTrue);
      expect(shouldExpire(mockContract('contract_005'), now), isFalse);

      expect(
        () => checkCanExpire(
          c2,
          userId: MockData.landlordAyseId,
          now: DateTime(2026, 12, 31),
        ),
        returnsNormally,
      );
      expect(
        () => checkCanExpire(c2, userId: MockData.tenantZeynepId, now: now),
        throwsA(
          isA<ContractException>().having(
            (e) => e.message,
            'message',
            notExpiredYetMessage,
          ),
        ),
      );
      expect(
        () => checkCanExpire(
          c2,
          userId: MockData.tenantMehmetId,
          now: DateTime(2027, 1, 1),
        ),
        throwsA(isA<ContractException>()),
      );
    });
  });

  group('Yerel bildirim planı', () {
    test('kiracıya bitiş ve fesih bildirimi; geçmiş tarihler planlanmaz', () {
      final reminders = buildReminders(
        [c1, c2],
        userId: MockData.tenantMehmetId,
        now: now,
      );
      // Mehmet yalnızca c1'in kiracısı.
      expect(reminders.map((r) => r.at), [
        DateTime(2027, 1, 30, 10), // bitişe 30 gün kala
        DateTime(2027, 2, 9, 10), // fesih son günü (14.02) - 5 gün
      ]);
      expect(reminders.first.body, contains('14.02.2027'));
    });

    test('ev sahibine bitiş ve taahhütname hatırlatması', () {
      final reminders = buildReminders(
        [c1],
        userId: MockData.landlordAhmetId,
        now: DateTime(2026, 3, 10),
      );
      expect(reminders.map((r) => r.title), [
        'Sözleşmenin bitmesine 1 ay kaldı',
        'Tahliye taahhütnamesi gönderilebilir',
      ]);
      expect(reminders.last.at, DateTime(2026, 3, 31, 10));
    });

    test('bitişe 1 aydan az kalınca bitiş bildirimi artık planlanmaz', () {
      final reminders = buildReminders(
        [c2],
        userId: MockData.landlordAyseId,
        now: now,
      );
      expect(reminders, isEmpty);
    });

    test('bildirim kimlikleri kararlı ve farklı', () {
      expect(reminderId('c1', 'end'), reminderId('c1', 'end'));
      expect(reminderId('c1', 'end'), isNot(reminderId('c1', 'notice')));
      expect(reminderId('c1', 'end'), greaterThanOrEqualTo(0));
    });
  });

  testWidgets('ana ekran açılınca bildirimler planlanır; kiracı 15 gün '
      'kuralını görür', (tester) async {
    final FakeReminderNotifier notifier = FakeReminderNotifier();
    await pumpApp(tester, notifier: notifier);
    await signInAs(tester, 'mehmet.demir@example.com');

    expect(notifier.syncs, isNotEmpty);

    await tapVisible(tester, find.byKey(const ValueKey('contract_001')));
    await tester.scrollUntilVisible(
      find.byKey(const Key('detail_notice_rule')),
      200,
      scrollable: find
          .descendant(
            of: find.byKey(const Key('detail_list')),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(find.textContaining('m. 347'), findsOneWidget);
  });
}
