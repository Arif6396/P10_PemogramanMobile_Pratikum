import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/foto_dokumentasi.dart';
import '../providers/dokumentasi_provider.dart';
import '../utils/izin_perangkat.dart';
import '../widgets/empty_state.dart';
import '../widgets/foto_card.dart';
import 'detail_foto_screen.dart';
import 'kamera_preview_screen.dart';

/// Pilihan pengurutan galeri (Latihan 3).
enum UrutanFoto { terbaru, terlama, judulAZ, judulZA }

/// Layar utama: galeri foto dokumentasi lapangan.
class GaleriScreen extends StatefulWidget {
  const GaleriScreen({super.key});

  @override
  State<GaleriScreen> createState() => _GaleriScreenState();
}

class _GaleriScreenState extends State<GaleriScreen> {
  final Set<String> _fotoTerpilih = {};
  final TextEditingController _cariController = TextEditingController();
  String _kataKunci = '';
  UrutanFoto _urutan = UrutanFoto.terbaru;

  bool get _modeSeleksi => _fotoTerpilih.isNotEmpty;

  @override
  void dispose() {
    _cariController.dispose();
    super.dispose();
  }

  /// Menyaring dan mengurutkan pada salinan daftar agar daftar asli di provider
  /// tidak berubah (Latihan 3).
  List<FotoDokumentasi> _daftarTerfilter(List<FotoDokumentasi> daftarAsli) {
    final kata = _kataKunci.trim().toLowerCase();
    final salinan = daftarAsli.where((foto) {
      if (kata.isEmpty) return true;
      return foto.judul.toLowerCase().contains(kata);
    }).toList();

    switch (_urutan) {
      case UrutanFoto.terbaru:
        salinan.sort((a, b) => b.waktuAmbil.compareTo(a.waktuAmbil));
      case UrutanFoto.terlama:
        salinan.sort((a, b) => a.waktuAmbil.compareTo(b.waktuAmbil));
      case UrutanFoto.judulAZ:
        salinan.sort(
          (a, b) => a.judul.toLowerCase().compareTo(b.judul.toLowerCase()),
        );
      case UrutanFoto.judulZA:
        salinan.sort(
          (a, b) => b.judul.toLowerCase().compareTo(a.judul.toLowerCase()),
        );
    }
    return salinan;
  }

  void _toggleSeleksi(String id) {
    setState(() {
      if (_fotoTerpilih.contains(id)) {
        _fotoTerpilih.remove(id);
      } else {
        _fotoTerpilih.add(id);
      }
    });
  }

  void _keluarModeSeleksi() {
    setState(() => _fotoTerpilih.clear());
  }

