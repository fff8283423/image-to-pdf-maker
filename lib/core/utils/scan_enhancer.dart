import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// 生成 PDF 时的图像处理方式。
enum ScanEnhanceMode {
  /// 增强扫描：去除阴影/光照不均、白平衡、提亮纸张并锐化文字。
  enhanced,

  /// 原图：不做额外处理。
  original,
}

extension ScanEnhanceModeInfo on ScanEnhanceMode {
  String get displayName => switch (this) {
        ScanEnhanceMode.enhanced => '增强扫描',
        ScanEnhanceMode.original => '原图',
      };

  String get description => switch (this) {
        ScanEnhanceMode.enhanced => '自动去除阴影、提亮纸张并锐化文字，接近扫描仪效果',
        ScanEnhanceMode.original => '不做处理，直接使用原始图片',
      };
}

/// 纯 Dart 的文档扫描增强算法（离线运行，无需 OpenCV）：
/// 1. 估计局部背景亮度（下采样 → 最大值滤波 → 平滑），用除法校正光照
///    不均（消除阴影、黄光、渐变，同时完成白平衡）；
/// 2. 依据全图亮度直方图确定黑场/白场，把纸张提到纯白、文字压暗，
///    保留彩色印章与灰色表格线；
/// 3. 做一次轻度反锐化掩模（unsharp mask）提升文字边缘清晰度。
class ScanEnhancer {
  ScanEnhancer._();

  /// 归一化后的纸张目标亮度。
  static const double _targetLevel = 236.0;

