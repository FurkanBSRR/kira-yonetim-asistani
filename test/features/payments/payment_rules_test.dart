import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:rental_contract_app/core/constants/mock_data.dart';
import 'package:rental_contract_app/core/services/receipt_encoder.dart';
import 'package:rental_contract_app/features/contracts/domain/contract.dart';
import 'package:rental_contract_app/features/payments/data/mock_payment_repository.dart';
import 'package:rental_contract_app/features/payments/data/payment_repository.dart';
import 'package:rental_contract_app/features/payments/domain/payment.dart';

import '../../helpers/mock_users.dart';

Contract mockContract(String id) =>
    Contract.fromMap(id, MockData.contracts.firstWhere((c) => c['id'] == id));

Matcher throwsPaymentMessage(Object message) => throwsA(
  isA<PaymentException>().having((e) => e.message, 'message', message),
);

final String receiptUrl = MockData.sampleTenantSignatureDataUrl;

void main() {
  // contract_001: Ahmet → Mehmet, 25.000 ₺, ödeme günü 5,
  // 01.03.2026 – 01.03.2027.
  final Contract contract = mockContract('contract_001');
  final ahmet = mockUser(MockData.landlordAhmetId);
  final mehmet = mockUser(MockData.tenantMehmetId);
  final DateTime now = DateTime(2026, 12, 3, 12, 0);

  group('Kira dönemleri', () {
    test('başlangıç–bitiş arasındaki her ayın ödeme günü bir dönemdir', () {
      final List<PaymentPeriod> periods = buildPaymentPeriods(contract);
      expect(periods.length, 12);
      expect(periods.first.monthId, '2026-03');
      expect(periods.first.dueDate, DateTime(2026, 3, 5));
      expect(periods.last.monthId, '2027-02');
      expect(periods.every((p) => p.amount == 25000), isTrue);
    });

    test('ödeme günü başlangıçtan önce kalan ay dahil edilmez', () {
      final Contract midMonth = Contract.fromMap('x', {
        ...MockData.contracts.firstWhere((c) => c['id'] == 'contract_001'),
        'startDate': DateTime(2026, 3, 15),
        'endDate': DateTime(2027, 3, 15),
      });
      final List<PaymentPeriod> periods = buildPaymentPeriods(midMonth);
      expect(periods.first.monthId, '2026-04');
      expect(periods.last.monthId, '2027-03');
      expect(periods.length, 12);
    });

    test('mock kayıtlar aylara doğru eşlenir', () {
      final repository = MockPaymentRepository(delay: Duration.zero);
      addTearDown(repository.dispose);
      return repository.watchLedger('contract_001').first.then((ledger) {
        final Map<String, PaymentPeriod> byId = {
          for (final p in buildPaymentPeriods(contract, ledger: ledger))
            p.monthId: p,
        };
        expect(byId['2026-04']!.status, PaymentStatus.paid);
        expect(byId['2026-05']!.currentReceipt!.monthIds.length, 2);
        expect(byId['2026-06']!.currentReceipt, isNull); // elden
        expect(byId['2026-07']!.receipts.length, 2); // ret + onay
        expect(byId['2026-10']!.status, PaymentStatus.short);
        expect(byId['2026-10']!.remainingAmount, 5000);
        expect(byId['2026-11']!.status, PaymentStatus.pending);
        expect(byId['2026-12']!.status, PaymentStatus.unpaid);
        // 3 Aralık: Aralık (5'i) henüz gecikmedi, eksik Ekim gecikmiş sayılır.
        expect(byId['2026-12']!.isOverdue(now), isFalse);
        expect(byId['2026-10']!.isOverdue(now), isTrue);
      });
    });

    test('peşin ödeme seçenekleri art arda ödenmemiş aylarla sınırlı', () {
      final List<PaymentPeriod> periods = buildPaymentPeriods(contract);
      expect(payableMonthCount(periods, '2026-03'), maxMonthsPerReceipt);
      expect(payableMonthCount(periods, '2027-01'), 2); // Ocak + Şubat
      expect(payableMonthCount(periods, '2030-01'), 0);
    });
  });

  group('Dekont dosyası', () {
    test('PNG, JPEG ve PDF data: adresine çevrilir ve geri çözülür', () {
      final Uint8List png = base64Decode(receiptUrl.split(',').last);
      final String url = encodeReceipt(png);
      expect(url, startsWith('data:image/png;base64,'));
      expect(decodeReceipt(url)!.type, ReceiptType.png);

      final Uint8List pdf = Uint8List.fromList([...utf8.encode('%PDF-1.4'), 1]);
      expect(encodeReceipt(pdf), startsWith('data:application/pdf;base64,'));
      final Uint8List jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0]);
      expect(encodeReceipt(jpeg), startsWith('data:image/jpeg;base64,'));
    });

    test('desteklenmeyen tür ve 700 KB üstü reddedilir', () {
      expect(
        () => encodeReceipt(Uint8List.fromList(utf8.encode('GIF89a...'))),
        throwsA(isA<ReceiptException>()),
      );
      final Uint8List big = Uint8List(maxReceiptBytes + 1)
        ..setAll(0, [0xFF, 0xD8, 0xFF]);
      expect(
        () => encodeReceipt(big),
        throwsA(
          isA<ReceiptException>().having(
            (e) => e.message,
            'message',
            receiptTooLargeMessage,
          ),
        ),
      );
    });
  });

  group('MockPaymentRepository', () {
    late MockPaymentRepository repository;

    setUp(() {
      repository = MockPaymentRepository(
        delay: Duration.zero,
        clock: () => now,
      );
    });
    tearDown(() => repository.dispose());

    Future<PaymentPeriod> period(String monthId) async {
      final ledger = await repository.watchLedger(contract.id).first;
      return buildPaymentPeriods(
        contract,
        ledger: ledger,
      ).firstWhere((p) => p.monthId == monthId);
    }

    test(
      '2 aylık peşin dekont → iki ay onay bekler → onayla → ödendi',
      () async {
        final Receipt receipt = await repository.uploadReceipt(
          contract: contract,
          tenant: mehmet,
          startMonthId: '2026-12',
          monthCount: 2,
          receiptUrl: receiptUrl,
        );
        expect(receipt.amount, 50000);
        expect(receipt.monthIds, ['2026-12', '2027-01']);
        expect((await period('2026-12')).status, PaymentStatus.pending);
        expect((await period('2027-01')).status, PaymentStatus.pending);

        await repository.confirmReceipt(
          contract: contract,
          landlord: ahmet,
          receiptId: receipt.id,
        );
        expect((await period('2026-12')).status, PaymentStatus.paid);
        expect((await period('2027-01')).record!.paidAt, now);
      },
    );

    test(
      'eksik ödeme → kiracı tam kalanı tamamlar → iki dekont da kalır',
      () async {
        final Receipt receipt = await repository.uploadReceipt(
          contract: contract,
          tenant: mehmet,
          startMonthId: '2026-12',
          monthCount: 1,
          receiptUrl: receiptUrl,
        );
        // Gelen tutar 0 veya dekont tutarı kadar olamaz.
        await expectLater(
          repository.markShort(
            contract: contract,
            landlord: ahmet,
            receiptId: receipt.id,
            receivedAmount: 25000,
          ),
          throwsA(isA<PaymentException>()),
        );
        final Receipt short = await repository.markShort(
          contract: contract,
          landlord: ahmet,
          receiptId: receipt.id,
          receivedAmount: 18000,
          note: 'Hesaba 18.000 ₺ geçti.',
        );
        expect(short.remainingAmount, 7000);
        expect((await period('2026-12')).status, PaymentStatus.short);
        expect((await period('2026-12')).remainingAmount, 7000);

        // Eksik ayın normal dekontu yüklenemez; yalnızca tamamlama.
        await expectLater(
          repository.uploadReceipt(
            contract: contract,
            tenant: mehmet,
            startMonthId: '2026-12',
            monthCount: 1,
            receiptUrl: receiptUrl,
          ),
          throwsPaymentMessage(monthsNotPayableMessage),
        );
        final Receipt topUp = await repository.uploadTopUp(
          contract: contract,
          tenant: mehmet,
          shortReceiptId: short.id,
          receiptUrl: receiptUrl,
        );
        expect(topUp.amount, 7000);
        expect(topUp.topUpOf, short.id);
        // İkinci tamamlama yüklenemez.
        await expectLater(
          repository.uploadTopUp(
            contract: contract,
            tenant: mehmet,
            shortReceiptId: short.id,
            receiptUrl: receiptUrl,
          ),
          throwsPaymentMessage(receiptNotShortMessage),
        );

        // Tamamlama reddedilirse ay yine eksik ödemeye döner.
        await repository.rejectReceipt(
          contract: contract,
          landlord: ahmet,
          receiptId: topUp.id,
          note: 'Tamamlama ödemesi hesaba geçmedi.',
        );
        expect((await period('2026-12')).status, PaymentStatus.short);
        expect((await period('2026-12')).currentReceipt!.id, short.id);

        final Receipt topUp2 = await repository.uploadTopUp(
          contract: contract,
          tenant: mehmet,
          shortReceiptId: short.id,
          receiptUrl: receiptUrl,
        );
        await repository.confirmReceipt(
          contract: contract,
          landlord: ahmet,
          receiptId: topUp2.id,
        );
        final PaymentPeriod december = await period('2026-12');
        expect(december.status, PaymentStatus.paid);
        expect(december.receipts.map((r) => r.status), [
          ReceiptStatus.short,
          ReceiptStatus.rejected,
          ReceiptStatus.confirmed,
        ]);
      },
    );

    test(
      'ret: neden zorunlu, ay ödenmemişe döner, not kiracıya görünür',
      () async {
        final Receipt receipt = await repository.uploadReceipt(
          contract: contract,
          tenant: mehmet,
          startMonthId: '2026-12',
          monthCount: 1,
          receiptUrl: receiptUrl,
        );
        await expectLater(
          repository.rejectReceipt(
            contract: contract,
            landlord: ahmet,
            receiptId: receipt.id,
            note: 'Hayır',
          ),
          throwsA(isA<PaymentException>()),
        );
        await repository.rejectReceipt(
          contract: contract,
          landlord: ahmet,
          receiptId: receipt.id,
          note: 'Hesabıma ödeme gelmedi.',
        );
        final PaymentPeriod december = await period('2026-12');
        expect(december.status, PaymentStatus.unpaid);
        expect(december.lastRejected!.note, 'Hesabıma ödeme gelmedi.');
      },
    );

    test(
      'elden ödeme yalnızca ödenmemiş ayda ve yalnızca ev sahibince',
      () async {
        await expectLater(
          repository.markPaidInCash(
            contract: contract,
            landlord: mehmet,
            monthId: '2026-12',
          ),
          throwsPaymentMessage(onlyLandlordReviewsMessage),
        );
        await expectLater(
          repository.markPaidInCash(
            contract: contract,
            landlord: ahmet,
            monthId: '2026-11', // onay bekliyor
          ),
          throwsPaymentMessage(cashOnlyUnpaidMessage),
        );
        final Payment paid = await repository.markPaidInCash(
          contract: contract,
          landlord: ahmet,
          monthId: '2026-12',
        );
        expect(paid.status, PaymentStatus.paid);
        expect(paid.receiptId, isNull);
      },
    );

    test('roller ve sınırlar', () async {
      // Ev sahibi dekont yükleyemez.
      await expectLater(
        repository.uploadReceipt(
          contract: contract,
          tenant: ahmet,
          startMonthId: '2026-12',
          monthCount: 1,
          receiptUrl: receiptUrl,
        ),
        throwsPaymentMessage(onlyTenantUploadsMessage),
      );
      // Kalan iki aydan fazlası seçilemez.
      await expectLater(
        repository.uploadReceipt(
          contract: contract,
          tenant: mehmet,
          startMonthId: '2027-01',
          monthCount: 3,
          receiptUrl: receiptUrl,
        ),
        throwsPaymentMessage(monthsNotPayableMessage),
      );
      // Kiracı kendi dekontunu onaylayamaz.
      await expectLater(
        repository.confirmReceipt(
          contract: contract,
          landlord: mehmet,
          receiptId: 'r001_11',
        ),
        throwsPaymentMessage(onlyLandlordReviewsMessage),
      );
      // Onaylanmış dekont yeniden incelenemez.
      await expectLater(
        repository.rejectReceipt(
          contract: contract,
          landlord: ahmet,
          receiptId: 'r001_09',
          note: 'Sonradan reddetmeye çalışıyorum.',
        ),
        throwsPaymentMessage(receiptNotPendingMessage),
      );
      // Taslak / imza bekleyen sözleşmede ödeme yok.
      await expectLater(
        repository.uploadReceipt(
          contract: mockContract('contract_006'),
          tenant: mehmet,
          startMonthId: '2027-01',
          monthCount: 1,
          receiptUrl: receiptUrl,
        ),
        throwsPaymentMessage(paymentsOnlyActiveMessage),
      );
    });
  });
}
