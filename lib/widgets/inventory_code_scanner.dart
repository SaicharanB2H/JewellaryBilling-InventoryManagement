import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

MobileScannerController createInventoryScannerController() {
  return MobileScannerController(
    cameraResolution: const Size(1280, 720),
    autoZoom: true,
  );
}

class InventoryCodeScanner extends StatelessWidget {
  const InventoryCodeScanner({
    super.key,
    required this.controller,
    required this.onSkuDetected,
    required this.frameSize,
    this.errorBuilder,
  });

  final MobileScannerController controller;
  final ValueChanged<String> onSkuDetected;
  final double frameSize;
  final Widget Function(BuildContext, MobileScannerException)? errorBuilder;

  void _handleCapture(BarcodeCapture capture) {
    final skus = capture.barcodes
        .map((barcode) => barcode.rawValue?.trim() ?? '')
        .where((value) => value.isNotEmpty)
        .toSet();
    if (skus.length == 1) {
      onSkuDetected(skus.single);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canTapToFocus =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        final side = math.min(frameSize, size.shortestSide);
        final window = Rect.fromCenter(
          center: size.center(Offset.zero),
          width: side,
          height: side,
        );

        return MobileScanner(
          controller: controller,
          scanWindow: window,
          tapToFocus: canTapToFocus,
          onDetect: _handleCapture,
          errorBuilder: errorBuilder,
          overlayBuilder: (context, constraints) => IgnorePointer(
            child: Stack(
              children: [
                Positioned.fromRect(
                  rect: window,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.white, width: 3),
                    ),
                  ),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Text(
                        canTapToFocus
                            ? 'Keep one code in the frame. Tap it to focus. If it looks blurry, move back slightly.'
                            : 'Keep one code inside the frame',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