  /// 返回增强后的新图像（RGB 3 通道、无 EXIF）。
  static img.Image enhance(img.Image source) {
    if (source.width < 8 || source.height < 8) {
      return source.clone();
    }

    final img.Image rgb;
    if (source.format == img.Format.uint8 && source.numChannels == 3) {
      rgb = source;
    } else {
      rgb = source.convert(format: img.Format.uint8, numChannels: 3);
    }

    final w = rgb.width;
    final h = rgb.height;
    final src = rgb.toUint8List();
    final pixelBytes = w * h * 3;
    if (src.length < pixelBytes) {
      return source.clone();
    }

    // ------------------------------------------------------------------
    // 1. 局部背景亮度估计
    // ------------------------------------------------------------------
    // 把图缩小到约 180 像素长边（每格取平均），再在每个通道上取局部最大值
    // （把文字/线条"抹掉"，只留下纸张亮度），最后做平滑得到光照背景图。
    final cell = math.max(8, (math.max(w, h) / 180).ceil());
    final sw = math.max(4, math.min(w, (w / cell).round()));
    final sh = math.max(4, math.min(h, (h / cell).round()));

    final small = Float32List(sw * sh * 3);
    for (var sy = 0; sy < sh; sy++) {
      final y0 = (sy * h) ~/ sh;
      final y1 = math.max(y0 + 1, ((sy + 1) * h) ~/ sh);
      for (var sx = 0; sx < sw; sx++) {
        final x0 = (sx * w) ~/ sw;
        final x1 = math.max(x0 + 1, ((sx + 1) * w) ~/ sw);
        var r = 0;
        var g = 0;
        var b = 0;
        var count = 0;
        for (var y = y0; y < y1 && y < h; y++) {
          var idx = (y * w + x0) * 3;
          for (var x = x0; x < x1 && x < w; x++) {
            r += src[idx];
            g += src[idx + 1];
            b += src[idx + 2];
            idx += 3;
            count++;
          }
        }
        final o = (sy * sw + sx) * 3;
        if (count == 0) {
          small[o] = _targetLevel;
          small[o + 1] = _targetLevel;
          small[o + 2] = _targetLevel;
        } else {
          small[o] = r / count;
          small[o + 1] = g / count;
          small[o + 2] = b / count;
        }
      }
    }

    // 最大值滤波（半径 2），避免文字密集处把背景估低
    final dilated = Float32List(small.length);
    const radius = 2;
    for (var y = 0; y < sh; y++) {
      final ya = math.max(0, y - radius);
      final yb = math.min(sh - 1, y + radius);
      for (var x = 0; x < sw; x++) {
        final xa = math.max(0, x - radius);
        final xb = math.min(sw - 1, x + radius);
        var mr = 0.0;
        var mg = 0.0;
        var mb = 0.0;
        for (var yy = ya; yy <= yb; yy++) {
          var idx = (yy * sw + xa) * 3;
          for (var xx = xa; xx <= xb; xx++) {
            final r = small[idx];
            final g = small[idx + 1];
            final b = small[idx + 2];
            if (r > mr) mr = r;
            if (g > mg) mg = g;
            if (b > mb) mb = b;
            idx += 3;
          }
        }
        final o = (y * sw + x) * 3;
        dilated[o] = mr;
        dilated[o + 1] = mg;
        dilated[o + 2] = mb;
      }
    }

    // 可分离盒式模糊（半径 3），平滑背景图
    final bg = _boxBlur(dilated, sw, sh, 3);
    for (var i = 0; i < bg.length; i++) {
      if (bg[i] < 12.0) bg[i] = 12.0;
    }

    // ------------------------------------------------------------------
    // 2. 平场校正 + 直方图统计
    // ------------------------------------------------------------------
    final norm = Uint8List(pixelBytes);
    final histogram = Int32List(256);
    final sxScale = sw / w;
    final syScale = sh / h;

    for (var y = 0; y < h; y++) {
      final fy = (y + 0.5) * syScale - 0.5;
      var y0 = fy.floor();
      final ty = (fy - y0).clamp(0.0, 1.0).toDouble();
      if (y0 < 0) y0 = 0;
      if (y0 > sh - 1) y0 = sh - 1;
      final y1 = math.min(sh - 1, y0 + 1);
      final rowTop = y0 * sw * 3;
      final rowBottom = y1 * sw * 3;

      final outRow = y * w * 3;
      for (var x = 0; x < w; x++) {
        final fx = (x + 0.5) * sxScale - 0.5;
        var x0 = fx.floor();
        final tx = (fx - x0).clamp(0.0, 1.0).toDouble();
        if (x0 < 0) x0 = 0;
        if (x0 > sw - 1) x0 = sw - 1;
        final x1 = math.min(sw - 1, x0 + 1);
        final i00 = rowTop + x0 * 3;
        final i10 = rowTop + x1 * 3;
        final i01 = rowBottom + x0 * 3;
        final i11 = rowBottom + x1 * 3;

        final p = outRow + x * 3;

        // R
        final btr = bg[i00] + (bg[i10] - bg[i00]) * tx;
        final bbr = bg[i01] + (bg[i11] - bg[i01]) * tx;
        final bgR = math.max(12.0, btr + (bbr - btr) * ty);
        var v = (src[p] * _targetLevel / bgR).round();
        if (v > 255) v = 255;
        if (v < 0) v = 0;
        norm[p] = v;
        final r = v;

        // G
        final btg = bg[i00 + 1] + (bg[i10 + 1] - bg[i00 + 1]) * tx;
        final bbg = bg[i01 + 1] + (bg[i11 + 1] - bg[i01 + 1]) * tx;
        final bgG = math.max(12.0, btg + (bbg - btg) * ty);
        v = (src[p + 1] * _targetLevel / bgG).round();
        if (v > 255) v = 255;
        if (v < 0) v = 0;
        norm[p + 1] = v;
        final g = v;

        // B
        final btb = bg[i00 + 2] + (bg[i10 + 2] - bg[i00 + 2]) * tx;
        final bbb = bg[i01 + 2] + (bg[i11 + 2] - bg[i01 + 2]) * tx;
        final bgB = math.max(12.0, btb + (bbb - btb) * ty);
        v = (src[p + 2] * _targetLevel / bgB).round();
        if (v > 255) v = 255;
        if (v < 0) v = 0;
        norm[p + 2] = v;
        final b = v;

        // 亮度（0.3008 R + 0.5859 G + 0.1133 B）
        final lum = (77 * r + 150 * g + 29 * b) >> 8;
        histogram[lum]++;
      }
    }

    // ------------------------------------------------------------------
    // 3. 黑场/白场与色阶映射
    // ------------------------------------------------------------------
    final total = w * h;
    int percentile(double ratio) {
      final target = math.max(1, (total * ratio).round());
      var acc = 0;
      for (var i = 0; i < 256; i++) {
        acc += histogram[i];
        if (acc >= target) return i;
      }
      return 255;
    }

    var whitePoint = percentile(0.80);
    if (whitePoint < 205) whitePoint = 205;
    if (whitePoint > 245) whitePoint = 245;

    var blackPoint = percentile(0.008);
    // 画面中几乎没有深色内容时不强行拉黑，避免放大纸张噪点
    if (blackPoint > 150) blackPoint = whitePoint - 165;
    if (blackPoint < 0) blackPoint = 0;
    if (blackPoint > whitePoint - 70) blackPoint = whitePoint - 70;

    final range = (whitePoint - blackPoint).toDouble();
    const gamma = 1.06;
    final lut = Uint8List(256);
    for (var i = 0; i < 256; i++) {
      var t = (i - blackPoint) / range;
      if (t < 0.0) t = 0.0;
      if (t > 1.0) t = 1.0;
      if (t > 0.0 && t < 1.0) {
        t = math.pow(t, gamma).toDouble();
      }
      lut[i] = (t * 255.0).round();
    }
    for (var i = 0; i < pixelBytes; i++) {
      norm[i] = lut[norm[i]];
    }

    // ------------------------------------------------------------------
    // 4. 轻度反锐化（unsharp mask），提升文字边缘
    // ------------------------------------------------------------------
    final out = Uint8List(pixelBytes);
    const amount = 0.85;
    final rowStride = w * 3;
    for (var y = 0; y < h; y++) {
      final row = y * rowStride;
      final upRow = (y > 0 ? y - 1 : 0) * rowStride;
      final downRow = (y < h - 1 ? y + 1 : h - 1) * rowStride;
      for (var x = 0; x < w; x++) {
        final p = row + x * 3;
        final left = row + (x > 0 ? x - 1 : 0) * 3;
        final right = row + (x < w - 1 ? x + 1 : w - 1) * 3;
        final up = upRow + x * 3;
        final down = downRow + x * 3;
        for (var c = 0; c < 3; c++) {
          final center = norm[p + c];
          final blur =
              (center + norm[up + c] + norm[down + c] + norm[left + c] + norm[right + c]) /
                  5.0;
          final detail = center - blur;
          var value = center;
          if (detail > 4.0 || detail < -4.0) {
            value = (center + amount * detail).round();
          }
          if (value < 0) value = 0;
          if (value > 255) value = 255;
          out[p + c] = value;
        }
      }
    }

    return img.Image.fromBytes(
      width: w,
      height: h,
      bytes: out.buffer,
      numChannels: 3,
      order: img.ChannelOrder.rgb,
    );
  }

