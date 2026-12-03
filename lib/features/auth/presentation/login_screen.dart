import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_config.dart';
import '../../../core/constants/mock_data.dart';
import '../../../core/constants/presentation_accounts.dart';
import '../../../core/utils/validators.dart';
import '../data/mock_auth_repository.dart';
import '../domain/app_user.dart';
import '../providers/auth_providers.dart';
import 'register_screen.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  bool _obscurePassword = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    await ref
        .read(authControllerProvider.notifier)
        .signIn(
          email: _emailController.text.trim(),
          password: _passwordController.text,
        );
  }

  void _fillDemoAccount(String email) =>
      _fillAccount(email, MockAuthRepository.demoPassword);

  void _fillAccount(String email, String password) {
    setState(() {
      _emailController.text = email;
      _passwordController.text = password;
    });
  }

  void _openRegister() {
    Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const RegisterScreen()));
  }

  @override
  Widget build(BuildContext context) {
    // Hata mesajını yalnızca bu ekran en üstteyken göster; kayıt ekranı
    // açıksa hatayı o ekran gösterir.
    ref.listen<AsyncValue<void>>(authControllerProvider, (previous, next) {
      final bool isCurrent = ModalRoute.of(context)?.isCurrent ?? true;
      if (!isCurrent || next.isLoading || !next.hasError) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(authErrorMessage(next.error))));
    });

    final bool isLoading = ref.watch(authControllerProvider).isLoading;
    // Demo hesaplar yalnızca mock modda var; Firebase'de bu hesaplar yok.
    final bool showDemoAccounts = ref.watch(appUseMockProvider);
    // Gerçek Firebase'de sunum için hazırlanmış hesaplar.
    final bool showPresentationAccounts =
        !showDemoAccounts && ref.watch(showPresentationAccountsProvider);
    final ThemeData theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.home_work_outlined,
                      size: 72,
                      color: theme.colorScheme.secondary,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Kira Asistanı',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Hesabınıza giriş yapın',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 32),
                    TextFormField(
                      key: const Key('login_email'),
                      controller: _emailController,
                      enabled: !isLoading,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'E-posta',
                        prefixIcon: Icon(Icons.email_outlined),
                      ),
                      validator: Validators.email,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('login_password'),
                      controller: _passwordController,
                      enabled: !isLoading,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _submit(),
                      decoration: InputDecoration(
                        labelText: 'Şifre',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: _obscurePassword
                              ? 'Şifreyi göster'
                              : 'Şifreyi gizle',
                          icon: Icon(
                            _obscurePassword
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () => setState(
                            () => _obscurePassword = !_obscurePassword,
                          ),
                        ),
                      ),
                      validator: Validators.password,
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const Key('login_submit'),
                      onPressed: isLoading ? null : _submit,
                      child: isLoading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Giriş Yap'),
                    ),
                    const SizedBox(height: 12),
                    // Dar ekranda/büyük yazı boyutunda taşmaması için Wrap.
                    Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        const Text('Hesabınız yok mu?'),
                        TextButton(
                          key: const Key('login_register_link'),
                          onPressed: isLoading ? null : _openRegister,
                          child: const Text('Kayıt Ol'),
                        ),
                      ],
                    ),
                    if (showDemoAccounts) ...[
                      const SizedBox(height: 24),
                      _DemoAccountsCard(
                        onSelected: isLoading ? null : _fillDemoAccount,
                      ),
                    ],
                    if (showPresentationAccounts) ...[
                      const SizedBox(height: 24),
                      _PresentationAccountsCard(
                        onSelected: isLoading
                            ? null
                            : (email) => _fillAccount(
                                email,
                                PresentationAccounts.password,
                              ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Yalnızca mock (demo) modda görünen, örnek hesapları tek dokunuşla
/// dolduran kart. Hesaplar [MockData.users] listesinden gelir.
class _DemoAccountsCard extends StatelessWidget {
  const _DemoAccountsCard({required this.onSelected});

  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    return Card(
      key: const Key('login_demo_accounts'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Demo hesaplar', style: theme.textTheme.titleSmall),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Bir hesaba dokunun, bilgiler doldurulsun. '
                'Şifre: ${MockAuthRepository.demoPassword}',
                style: theme.textTheme.bodySmall,
              ),
            ),
            for (final Map<String, dynamic> map in MockData.users)
              _DemoAccountTile(
                user: AppUser.fromMap(map['id'] as String, map),
                onSelected: onSelected,
              ),
          ],
        ),
      ),
    );
  }
}

class _DemoAccountTile extends StatelessWidget {
  const _DemoAccountTile({required this.user, required this.onSelected});

  final AppUser user;
  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) {
    final String roles = user.sortedRoles.map((role) => role.label).join(' + ');
    return ListTile(
      key: Key('login_demo_${user.email}'),
      dense: true,
      leading: Icon(
        user.hasBothRoles
            ? Icons.swap_horiz
            : user.isLandlord
            ? Icons.home_work_outlined
            : Icons.person_outline,
      ),
      title: Text(user.fullName),
      subtitle: Text('$roles • ${user.email}'),
      onTap: onSelected == null ? null : () => onSelected!(user.email),
    );
  }
}

/// Gerçek Firebase modunda sunum hesaplarını tek dokunuşla dolduran kart
/// (bkz. `docs/demo_senaryosu.md`).
class _PresentationAccountsCard extends StatelessWidget {
  const _PresentationAccountsCard({required this.onSelected});

  final ValueChanged<String>? onSelected;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Card(
      key: const Key('login_presentation_accounts'),
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Text('Sunum hesapları', style: theme.textTheme.titleSmall),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Bir hesaba dokunun, bilgiler doldurulsun; ardından '
                '"Giriş Yap"a basın.',
                style: theme.textTheme.bodySmall,
              ),
            ),
            for (final PresentationAccount account in PresentationAccounts.all)
              ListTile(
                key: Key('login_presentation_${account.email}'),
                dense: true,
                leading: Icon(
                  account.isLandlord
                      ? Icons.home_work_outlined
                      : Icons.person_outline,
                ),
                title: Text(account.fullName),
                subtitle: Text('${account.roleLabel} • ${account.email}'),
                onTap: onSelected == null
                    ? null
                    : () => onSelected!(account.email),
              ),
          ],
        ),
      ),
    );
  }
}
