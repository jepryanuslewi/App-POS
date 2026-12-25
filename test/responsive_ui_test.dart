import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geprekbrotherid/models/product_model.dart';
import 'package:geprekbrotherid/screens/checkout_sheet.dart';
import 'package:geprekbrotherid/screens/login/login_screen.dart';
import 'package:geprekbrotherid/screens/widgets/change_password_card.dart';
import 'package:geprekbrotherid/screens/widgets/profile_info_card.dart';

void main() {
  final viewports = <String, Size>{
    'Small iPhone (320x568)': const Size(320, 568),
    'iPhone (390x844)': const Size(390, 844),
    'Android (412x915)': const Size(412, 915),
    'Tablet (768x1024)': const Size(768, 1024),
    'Desktop (1440x900)': const Size(1440, 900),
  };

  Future<void> pumpAtSize(
    WidgetTester tester,
    Size size,
    Widget child,
  ) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: child,
      ),
    );
    await tester.pumpAndSettle();
  }

  for (final entry in viewports.entries) {
    testWidgets('LoginScreen renders without overflow on ${entry.key}', (
      tester,
    ) async {
      await pumpAtSize(tester, entry.value, const LoginScreen());
      expect(tester.takeException(), isNull);
    });

    testWidgets('Profile cards render without overflow on ${entry.key}', (
      tester,
    ) async {
      await pumpAtSize(
        tester,
        entry.value,
        Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                ProfileInfoCard(
                  nama: 'Kasir Geprek Brother Panjang',
                  email: 'kasir.panjang@geprekbrother.id',
                  role: 'admin',
                  pendingEmail: 'baru@geprekbrother.id',
                  onResult: (_, {isError = false}) {},
                ),
                const SizedBox(height: 14),
                PasswordSecurityCard(
                  activeEmail: 'kasir@geprekbrother.id',
                  onResult: (_, {isError = false}) {},
                ),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('CheckoutSheet renders without overflow on ${entry.key}', (
      tester,
    ) async {
      final cart = [
        CartItem(
          product: Product(
            id: 1,
            namaProduk: 'Ayam Geprek Sambal Matah Spesial Jumbo',
            harga: 25000,
          ),
          quantity: 2,
          catatan: 'Level 5, paha atas, tanpa timun',
        ),
      ];

      await pumpAtSize(
        tester,
        entry.value,
        Scaffold(
          body: CheckoutSheet(
            cart: cart,
            embedded: entry.value.width >= 1024,
            onCheckoutSuccess: () {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
    });
  }
}
