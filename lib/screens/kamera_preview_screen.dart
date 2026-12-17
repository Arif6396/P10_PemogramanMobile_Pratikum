import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';

/// Layar pratinjau kamera langsung menggunakan package camera (Latihan 4).
class KameraPreviewScreen extends StatefulWidget {
  const KameraPreviewScreen({super.key});

  @override
  State<KameraPreviewScreen> createState() => _KameraPreviewScreenState();
}

class _KameraPreviewScreenState extends State<KameraPreviewScreen> {
  CameraController? _controller;
  bool _sedangInisialisasi = true;
  bool _sedangMengambil = false;
  StatusIzin? _statusIzinDitolak;
  String? _pesanError;

  @override
  void initState() {
    super.initState();
    _inisialisasiKamera();
  }

  Future<void> _inisialisasiKamera() async {
    setState(() {
      _sedangInisialisasi = true;
      _statusIzinDitolak = null;
      _pesanError = null;
    });

    final status = await mintaIzinKamera();
    if (!mounted) return;

    if (status != StatusIzin.diizinkan) {
      setState(() {
        _statusIzinDitolak = status;
        _sedangInisialisasi = false;
      });
      return;
    }

    try {
      final daftarKamera = await availableCameras();
      if (!mounted) return;

      if (daftarKamera.isEmpty) {
        setState(() {
          _pesanError = 'Kamera tidak ditemukan pada perangkat ini.';
          _sedangInisialisasi = false;
        });
        return;
      }

      // Pilih kamera belakang, fallback ke kamera pertama jika tidak tersedia
      final kameraBelakang = daftarKamera.firstWhere(
        (kamera) => kamera.lensDirection == CameraLensDirection.back,
        orElse: () => daftarKamera.first,
      );

      final controller = CameraController(
        kameraBelakang,
        ResolutionPreset.high,
        enableAudio: false,
      );

      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _controller = controller;
        _sedangInisialisasi = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _pesanError = 'Gagal membuka kamera: $e';
        _sedangInisialisasi = false;
      });
    }
  }

  Future<void> _ambilFoto() async {
    final controller = _controller;
    if (controller == null ||
        !controller.value.isInitialized ||
        _sedangMengambil) {
      return;
    }

    setState(() => _sedangMengambil = true);
    try {
      final XFile hasil = await controller.takePicture();
      if (!mounted) return;

      final fotoBaru = FotoDokumentasi.dariPath(hasil.path);
      context.read<DokumentasiProvider>().tambahFoto(fotoBaru);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Foto berhasil diambil dan ditambahkan ke galeri.'),
        ),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengambil foto: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => _sedangMengambil = false);
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Kamera Langsung (6396)'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
      ),
      body: _bangunKonten(),
    );
  }

  Widget _bangunKonten() {
    if (_sedangInisialisasi) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }

    if (_statusIzinDitolak != null) {
      final permanen = _statusIzinDitolak == StatusIzin.ditolakPermanen;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.no_photography, size: 64, color: Colors.white70),
              const SizedBox(height: 16),
              Text(
                permanen
                    ? 'Izin kamera ditolak permanen. Aktifkan izin kamera melalui Pengaturan aplikasi untuk menggunakan pratinjau langsung.'
                    : 'Izin kamera ditolak. Berikan izin kamera agar pratinjau langsung dapat ditampilkan.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white),
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: permanen
                    ? () async {
                        await bukaPengaturanAplikasi();
                      }
                    : _inisialisasiKamera,
                child: Text(permanen ? 'Buka Pengaturan' : 'Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_pesanError != null || _controller == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            _pesanError ?? 'Pratinjau kamera tidak tersedia.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white),
          ),
        ),
      );
    }

    return Stack(
      children: [
        Center(child: CameraPreview(_controller!)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 32,
          child: Center(
            child: FloatingActionButton.large(
              onPressed: _sedangMengambil ? null : _ambilFoto,
              backgroundColor: Colors.white,
              foregroundColor: Colors.deepPurple,
              tooltip: 'Ambil foto',
              child: _sedangMengambil
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.camera_alt, size: 36),
            ),
          ),
        ),
      ],
    );
  }
}