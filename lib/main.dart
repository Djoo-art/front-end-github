import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'theme/app_theme.dart';
import 'routes/app_router.dart';
import 'providers/language_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/dataset_provider_uml.dart';
import 'providers/model_provider_uml.dart';
import 'providers/preprocessing_provider.dart';
import 'providers/explanation_provider.dart';
import 'services/api_service.dart'; // ← added

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await TokenStorage.init(); // ← load token from disk before app starts
  runApp(const OceanXplainApp());
}

class OceanXplainApp extends StatefulWidget {
  const OceanXplainApp({super.key});

  @override
  State<OceanXplainApp> createState() => _OceanXplainAppState();
}

class _OceanXplainAppState extends State<OceanXplainApp> {
  // Created once — never rebuilt on auth changes.
  late final AuthProvider _authProvider;
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _authProvider = AuthProvider();
    _router = AppRouter.buildRouter(_authProvider);
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
        // Reuse the same AuthProvider instance that the router watches.
        ChangeNotifierProvider<AuthProvider>.value(value: _authProvider),
        // ProxyProviders update in place — never recreated on auth change.
        ChangeNotifierProxyProvider<AuthProvider, DatasetProviderUML>(
          create: (ctx) => DatasetProviderUML(
            authProvider: Provider.of<AuthProvider>(ctx, listen: false),
          ),
          update: (ctx, auth, previous) {
            if (previous != null) {
              previous.updateAuth(auth);
              return previous;
            }
            return DatasetProviderUML(authProvider: auth);
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, ModelProviderUML>(
          create: (ctx) => ModelProviderUML(
            authProvider: Provider.of<AuthProvider>(ctx, listen: false),
          ),
          update: (ctx, auth, previous) {
            if (previous != null) {
              previous.updateAuth(auth);
              return previous;
            }
            return ModelProviderUML(authProvider: auth);
          },
        ),
        ChangeNotifierProvider(create: (_) => PreprocessingProvider()),
        ChangeNotifierProvider(create: (_) => ExplanationProvider()),
      ],
      child: Consumer<LanguageProvider>(
        builder: (context, languageProvider, child) {
          return MaterialApp.router(
            title: 'OceanXplain',
            theme: AppTheme.lightTheme,
            debugShowCheckedModeBanner: false,
            locale: languageProvider.currentLocale,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en'), Locale('fr')],
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