  @override
  Widget build(BuildContext context) {
    final providerWatch = context.watch<DokumentasiProvider>();
    final sedangMemuat = providerWatch.sedangMemuat;

    return Scaffold(
      appBar: _bangunAppBar(context, providerWatch),
      body: Consumer<DokumentasiProvider>(
        builder: (context, provider, child) {
          if (provider.kosong) return const EmptyState();

          final daftarTampil = _daftarTerfilter(provider.daftarFoto);

          return Column(
            children: [
              // Kolom pencarian real-time (Latihan 3)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: TextField(
                  controller: _cariController,
                  onChanged: (nilai) => setState(() => _kataKunci = nilai),
                  decoration: InputDecoration(
                    hintText: 'Cari judul foto...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _kataKunci.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _cariController.clear();
                              setState(() => _kataKunci = '');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    isDense: true,
                  ),
                ),
              ),
              Expanded(
                child: daftarTampil.isEmpty
                    ? const Center(
                        child: Text(
                          'Tidak ada foto yang cocok dengan pencarian.',
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: 12,
                              mainAxisSpacing: 12,
                              childAspectRatio: 0.85,
                            ),
                        itemCount: daftarTampil.length,
                        itemBuilder: (context, indeks) {
                          final foto = daftarTampil[indeks];
                          return _itemGaleri(context, provider, foto);
                        },
                      ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: _modeSeleksi
          ? null
          : FloatingActionButton(
              onPressed: sedangMemuat
                  ? null
                  : () => _tampilkanPilihanSumber(context),
              tooltip: 'Tambah foto',
              child: sedangMemuat
                  ? const CircularProgressIndicator()
                  : const Icon(Icons.add_a_photo),
            ),
    );
  }

  PreferredSizeWidget _bangunAppBar(
    BuildContext context,
    DokumentasiProvider provider,
  ) {
    if (_modeSeleksi) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Batal seleksi',
          onPressed: _keluarModeSeleksi,
        ),
        title: Text('${_fotoTerpilih.length} terpilih'),
        backgroundColor: Colors.deepPurple,
        foregroundColor: Colors.white,
        actions: [
          if (_fotoTerpilih.length == 1)
            IconButton(
              icon: const Icon(Icons.edit),
              tooltip: 'Ubah judul',
              onPressed: () {
                final id = _fotoTerpilih.first;
                final foto = provider.daftarFoto.firstWhere((f) => f.id == id);
                _keluarModeSeleksi();
                _tampilkanDialogUbahJudul(context, foto);
              },
            ),
          IconButton(
            icon: const Icon(Icons.delete),
            tooltip: 'Hapus terpilih',
            onPressed: () => _konfirmasiHapusBanyak(context, provider),
          ),
        ],
      );
    }

    return AppBar(
      title: const Text('Dokumentasi Lapangan'),
      backgroundColor: Colors.deepPurple,
      foregroundColor: Colors.white,
      actions: [
        PopupMenuButton<UrutanFoto>(
          icon: const Icon(Icons.sort),
          tooltip: 'Urutkan foto',
          initialValue: _urutan,
          onSelected: (pilihan) => setState(() => _urutan = pilihan),
          itemBuilder: (context) => [
            CheckedPopupMenuItem(
              value: UrutanFoto.terbaru,
              checked: _urutan == UrutanFoto.terbaru,
              child: const Text('Terbaru'),
            ),
            CheckedPopupMenuItem(
              value: UrutanFoto.terlama,
              checked: _urutan == UrutanFoto.terlama,
              child: const Text('Terlama'),
            ),
            CheckedPopupMenuItem(
              value: UrutanFoto.judulAZ,
              checked: _urutan == UrutanFoto.judulAZ,
              child: const Text('Judul (A–Z)'),
            ),
            CheckedPopupMenuItem(
              value: UrutanFoto.judulZA,
              checked: _urutan == UrutanFoto.judulZA,
              child: const Text('Judul (Z–A)'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _itemGaleri(
    BuildContext context,
    DokumentasiProvider provider,
    FotoDokumentasi foto,
  ) {
    final terpilih = _fotoTerpilih.contains(foto.id);

    return Dismissible(
      key: ValueKey(foto.id),
      direction: _modeSeleksi
          ? DismissDirection.none
          : DismissDirection.endToStart,
      background: Container(
        color: Colors.red,
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 16),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (_) => _konfirmasiHapus(context, foto),
      onDismissed: (_) {
        _fotoTerpilih.remove(foto.id);
        provider.hapusFoto(foto.id);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Foto "${foto.judul}" dihapus')));
      },
      child: FotoCard(
        foto: foto,
        modeSeleksi: _modeSeleksi,
        terpilih: terpilih,
        onTap: () {
          if (_modeSeleksi) {
            _toggleSeleksi(foto.id);
          } else {
            _bukaDetail(context, foto);
          }
        },
        onLongPress: () => _toggleSeleksi(foto.id),
        onMenuTap: () => _tampilkanOpsi(context, provider, foto),
      ),
    );
  }

  void _bukaDetail(BuildContext context, FotoDokumentasi foto) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DetailFotoScreen(foto: foto, pathFoto: foto.pathFoto),
      ),
    );
  }

  Future<bool> _konfirmasiHapus(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final hasil = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto'),
        content: Text('Hapus foto "${foto.judul}" dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return hasil ?? false;
  }

  Future<void> _konfirmasiHapusBanyak(
    BuildContext context,
    DokumentasiProvider provider,
  ) async {
    final jumlah = _fotoTerpilih.length;
    final yakin = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Foto Terpilih'),
        content: Text('Hapus $jumlah foto terpilih dari galeri?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );

    if (yakin == true && context.mounted) {
      provider.hapusBanyak(Set<String>.from(_fotoTerpilih));
      _keluarModeSeleksi();
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('$jumlah foto berhasil dihapus')));
    }
  }

  Future<void> _tampilkanDialogUbahJudul(
    BuildContext context,
    FotoDokumentasi foto,
  ) async {
    final judulBaru = await showDialog<String>(
      context: context,
      builder: (_) => _DialogUbahJudul(judulAwal: foto.judul),
    );

    if (judulBaru != null && context.mounted) {
      context.read<DokumentasiProvider>().ubahJudul(foto.id, judulBaru);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Judul diubah menjadi "$judulBaru"')),
      );
    }
  }

  void _tampilkanOpsi(
    BuildContext context,
    DokumentasiProvider provider,
    FotoDokumentasi foto,
  ) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.visibility),
              title: const Text('Lihat Detail'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _bukaDetail(context, foto);
              },
            ),
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Ubah Judul'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tampilkanDialogUbahJudul(context, foto);
              },
            ),
            ListTile(
              leading: const Icon(Icons.checklist),
              title: const Text('Pilih Banyak Foto'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _toggleSeleksi(foto.id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete),
              title: const Text('Hapus Foto'),
              onTap: () async {
                Navigator.of(sheetContext).pop();
                final yakin = await _konfirmasiHapus(context, foto);
                if (yakin) provider.hapusFoto(foto.id);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _tampilkanPilihanSumber(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera),
              title: const Text('Ambil dari Kamera'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: true);
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera),
              title: const Text('Kamera Langsung (Live Preview)'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const KameraPreviewScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library),
              title: const Text('Pilih dari Galeri'),
              onTap: () {
                Navigator.of(sheetContext).pop();
                _tambahFoto(context, dariKamera: false);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _tambahFoto(
    BuildContext context, {
    required bool dariKamera,
  }) async {
    if (!kIsWeb) {
      final status = dariKamera
          ? await mintaIzinKamera()
          : await mintaIzinGaleri();
      if (!context.mounted) return;

      if (status == StatusIzin.ditolak) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Izin ditolak. Aktifkan izin untuk melanjutkan.'),
          ),
        );
        return;
      }

      if (status == StatusIzin.ditolakPermanen) {
        await _tampilkanDialogPengaturan(context);
        return;
      }
    }

    final provider = context.read<DokumentasiProvider>();
    if (dariKamera) {
      await provider.tambahDariKamera();
    } else {
      await provider.tambahDariGaleri();
    }
  }

