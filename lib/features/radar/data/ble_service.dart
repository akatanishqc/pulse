import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_ble_peripheral/flutter_ble_peripheral.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../../core/constants/app_constants.dart';
import '../domain/nearby_user.dart';

part 'ble_service.g.dart';

class BleService {
  Future<void> startAdvertising(String shortUserId, String? status) async {
    var payload = (status == null || status.isEmpty)
        ? shortUserId
        : '$shortUserId|$status';
    if (payload.length > 20) {
      payload = payload.substring(0, 20);
    }

    final advertiseData = AdvertiseData(
      serviceUuid: AppConstants.pulseServiceUUID,
      manufacturerId: 1234,
      manufacturerData: Uint8List.fromList(utf8.encode(payload)),
      includeDeviceName: false,
      includePowerLevel: false,
    );

    await FlutterBlePeripheral().start(advertiseData: advertiseData);
  }

  Future<void> stopAdvertising() async {
    await FlutterBlePeripheral().stop();
  }

  Stream<List<NearbyUser>> startScanning() async* {
    await FlutterBluePlus.startScan(
      withServices: [Guid(AppConstants.pulseServiceUUID)],
      timeout: const Duration(seconds: 10),
    );

    yield* FlutterBluePlus.scanResults.map((results) {
      return results.map((result) {
        final rssi = result.rssi;
        String payload = '';

        try {
          final mfData = result.advertisementData.manufacturerData;
          if (mfData.isNotEmpty) {
            payload = utf8.decode(mfData.values.first);
          }
        } catch (_) {}

        final parts = payload.split('|');
        final shortUserId = parts.isNotEmpty && parts[0].isNotEmpty
            ? parts[0]
            : result.device.remoteId.str.substring(0, 8);
        final broadcastStatus = parts.length > 1 ? parts[1] : null;
        final proximityTier = rssi >= -50
            ? 'immediate'
            : rssi >= -70
                ? 'near'
                : 'nearby';

        return NearbyUser(
          shortUserId: shortUserId,
          rssi: rssi,
          proximityTier: proximityTier,
          broadcastStatus: broadcastStatus,
          pulseUser: null,
        );
      }).toList();
    });
  }

  Future<void> stopScanning() async {
    await FlutterBluePlus.stopScan();
  }
}

@riverpod
BleService bleService(Ref ref) {
  return BleService();
}
