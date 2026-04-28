import 'package:flutter_test/flutter_test.dart';
import 'package:neural_friday/main.dart';

void main() {
  testWidgets('Friday app loads with correct HUD headers', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const FridayApp());

    // 1. Check for the OS Version Header
    expect(find.text('F.R.I.D.A.Y. OS v4.2'), findsOneWidget);

    // 2. Check for the Neural Header (Correcting the previous "ASSISTANT" mismatch)
    expect(find.text('NEURAL F.R.I.D.A.Y.'), findsOneWidget);

    // 3. Check for the initial system status
    expect(find.text('SYSTEM INITIALIZING...'), findsOneWidget);
  });
}
