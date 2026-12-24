import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/endna_widgets.dart';
import 'cubit/auth_cubit.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({
    super.key,
    this.title = 'أهلًا بيك في عندنا',
    this.allowGoogle = true,
  });

  final String title;
  final bool allowGoogle;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSignUp = false;
  bool _obscurePassword = true;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: BlocConsumer<AuthCubit, AuthState>(
          listenWhen: (previous, current) =>
              current is AuthAuthenticated ||
              (current is AuthUnauthenticated && current.failure != null),
          listener: (context, state) {
            if (state is AuthAuthenticated && Navigator.of(context).canPop()) {
              Navigator.of(context).pop(true);
            }
            if (state is AuthUnauthenticated && state.failure != null) {
              ScaffoldMessenger.of(
                context,
              ).showSnackBar(SnackBar(content: Text(state.failure!.message)));
            }
          },
          builder: (context, state) {
            final loading = state is AuthLoading;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(child: EndnaLogo(size: 82)),
                        const SizedBox(height: 18),
                        Text(
                          widget.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isSignUp
                              ? 'اعمل حسابك عشان تطلب وتتابع طلباتك'
                              : 'سجل دخول عشان تكمل',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: AppColors.muted),
                        ),
                        const SizedBox(height: 24),
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (_isSignUp) ...[
                                  TextFormField(
                                    controller: _nameController,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'الاسم',
                                      prefixIcon: Icon(Icons.person_outline),
                                    ),
                                    validator: _required,
                                  ),
                                  const SizedBox(height: 13),
                                  TextFormField(
                                    controller: _phoneController,
                                    keyboardType: TextInputType.phone,
                                    textInputAction: TextInputAction.next,
                                    decoration: const InputDecoration(
                                      labelText: 'رقم الموبايل',
                                      prefixIcon: Icon(Icons.phone_outlined),
                                    ),
                                    validator: _phoneValidator,
                                  ),
                                  const SizedBox(height: 13),
                                ],
                                TextFormField(
                                  controller: _emailController,
                                  keyboardType: TextInputType.emailAddress,
                                  textInputAction: TextInputAction.next,
                                  decoration: const InputDecoration(
                                    labelText: 'الإيميل',
                                    prefixIcon: Icon(Icons.email_outlined),
                                  ),
                                  validator: _emailValidator,
                                ),
                                const SizedBox(height: 13),
                                TextFormField(
                                  controller: _passwordController,
                                  obscureText: _obscurePassword,
                                  onFieldSubmitted: (_) => _submit(),
                                  decoration: InputDecoration(
                                    labelText: 'كلمة المرور',
                                    prefixIcon: const Icon(Icons.lock_outline),
                                    suffixIcon: IconButton(
                                      onPressed: () => setState(
                                        () => _obscurePassword =
                                            !_obscurePassword,
                                      ),
                                      icon: Icon(
                                        _obscurePassword
                                            ? Icons.visibility_outlined
                                            : Icons.visibility_off_outlined,
                                      ),
                                    ),
                                  ),
                                  validator: (value) =>
                                      value == null || value.length < 8
                                      ? 'كلمة المرور لازم تكون 8 حروف على الأقل'
                                      : null,
                                ),
                                const SizedBox(height: 18),
                                FilledButton(
                                  onPressed: loading ? null : _submit,
                                  child: Text(
                                    loading
                                        ? 'جاري التحميل…'
                                        : _isSignUp
                                        ? 'إنشاء حساب'
                                        : 'تسجيل دخول',
                                  ),
                                ),
                                if (widget.allowGoogle) ...[
                                  const SizedBox(height: 12),
                                  OutlinedButton.icon(
                                    onPressed: loading ? null : _google,
                                    icon: const Icon(
                                      Icons.g_mobiledata,
                                      size: 28,
                                    ),
                                    label: const Text(
                                      'المتابعة باستخدام Google',
                                    ),
                                  ),
                                ],
                                if (!_isSignUp)
                                  TextButton(
                                    onPressed: loading ? null : _resetPassword,
                                    child: const Text('نسيت كلمة المرور؟'),
                                  ),
                                TextButton(
                                  onPressed: loading
                                      ? null
                                      : () => setState(
                                          () => _isSignUp = !_isSignUp,
                                        ),
                                  child: Text(
                                    _isSignUp
                                        ? 'عندك حساب؟ سجل دخول'
                                        : 'لسه معندكش حساب؟ اعمل حساب',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'الحقل ده مطلوب' : null;

  String? _phoneValidator(String? value) {
    final phone = value?.trim() ?? '';
    return RegExp(r'^01[0125][0-9]{8}$').hasMatch(phone)
        ? null
        : 'اكتب رقم موبايل مصري صحيح';
  }

  String? _emailValidator(String? value) {
    final email = value?.trim() ?? '';
    return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
        ? null
        : 'اكتب إيميل صحيح';
  }

  Future<void> _resetPassword() async {
    final emailError = _emailValidator(_emailController.text);
    if (emailError != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(emailError)));
      return;
    }
    final failure = await context.read<AuthCubit>().resetPassword(
      _emailController.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          failure?.message ??
              'لو الإيميل مسجل، هتوصلك رسالة لتعيين كلمة مرور جديدة.',
        ),
      ),
    );
  }

  Future<void> _google() async {
    final failure = await context.read<AuthCubit>().signInWithGoogle();
    if (!mounted) return;
    if (failure != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final cubit = context.read<AuthCubit>();
    if (_isSignUp) {
      await cubit.signUp(
        email: _emailController.text,
        password: _passwordController.text,
        fullName: _nameController.text,
        phone: _phoneController.text,
      );
    } else {
      await cubit.signIn(
        email: _emailController.text,
        password: _passwordController.text,
      );
    }
  }
}
