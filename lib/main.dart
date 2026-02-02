import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'dart:io';
import 'dart:convert';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
// IMPORT WAJIB UNTUK SUARA DAN GETAR:
import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';

void main() {
  runApp(const MaterialApp(
    home: SplashScreen(),
    debugShowCheckedModeBanner: false,
  ));
}

// --- SPLASH SCREEN ---
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        Navigator.pushReplacement(context, MaterialPageRoute(builder: (context) => const HistoryPage()));
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.blueAccent,
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text("Scanner App", style: TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 8),
            const Text("Dev Ach Syarif", style: TextStyle(fontSize: 18, color: Colors.white70)),
            const SizedBox(height: 40),
            const CircularProgressIndicator(color: Colors.white),
          ],
        ),
      ),
    );
  }
}

// --- HALAMAN HISTORY ---
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  List<Map<String, dynamic>> scanHistory = [];

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _saveData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('scan_logs', jsonEncode(scanHistory));
  }

  Future<void> _loadData() async {
    final prefs = await SharedPreferences.getInstance();
    final String? savedData = prefs.getString('scan_logs');
    if (savedData != null) {
      setState(() {
        scanHistory = List<Map<String, dynamic>>.from(jsonDecode(savedData));
      });
    }
  }

  void _confirmDelete(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Hapus Riwayat?"),
        content: const Text("Data akan dihapus permanen."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text("BATAL")),
          TextButton(
            onPressed: () {
              setState(() => scanHistory.removeAt(index));
              _saveData();
              Navigator.pop(context);
            },
            child: const Text("HAPUS", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("History"), backgroundColor: Colors.blueAccent),
      body: scanHistory.isEmpty
          ? const Center(child: Text("Belum ada riwayat scan."))
          : ListView.builder(
        itemCount: scanHistory.length,
        itemBuilder: (context, index) {
          final item = scanHistory[index];
          return ListTile(
            leading: const Icon(Icons.history),
            title: Text("Waktu: ${item['timestamp']}"),
            subtitle: Text("Total: ${item['data'].length} item"),
            trailing: IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: () => _confirmDelete(index),
            ),
            onTap: () => _showDetail(item),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final result = await Navigator.push(context, MaterialPageRoute(builder: (context) => const ScannerPage()));
          if (result != null) {
            setState(() => scanHistory.insert(0, result));
            _saveData();
          }
        },
        label: const Text("Mulai Scan"),
        icon: const Icon(Icons.camera),
      ),
    );
  }

  void _showDetail(Map<String, dynamic> item) {
    showModalBottomSheet(
      context: context,
      builder: (context) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text("Detail Scan", style: TextStyle(fontWeight: FontWeight.bold)),
                ElevatedButton(
                  onPressed: () => exportToTxt(List<String>.from(item['data']), item['timestamp']),
                  child: const Text("Export"),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(children: (item['data'] as List).map((e) => ListTile(title: Text(e.toString()))).toList()),
          ),
        ],
      ),
    );
  }
}

// --- HALAMAN SCANNER (FIX AUDIO & VIBRATION) ---
class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key});
  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> {
  List<String> currentScanned = [];
  bool isCooldown = false;
  final AudioPlayer _audioPlayer = AudioPlayer(); // Player Inisialisasi

  @override
  void initState() {
    super.initState();
    // PENTING: Beri tahu player bahwa file ada di folder sounds
    _audioPlayer.setReleaseMode(ReleaseMode.release);
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  // Fungsi Feedback Suara & Getar
  void _playFeedback(bool isDuplicate) async {
    try {
      if (isDuplicate) {
        // Langsung panggil nama filenya saja tanpa assets/
        await _audioPlayer.play(AssetSource('sounds/duplicate.wav'));
        Vibration.vibrate(duration: 500);
      } else {
        await _audioPlayer.play(AssetSource('sounds/success.wav'));
        Vibration.vibrate(duration: 100);
      }
    } catch (e) {
      debugPrint("Gagal: $e");
    }
  }

  void _processCode(String code) {
    if (currentScanned.contains(code)) {
      _playFeedback(true);
      Fluttertoast.showToast(msg: "Sudah terscan!", backgroundColor: Colors.orange);
    } else {
      setState(() => currentScanned.add(code));
      _playFeedback(false);
      Fluttertoast.showToast(msg: "Terscan: $code", backgroundColor: Colors.green);
    }
    isCooldown = true;
    Future.delayed(const Duration(milliseconds: 1500), () => isCooldown = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            MobileScanner(
              onDetect: (capture) {
                for (final barcode in capture.barcodes) {
                  if (barcode.rawValue != null && !isCooldown) {
                    _processCode(barcode.rawValue!);
                  }
                }
              },
            ),
            Positioned(
              top: 20, left: 20,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                child: Text("Total Scan: ${currentScanned.length}", style: const TextStyle(color: Colors.white, fontSize: 18)),
              ),
            ),
            Positioned(
              bottom: 30, left: 30, right: 30,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.all(16), backgroundColor: Colors.blueAccent),
                onPressed: () {
                  String now = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
                  Navigator.pop(context, {'timestamp': now, 'data': currentScanned});
                },
                child: const Text("SELESAI", style: TextStyle(fontSize: 18, color: Colors.white)),
              ),
            )
          ],
        ),
      ),
    );
  }
}

// --- FUNGSI EXPORT ---
Future<void> exportToTxt(List<String> codes, String timestamp) async {
  final directory = await getTemporaryDirectory();
  final file = File('${directory.path}/Scan_${timestamp.replaceAll(':', '-')}.txt');
  String content = "HASIL SCAN - $timestamp\nTotal: ${codes.length}\n\n" + codes.join("\n");
  await file.writeAsString(content);
  Share.shareXFiles([XFile(file.path)]);
}