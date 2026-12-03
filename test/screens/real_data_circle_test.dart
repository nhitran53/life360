import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:life360/app_services.dart';
import 'package:life360/data/account_session.dart';
import 'package:life360/data/mock_auth_repository.dart';
import 'package:life360/data/mock_friends_repository.dart';
import 'package:life360/data/mock_profile_repository.dart';
import 'package:life360/models/models.dart';
import 'package:life360/screens/auth_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Real accounts (stats in Firestore) never see the sample family, heart
/// rates, Fitbit card or sample notifications (#65).
void main() {
  late MockAuthRepository auth;
  late AccountSession session;

  setUp(() => SharedPreferences.setMockInitialValues({}));

  void testOnLinux(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      // Android would use the real Health Connect plugin.
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      tester.view.physicalSize = const Size(1170, 2900);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      try {
        await body(tester);
      } finally {
        debugDefaultTargetPlatformOverride = null;
      }
    });
  }

  Future<void> signIn(WidgetTester tester) async {
    auth = MockAuthRepository();
    session = AccountSession(
      auth: auth,
      profiles: MockProfileRepository(),
      friendsFor: (_) => MockFriendsRepository(),
      statsDb: FakeFirebaseFirestore(),
    );
    addTearDown(session.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: AccountScope(
          session: session,
          child: AuthGate(
            welcome: const Text('welcome'),
            createServices: (s) => AppServices.defaults(
              friends: s.friends,
              sharing: s.sharing,
              statsDb: s.statsDb,
              userId: s.profile?.id,
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await auth.signUpWithEmail('nhi@example.com', 'password1');
    await tester.pump();
    await session.completeOnboarding(
      displayName: 'Nhi',
      username: 'nhi',
      avatarEmoji: '🦊',
      goals: const DailyGoals(),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> tearDownApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
  }

  testOnLinux('the Circle home lists you and your friends, no sample family', (
    tester,
  ) async {
    await signIn(tester);

    expect(session.usesRealData, isTrue);
    expect(find.text('Your circle'), findsOneWidget);
    expect(find.text('You'), findsOneWidget);
    expect(find.text('Alex'), findsOneWidget);
    expect(find.text('Together today'), findsOneWidget);

    expect(find.text('Tran family'), findsNothing);
    expect(find.text('Mom'), findsNothing);
    expect(find.textContaining('bpm'), findsNothing);
    await tearDownApp(tester);
  });

  testOnLinux('Privacy hides the sample Fitbit card and circles', (
    tester,
  ) async {
    await signIn(tester);
    await tester.tap(find.text('Privacy'));
    await tester.pumpAndSettle();

    expect(find.text('What you share'), findsOneWidget);
    expect(find.text('Google Fitbit'), findsNothing);
    expect(find.text('Disconnect Fitbit'), findsNothing);
    expect(find.text('Morning walkers'), findsNothing);
    await tearDownApp(tester);
  });

  testOnLinux('Nudges say they are coming soon', (tester) async {
    await signIn(tester);
    await tester.tap(find.text('Nudges'));
    await tester.pumpAndSettle();

    expect(find.text('Nudges are coming soon'), findsOneWidget);
    await tearDownApp(tester);
  });

  testOnLinux('Notifications start empty', (tester) async {
    await signIn(tester);
    await tester.tap(find.byKey(const ValueKey('notifications-button')));
    await tester.pumpAndSettle();

    expect(find.text('Nothing here yet 👀'), findsOneWidget);
    await tearDownApp(tester);
  });
}
