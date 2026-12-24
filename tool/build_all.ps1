$ErrorActionPreference = "Stop"

flutter pub get
flutter analyze
flutter test

flutter build apk --release --flavor customer -t lib/main_customer.dart
flutter build apk --release --flavor restaurant -t lib/main_restaurant.dart
flutter build web --release -t lib/main_admin.dart

Write-Host ""
Write-Host "Customer APK:   build/app/outputs/flutter-apk/app-customer-release.apk"
Write-Host "Restaurant APK: build/app/outputs/flutter-apk/app-restaurant-release.apk"
Write-Host "Admin website:  build/web"
