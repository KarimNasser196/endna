import 'package:endna/features/addresses/domain/entities/customer_address.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('display address includes area address and landmark', () {
    const address = CustomerAddress(
      label: 'البيت',
      recipientName: 'عميل',
      phone: '01012345678',
      areaName: 'إنشاص الرمل',
      address: 'شارع المدرسة',
      landmark: 'قدام الجامع',
    );

    expect(address.displayAddress, 'إنشاص الرمل، شارع المدرسة، قدام الجامع');
  });
}
