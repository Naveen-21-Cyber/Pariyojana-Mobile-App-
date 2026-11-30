import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../security/auth_service.dart';
import '../github/github_auth_service.dart';
import '../theme/velvet_colors.dart';
import '../home_widget/home_widget_service.dart';
import '../diagnostics/crashlytics_navigator_observer.dart';
import '../../shared_widgets/glass_snackbar.dart';
import '../../features/presentation/navigation_shell.dart';
import '../../features/idea_vault/presentation/screens/idea_vault_screen.dart';
import '../../features/project_tracker/presentation/screens/projects_screen.dart';
import '../../features/project_tracker/presentation/screens/project_detail_screen.dart';
import '../../features/research_tracker/presentation/screens/research_screen.dart';
import '../../features/research_tracker/presentation/screens/research_detail_screen.dart';
import '../../features/job_tracker/presentation/screens/jobs_screen.dart';
import '../../features/job_tracker/presentation/screens/job_detail_screen.dart';
import '../../features/settings/presentation/settings_screen.dart';
import '../../features/auth/presentation/screens/splash_screen.dart';
import '../../features/auth/presentation/screens/pin_setup_screen.dart';
import '../../features/auth/presentation/screens/pin_login_screen.dart';
import '../../features/ai_agents/presentation/screens/mitnick_chat_screen.dart';
import '../../features/command_center/presentation/screens/command_center_screen.dart';
import '../../features/idea_vault/presentation/screens/camera_capture_screen.dart';
import '../../features/auth/presentation/screens/app_launch_gateway_screen.dart';
import '../../features/auth/presentation/screens/onboarding_screen.dart';
import '../../features/search/presentation/search_screen.dart';
import '../../features/sovereign_vault/presentation/sovereign_vault_screen.dart';
import '../../features/settings/presentation/blinky_chat_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

