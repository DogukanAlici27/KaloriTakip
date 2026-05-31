import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Kalori Sayacı',
      theme: ThemeData(primarySwatch: Colors.green),
      home: const YemekTanimaSayfasi(),
    );
  }
}

class YemekTanimaSayfasi extends StatefulWidget {
  const YemekTanimaSayfasi({super.key});

  @override
  State<YemekTanimaSayfasi> createState() => _YemekTanimaSayfasiState();
}

class _YemekTanimaSayfasiState extends State<YemekTanimaSayfasi> {
  File? _secilenResim;
  String _sonucMetni = "Yemek fotoğrafı seçin veya çekin.";
  bool _isLoading = false;
  final ImagePicker _picker = ImagePicker();

  Future<void> _resimSec(ImageSource source) async {
    if (_isLoading) return;

    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        imageQuality: 70,
        maxWidth: 1024,
        maxHeight: 1024,
      );
      if (image == null) return;

      File compressedImage = await _compressImage(File(image.path));
      if (!mounted) return;

      setState(() {
        _secilenResim = compressedImage;
        _sonucMetni = "Fotoğraf hazır. Analiz başlatılabilir.";
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _sonucMetni = "Resim seçilirken hata oluştu.");
    }
  }

  Future<File> _compressImage(File file) async {
    final dir = await getTemporaryDirectory();
    final targetPath = "${dir.path}/${DateTime.now().millisecondsSinceEpoch}.jpg";
    final compressed = await FlutterImageCompress.compressAndGetFile(
      file.absolute.path,
      targetPath,
      quality: 70,
      minWidth: 1024,
      minHeight: 1024,
    );
    return compressed == null ? file : File(compressed.path);
  }

  Future<void> _fotografGonder() async {
    if (_secilenResim == null || _isLoading) return;

    setState(() {
      _isLoading = true;
      _sonucMetni = "Yapay zeka analiz ediyor...";
    });

    try {
      // !!! KENDİ BİLGİSAYARININ IP ADRESİNİ YAZ !!!
      final uri = Uri.parse('http://192.168.1.6:8000/tahmin-et/');

      var request = http.MultipartRequest('POST', uri);
      request.files.add(await http.MultipartFile.fromPath('file', _secilenResim!.path));

      final streamedResponse = await request.send().timeout(const Duration(seconds: 30));
      final response = await http.Response.fromStream(streamedResponse);

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        final sonuclar = data['sonuclar'];
        final toplamKalori = data['toplam_kalori'];
        final toplamKosu = data['toplam_kosu_dk'];

        if (sonuclar != null && sonuclar.isNotEmpty) {
          String tumBesinler = "";
          for (var besin in sonuclar) {
            tumBesinler += """
${besin['besin']}
Kalori: ${besin['kalori']} kcal
Koşu Süresi: ${besin['kosu_dk']} dk

""";
          }
          // Toplam bilgisini ekle
          tumBesinler += """
━━━━━━━━━━━━━━━━━━━━━━
🍽️ TOPLAM TABAK KALORİSİ: $toplamKalori kcal
🏃 Koşman Gereken Toplam Süre: $toplamKosu dk
""";
          setState(() {
            _sonucMetni = tumBesinler;
          });
        } else {
          setState(() => _sonucMetni = "Hiç yemek algılanamadı.");
        }
      } else {
        setState(() => _sonucMetni = "Sunucu hatası: ${response.statusCode}");
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _sonucMetni = "Bağlantı hatası: ${e.toString()}");
    } finally {
      if (!mounted) return;
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Yemek Kalori Sayacı")),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: _secilenResim != null
                    ? Image.file(_secilenResim!, height: 280, width: 280, fit: BoxFit.cover)
                    : Container(
                        height: 280,
                        width: 280,
                        color: Colors.grey[300],
                        child: const Icon(Icons.fastfood, size: 100),
                      ),
              ),
              const SizedBox(height: 25),
              Text(
                _sonucMetni,
                textAlign: TextAlign.left,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.normal),
              ),
              const SizedBox(height: 30),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : () => _resimSec(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text("Kamera"),
                  ),
                  ElevatedButton.icon(
                    onPressed: _isLoading ? null : () => _resimSec(ImageSource.gallery),
                    icon: const Icon(Icons.photo),
                    label: const Text("Galeri"),
                  ),
                ],
              ),
              const SizedBox(height: 30),
              SizedBox(
                width: 220,
                height: 55,
                child: ElevatedButton(
                  onPressed: (_secilenResim == null || _isLoading) ? null : _fotografGonder,
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
                        )
                      : const Text(
                          "Analiz Et",
                          style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}