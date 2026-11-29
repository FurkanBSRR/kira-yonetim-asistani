import 'package:flutter_test/flutter_test.dart';
import 'package:rental_contract_app/features/auth/data/auth_repository.dart';
import 'package:rental_contract_app/features/auth/data/mock_auth_repository.dart';
import 'package:rental_contract_app/features/auth/domain/app_user.dart';

void main() {
  late MockAuthRepository repository;

  setUp(() => repository = MockAuthRepository(delay: Duration.zero));
  tearDown(() => repository.dispose());

  Future<AppUser> registerSample({
    String email = 'yeni.kullanici@example.com',
    String tcNo = '10000000146',
    String password = 'gizli123',
  }) {
    return repository.register(
      fullName: 'Yeni Kullanıcı',
      email: email,
      password: password,
      tcNo: tcNo,
      phone: '+90 530 000 00 00',
    );
  }

  test('demo hesabıyla giriş yapılır', () async {
    final user = await repository.signIn(
      email: 'AHMET.YILMAZ@example.com ',
      password: MockAuthRepository.demoPassword,
    );
    expect(user.fullName, 'Ahmet Yılmaz');
    expect(user.roles, {UserRole.landlord, UserRole.tenant});
    expect(repository.currentUser, user);
  });

  test('hatalı şifre ve bilinmeyen e-posta aynı hatayı verir', () async {
    for (final email in ['ahmet.yilmaz@example.com', 'yok@example.com']) {
      await expectLater(
        repository.signIn(email: email, password: 'yanlis-sifre'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'E-posta adresi veya şifre hatalı.',
          ),
        ),
      );
    }
    expect(repository.currentUser, isNull);
  });

  test('kayıt sonrası otomatik giriş yapılır ve yeni şifre çalışır', () async {
    final user = await registerSample();
    expect(repository.currentUser, user);

    await repository.signOut();
    expect(repository.currentUser, isNull);

    final again = await repository.signIn(
      email: 'yeni.kullanici@example.com',
      password: 'gizli123',
    );
    expect(again.id, user.id);
  });

  test('aynı e-postayla ikinci kayıt engellenir', () async {
    await expectLater(
      registerSample(email: 'ahmet.yilmaz@example.com'),
      throwsA(isA<AuthException>()),
    );
  });

  test('aynı TC kimlik no ile ikinci kayıt engellenir', () async {
    await expectLater(
      registerSample(tcNo: '12345678950'),
      throwsA(isA<AuthException>()),
    );
  });

  test('6 karakterden kısa şifre reddedilir', () async {
    await expectLater(
      registerSample(password: '12345'),
      throwsA(isA<AuthException>()),
    );
  });

  test(
    'authStateChanges önce mevcut durumu, sonra değişiklikleri yayar',
    () async {
      final expectation = expectLater(
        repository.authStateChanges().map((u) => u?.email),
        emitsInOrder([null, 'ahmet.yilmaz@example.com', null]),
      );

      await repository.signIn(
        email: 'ahmet.yilmaz@example.com',
        password: MockAuthRepository.demoPassword,
      );
      await repository.signOut();
      await expectation;
    },
  );

  test('şifre AppUser.toMap içinde yer almaz', () async {
    final user = await registerSample();
    final map = user.toMap();
    expect(map.keys, isNot(contains('password')));
    expect(map.values, isNot(contains('gizli123')));
    expect(map.keys.toSet(), {
      'fullName',
      'email',
      'tcNo',
      'phone',
      'roles',
      'createdAt',
    });
  });

  test('yeni hesap rolsüz açılır ve rol seçimi gerekir', () async {
    final user = await registerSample();
    expect(user.roles, isEmpty);
    expect(user.needsRoleSelection, isTrue);
  });

  test('roller eklenir, var olanlar korunur ve iki kez eklenmez', () async {
    await registerSample();

    final tenant = await repository.addRoles({UserRole.tenant});
    expect(tenant.roles, {UserRole.tenant});

    final both = await repository.addRoles({
      UserRole.landlord,
      UserRole.tenant,
    });
    expect(both.roles, {UserRole.landlord, UserRole.tenant});
    expect(both.hasBothRoles, isTrue);
    expect(both.toMap()['roles'], ['landlord', 'tenant']);
    expect(repository.currentUser?.roles, both.roles);
  });

  test('boş rol seçimi ve oturumsuz rol ekleme reddedilir', () async {
    await expectLater(
      repository.addRoles({UserRole.tenant}),
      throwsA(isA<AuthException>()),
    );
    await registerSample();
    await expectLater(repository.addRoles({}), throwsA(isA<AuthException>()));
  });
}