  /// 三通道可分离盒式模糊（用于小尺寸背景图，速度足够快）。
  static Float32List _boxBlur(Float32List src, int w, int h, int radius) {
    final temp = Float32List(src.length);
    final dst = Float32List(src.length);
    final span = radius * 2 + 1;

    // 横向
    for (var y = 0; y < h; y++) {
      for (var c = 0; c < 3; c++) {
        for (var x = 0; x < w; x++) {
          var sum = 0.0;
          for (var k = -radius; k <= radius; k++) {
            var xx = x + k;
            if (xx < 0) xx = 0;
            if (xx >= w) xx = w - 1;
            sum += src[(y * w + xx) * 3 + c];
          }
          temp[(y * w + x) * 3 + c] = sum / span;
        }
      }
    }

    // 纵向
    for (var y = 0; y < h; y++) {
      for (var c = 0; c < 3; c++) {
        for (var x = 0; x < w; x++) {
          var sum = 0.0;
          for (var k = -radius; k <= radius; k++) {
            var yy = y + k;
            if (yy < 0) yy = 0;
            if (yy >= h) yy = h - 1;
            sum += temp[(yy * w + x) * 3 + c];
          }
          dst[(y * w + x) * 3 + c] = sum / span;
        }
      }
    }
    return dst;
  }
}
