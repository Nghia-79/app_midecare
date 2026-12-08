// Chức năng: Unit test kiểm tra hàm formatScaledQuantity và parseToScaledQuantity (Checklist Mục 7.2)

import 'package:flutter_test/flutter_test.dart';
import 'package:app_nhac_uong_thuoc/core/utils/quantity_formatter.dart';

void main() {
  group('formatScaledQuantity', () {
    test('đổi đúng các case chuẩn theo đặc tả', () {
      expect(formatScaledQuantity(2, 1), '2');
      expect(formatScaledQuantity(0, 1), '0');
      expect(formatScaledQuantity(250, 100), '2.5');
      expect(formatScaledQuantity(9750, 100), '97.5');
      expect(formatScaledQuantity(100, 100), '1');
      expect(formatScaledQuantity(125, 100), '1.25');
      expect(formatScaledQuantity(5, 100), '0.05');
    });

    test('ném ArgumentError khi số âm hoặc scale sai', () {
      expect(() => formatScaledQuantity(-1, 1), throwsArgumentError);
      expect(() => formatScaledQuantity(10, 10), throwsArgumentError);
    });
  });

  group('parseToScaledQuantity', () {
    test('parse đúng thuốc viên (scale = 1)', () {
      expect(parseToScaledQuantity('2', 1), 2);
      expect(parseToScaledQuantity('0', 1), 0);
      expect(parseToScaledQuantity('2.5', 1), isNull); // Không nhận số lẻ
      expect(parseToScaledQuantity('-1', 1), isNull); // Không nhận số âm
    });

    test('parse đúng thuốc nước (scale = 100)', () {
      expect(parseToScaledQuantity('2.5', 100), 250);
      expect(parseToScaledQuantity('2,5', 100), 250); // Nhận cả dấu phẩy
      expect(parseToScaledQuantity('97.5', 100), 9750);
      expect(parseToScaledQuantity('1.25', 100), 125);
      expect(parseToScaledQuantity('1.234', 100), isNull); // Quá 2 số thập phân
    });
  });
}
