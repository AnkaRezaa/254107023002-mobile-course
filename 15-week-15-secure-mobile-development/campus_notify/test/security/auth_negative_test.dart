import 'package:campus_notify/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:campus_notify/features/auth/domain/usecases/login_usecase.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('LoginUseCase menolak email tanpa @ dan password pendek', () async {
    final useCase = LoginUseCase(AuthRepositoryImpl());

    final invalidEmail = await useCase(email: 'invalid', password: '123456');
    expect(invalidEmail.failure, isNotNull);

    final shortPassword = await useCase(email: 'a@b.com', password: '123');
    expect(shortPassword.failure, isNotNull);
  });

  test('token mock tidak memuat email atau PII', () async {
    final repository = AuthRepositoryImpl();
    final result = await repository.login(
      email: 'mahasiswa@kampus.ac.id',
      password: '123456',
    );

    expect(result.session, isNotNull);
    expect(result.session!.access, isNot(contains('mahasiswa')));
    expect(result.session!.access, isNot(contains('@')));
    expect(result.session!.refresh, isNot(contains('mahasiswa')));
  });
}
