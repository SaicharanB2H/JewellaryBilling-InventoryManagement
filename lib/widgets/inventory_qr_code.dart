import 'package:barcode_widget/barcode_widget.dart';
import 'package:flutter/material.dart';

class InventoryQrCode extends StatelessWidget {
  const InventoryQrCode({super.key, required this.sku});

  final String sku;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ColoredBox(
          color: Colors.white,
          child: Padding(
            padding: const EdgeInsets.all(26),
            child: BarcodeWidget(
              barcode: Barcode.qrCode(),
              data: sku,
              width: 136,
              height: 136,
              drawText: false,
              color: Colors.black,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          sku,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
      ],
    );
  }
}