class RiverpodRouterRefreshListenable extends ChangeNotifier {
  RiverpodRouterRefreshListenable(Ref ref) {
    ref.listen(authServiceProvider, (_, __) {
      notifyListeners();
    });
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshListenable = RiverpodRouterRefreshListenable(ref);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash',
    observers: [CrashlyticsNavigatorObserver()],
    refreshListenable: refreshListenable,
    redirect: (context, state) {
      final status = ref.read(authServiceProvider);
      final location = state.uri.toString();
      final uri = state.uri;

      // Reject malformed, oversized, or traversal deep-link URIs
      if (location.length > 2048 || location.contains('\x00') || location.contains('..')) {
        return status == AuthStatus.unlocked ? '/ideas' : '/pin_login';
      }

      // Intercept Android Home Screen Widget Quick Capture & deep-link calls:
      // Schemes: pariyojana://quickcapture, pariyojana:///quickcapture, or /quickcapture
      final isQuickCapture = (uri.scheme == 'pariyojana' && (uri.host == 'quickcapture' || uri.path.contains('quickcapture'))) ||
          uri.path == '/quickcapture' ||
          location.contains('quickcapture');

      if (isQuickCapture) {
        if (status == AuthStatus.unlocked) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            ref.read(pendingQuickCaptureProvider.notifier).state = true;
          });
          return '/ideas';
        } else if (status == AuthStatus.locked) {
          ref.read(pendingQuickCaptureProvider.notifier).state = true;
          return '/pin_login';
        } else if (status == AuthStatus.onboarding) {
          return '/gateway';
        }
      }

      // App Shortcut: pariyojana://streak
      if (uri.scheme == 'pariyojana' && (uri.host == 'streak' || uri.path.contains('streak'))) {
        if (status == AuthStatus.unlocked) {
          return '/command_center';
        } else if (status == AuthStatus.locked) {
          return '/pin_login';
        }
      }

      // App Shortcut: pariyojana://projects
      if (uri.scheme == 'pariyojana' && (uri.host == 'projects' || uri.path.contains('projects'))) {
        if (status == AuthStatus.unlocked) {
          return '/projects';
        } else if (status == AuthStatus.locked) {
          return '/pin_login';
        }
      }

      // Never redirect away from /splash — allow the cinematic 3D splash screen to initialize and navigate naturally
      if (location == '/splash') {
        return null;
      }

      if (status == AuthStatus.onboarding) {
        // Allow user to navigate between /onboarding, /gateway, /pin_setup, /pin_login
        if (location != '/onboarding' && location != '/gateway' && location != '/pin_setup' && location != '/pin_login') {
          return '/gateway';
        }
      } else if (status == AuthStatus.locked) {
        // Allow user to navigate to /pin_login, /pin_setup, /gateway, or /onboarding (replay)
        if (location != '/pin_login' && location != '/pin_setup' && location != '/gateway' && location != '/onboarding') {
          return '/pin_login';
        }
      } else if (status == AuthStatus.unlocked) {
        if (location == '/pin_login' || location == '/pin_setup' || location == '/gateway') {
          return '/ideas';
        }
      }
      return null;
    },
    errorBuilder: (context, state) {
      final uri = state.uri;
      final uriStr = uri.toString();
      if ((uri.scheme == 'pariyojana' && (uri.host == 'quickcapture' || uri.path.contains('quickcapture'))) ||
          uriStr.contains('quickcapture')) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          ref.read(pendingQuickCaptureProvider.notifier).state = true;
          context.go('/ideas');
        });
        return const Scaffold(
          backgroundColor: Color(0xFF0D0D11),
          body: Center(
            child: CircularProgressIndicator(color: VelvetColors.periwinkle),
          ),
        );
      }
      return Scaffold(
        backgroundColor: VelvetColors.background(context),
        body: Center(
          child: Text('Page not found: ${state.error}', style: const TextStyle(color: Colors.white)),
        ),
      );
    },
    routes: [
      GoRoute(
        path: '/onboarding',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/gateway',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const AppLaunchGatewayScreen(),
      ),
      GoRoute(
        path: '/splash',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/pin_setup',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PinSetupScreen(),
      ),
      GoRoute(
        path: '/pin_login',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const PinLoginScreen(),
      ),
      GoRoute(
        path: '/camera_capture',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CameraCaptureScreen(),
      ),
      GoRoute(
        path: '/oauth/callback',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final code = state.uri.queryParameters['code'];
          final stateNonce = state.uri.queryParameters['state'];
          if (code != null && code.isNotEmpty) {
            WidgetsBinding.instance.addPostFrameCallback((_) async {
              final authNotifier = ref.read(gitHubAuthServiceProvider.notifier);
              final isStateValid = authNotifier.validateOAuthState(stateNonce);
              if (!isStateValid) {
                if (context.mounted) {
                  GlassSnackBar.show(
                    context,
                    'Security Block: OAuth state mismatch or unauthorized deep-link attempt rejected.',
                    icon: Icons.shield_rounded,
                  );
                  if (Navigator.canPop(context)) {
                    Navigator.pop(context);
                  } else {
                    context.go('/settings');
                  }
                }
                return;
              }

              final success = await authNotifier.connectViaOAuthCode(code);
              if (context.mounted) {
                if (success) {
                  final auth = ref.read(gitHubAuthServiceProvider);
                  GlassSnackBar.show(context, 'Signed in as @${auth.login}!');
                } else {
                  GlassSnackBar.show(context, 'GitHub OAuth authorization failed.');
                }
                if (Navigator.canPop(context)) {
                  Navigator.pop(context);
                } else {
                  context.go('/settings');
                }
              }
            });
          }
          return Scaffold(
            backgroundColor: VelvetColors.background(context),
            body: const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: VelvetColors.periwinkle),
                  SizedBox(height: 16),
                  Text('Authenticating with GitHub...', style: TextStyle(fontWeight: FontWeight.bold)),
                ],
              ),
            ),
          );
        },
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return NavigationShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/ideas',
                builder: (context, state) => const IdeaVaultScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/projects',
                builder: (context, state) => const ProjectsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final raw = state.pathParameters['id'];
                      final id = raw != null ? int.tryParse(raw) : null;
                      if (id == null) return const ProjectsScreen();
                      return ProjectDetailScreen(projectId: id);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/research',
                builder: (context, state) => const ResearchScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final raw = state.pathParameters['id'];
                      final id = raw != null ? int.tryParse(raw) : null;
                      if (id == null) return const ResearchScreen();
                      return ResearchDetailScreen(paperId: id);
                    },
                  ),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/jobs',
                builder: (context, state) => const JobsScreen(),
                routes: [
                  GoRoute(
                    path: ':id',
                    parentNavigatorKey: _rootNavigatorKey,
                    builder: (context, state) {
                      final raw = state.pathParameters['id'];
                      final id = raw != null ? int.tryParse(raw) : null;
                      if (id == null) return const JobsScreen();
                      return JobDetailScreen(jobId: id);
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: '/settings',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) {
          final initialSection = state.uri.queryParameters['section'] ??
              state.uri.queryParameters['tab'];
          return SettingsScreen(initialSection: initialSection);
        },
      ),
      GoRoute(
        path: '/command_center',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const CommandCenterScreen(),
      ),
      GoRoute(
        path: '/mitnick',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const MitnickChatScreen(),
      ),
      GoRoute(
        path: '/blinky_chat',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const BlinkyChatScreen(),
      ),
      GoRoute(
        path: '/biometric_vault',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SovereignVaultScreen(),
      ),
      GoRoute(
        path: '/sovereign_vault',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SovereignVaultScreen(),
      ),
      GoRoute(
        path: '/search',
        parentNavigatorKey: _rootNavigatorKey,
        builder: (context, state) => const SearchScreen(),
      ),

      // Widget Quick Capture deep-link
      // Fired by widget button via: pariyojana://quickcapture
      GoRoute(
        path: '/quickcapture',
        parentNavigatorKey: _rootNavigatorKey,
        redirect: (_, __) {
          ref.read(pendingQuickCaptureProvider.notifier).state = true;
          return '/ideas';
        },
      ),
      GoRoute(
        path: '/login',
        parentNavigatorKey: _rootNavigatorKey,
        redirect: (_, __) => '/pin_login',
      ),
    ],
  );
});