  Future<void> _tampilkanDialogPengaturan(BuildContext context) async {
    final buka = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Izin Diperlukan'),
        content: const Text(
          'Izin kamera/galeri ditolak permanen. '
          'Aktifkan izin melalui Pengaturan aplikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Nanti'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Buka Pengaturan'),
          ),
        ],
      ),
    );
    if (buka ?? false) await bukaPengaturanAplikasi();
  }
}

/// Dialog terpisah untuk mengubah judul foto dengan validasi (Latihan 1).
class _DialogUbahJudul extends StatefulWidget {
  const _DialogUbahJudul({required this.judulAwal});

  final String judulAwal;

  @override
  State<_DialogUbahJudul> createState() => _DialogUbahJudulState();
}

class _DialogUbahJudulState extends State<_DialogUbahJudul> {
  late final TextEditingController _controller;
  String? _pesanError;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.judulAwal);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _simpan() {
    final judulBaru = _controller.text.trim();
    if (judulBaru.isEmpty) {
      setState(() => _pesanError = 'Judul foto tidak boleh kosong');
      return;
    }
    Navigator.of(context).pop(judulBaru);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Ubah Judul Foto'),
      content: TextField(
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: 'Judul foto',
          errorText: _pesanError,
          border: const OutlineInputBorder(),
        ),
        onChanged: (_) {
          if (_pesanError != null) setState(() => _pesanError = null);
        },
        onSubmitted: (_) => _simpan(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        ElevatedButton(onPressed: _simpan, child: const Text('Simpan')),
      ],
    );
  }
}
