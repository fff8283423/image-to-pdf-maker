import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:paperwise_pdf_maker/core/utils/scan_enhancer.dart';

void main() {
  test('增强扫描：消除渐变阴影/偏色，纸张变白、文字压暗、灰线保留', () {
    const w = 240;
    const h = 160;
    final image = img.Image(width: w, height: h, numChannels: 3);

    // 背景：从左到右由暗（110）到亮（235）的渐变，并带偏黄光线
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final t = x / (w - 1);
        final base = 110 + 125 * t;
        image.setPixelRgb(
          x,
          y,
          base.round().clamp(0, 255),
          (base * 0.96).round().clamp(0, 255),
          (base * 0.82).round().clamp(0, 255),
        );
      }
    }

    void paintRect(int x0, int y0, int x1, int y1, int v) {
      for (var y = y0; y <= y1; y++) {
        for (var x = x0; x <= x1; x++) {
          image.setPixelRgb(
            x,
            y,
            v,
            (v * 0.92).round(),
            (v * 0.85).round(),
          );
        }
      }
    }

    paintRect(20, 30, 60, 40, 70); // 左侧阴影区内的文字
    paintRect(160, 100, 215, 112, 80); // 右侧亮区内的文字
    // 浅灰色表格线：按局部纸张亮度等比压暗，模拟印刷灰线
    for (var y = 20; y <= 26; y++) {
      for (var x = 100; x <= 220; x++) {
        final base = 110 + 125 * x / (w - 1);
        final v = (base * 0.72).round();
        image.setPixelRgb(x, y, v, (v * 0.96).round(), (v * 0.82).round());
      }
    }

    final out = ScanEnhancer.enhance(image);
    expect(out.width, w);
    expect(out.height, h);

    double lum(int x, int y) {
      final p = out.getPixel(x, y);
      return 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
    }

    // 四个角及空白处的纸张应接近白色，且偏色被校正
    for (final pt in [
      [10, 10],
      [230, 15],
      [12, 145],
      [228, 148],
    ]) {
      final p = out.getPixel(pt[0], pt[1]);
      expect(p.r, greaterThan(215), reason: '纸张应提亮 at $pt');
      expect(p.g, greaterThan(210), reason: '纸张应提亮 at $pt');
      expect(p.b, greaterThan(200), reason: '纸张应提亮 at $pt');
      expect((p.r - p.b).abs(), lessThan(25), reason: '应校正偏色 at $pt');
    }

    // 暗部文字与亮部文字都被压暗
    expect(lum(40, 35), lessThan(100));
    expect(lum(185, 105), lessThan(100));

    // 浅灰表格线仍可辨认，但不被压成纯黑
    final line = lum(130, 23);
    expect(line, lessThan(235));
    expect(line, greaterThan(120));
  });

  test('增强扫描：小图/无文字空白页不出错', () {
    final blank = img.Image(width: 32, height: 24, numChannels: 3);
    img.fill(blank, color: img.ColorRgb8(205, 198, 180));
    final out = ScanEnhancer.enhance(blank);
    expect(out.width, 32);
    expect(out.height, 24);
    final p = out.getPixel(16, 12);
    expect(p.r, greaterThan(200));
  });
}
