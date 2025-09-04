import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';
import 'package:permission_handler/permission_handler.dart';

void main() {
  runApp(const MaterialApp(home: BLEApp()));
}

class BLEApp extends StatefulWidget {
  const BLEApp({Key? key}) : super(key: key);

  @override
  State<BLEApp> createState() => _BLEAppState();
}

class _BLEAppState extends State<BLEApp> {
  BluetoothDevice? _connectedDevice;
  BluetoothCharacteristic? _characteristic;
  final TextEditingController _inputController = TextEditingController();
  List<ScanResult> _scanResults = [];

  bool _isSending = false;
  String _currentCommand = "";

  @override
  void initState() {
    super.initState();
    requestPermissions();
  }

  Future<void> requestPermissions() async {
    await [
      Permission.bluetooth,
      Permission.bluetoothConnect,
      Permission.bluetoothScan,
      Permission.location,
    ].request();
  }

  void startScan() {
    _scanResults.clear();
    FlutterBluePlus.startScan(timeout: const Duration(seconds: 4));
    FlutterBluePlus.scanResults.listen((results) {
      setState(() {
        _scanResults = results;
      });
    });
  }

  void connectToDevice(BluetoothDevice device) async {
    await device.connect();
    setState(() => _connectedDevice = device);
    discoverServices(device);
  }

  void discoverServices(BluetoothDevice device) async {
    List<BluetoothService> services = await device.discoverServices();
    for (BluetoothService service in services) {
      for (BluetoothCharacteristic c in service.characteristics) {
        print('Found characteristic: ${c.uuid}');
        if (c.properties.write) {
          setState(() => _characteristic = c);
        }
      }
    }
  }

  Future<void> sendData(String data) async {
    if (_characteristic != null) {
      try {
        await _characteristic!.write(data.codeUnits, withoutResponse: false);
        print("Sent: $data");
      } catch (e) {
        print("Error sending data: $e");
      }
    }
  }

  void handleButtonPress(String command) {
    _isSending = true;
    _currentCommand = command;
    continuouslySendCommand();
  }

  void handleButtonRelease() {
    _isSending = false;
    sendData("S");
  }

  void continuouslySendCommand() async {
    while (_isSending) {
      await sendData(_currentCommand);
      // await Future.delayed(const Duration(milliseconds: 10));
    }
  }

  Widget joystickButton({required IconData icon, required String command}) {
    return Listener(
      onPointerDown: (_) => handleButtonPress(command),
      onPointerUp: (_) => handleButtonRelease(),
      onPointerCancel: (_) => handleButtonRelease(),
      child: Container(
        width: 60,
        height: 60,
        margin: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.blue.shade400,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 32, color: Colors.white),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("HM-10 BLE Controller")),
      body: Column(
        children: [
          ElevatedButton(
            onPressed: startScan,
            child: const Text("Scan for BLE Devices"),
          ),
          Expanded(
            child: ListView(
              children: _scanResults.map((r) {
                return ListTile(
                  title: Text(r.device.name.isNotEmpty
                      ? r.device.name
                      : r.device.id.toString()),
                  subtitle: Text(r.device.id.toString()),
                  onTap: () => connectToDevice(r.device),
                );
              }).toList(),
            ),
          ),
          if (_connectedDevice != null)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text("Connected to: ${_connectedDevice!.name}"),
                const SizedBox(height: 12),
                Center(
                  child: Column(
                    children: [
                      joystickButton(icon: Icons.arrow_upward, command: "F"),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          joystickButton(icon: Icons.arrow_back, command: "L"),
                          const SizedBox(width: 20),
                          joystickButton(
                              icon: Icons.arrow_forward, command: "R"),
                        ],
                      ),
                      joystickButton(icon: Icons.arrow_downward, command: "B"),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: TextField(
                    controller: _inputController,
                    decoration: const InputDecoration(
                      labelText: "Send custom data",
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8.0),
                  child: ElevatedButton(
                    onPressed: () {
                      final text = _inputController.text.trim();
                      if (text.isNotEmpty) {
                        sendData("$text\n");
                        _inputController.clear();
                      }
                    },
                    child: const Text("Send"),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _isSending = false;
    super.dispose();
  }
}
