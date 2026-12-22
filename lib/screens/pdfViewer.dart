import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:pdfx/pdfx.dart';
import 'package:fuenfzigohm/helpers/native_pdf_support.dart';
import 'package:fuenfzigohm/widgets/native_pdf_reader.dart';
import 'package:fuenfzigohm/repository/setting_repository.dart';

class PdfViewer extends StatefulWidget {
  final int start_at;
  final String path;
  final String title;

  const PdfViewer(this.start_at, this.path, this.title, {super.key});

  @override
  State<PdfViewer> createState() => _PdfViewerState();
}

class _PdfViewerState extends State<PdfViewer> {
  final _reader = GlobalKey<NativePdfReaderState>();
  PdfControllerPinch? _fallback;
  String? _documentPath;
  bool _preparing = true;
  bool _supported = false;
  bool _failed = false;
  bool _jumping = false;
  int _page = 1;
  int? _pages;
  bool _initialized = false;

  bool get _mobile =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);
  bool get _android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  @override
  void initState() {
    super.initState();
    _page = widget.start_at;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    // Keep the selected mode for this opening of the document. Reopening
    // applies changes made in Settings without replacing a reader mid-page.
    final screenReader = context.read<SettingRepository>().screenReaderPdf;
    if (_mobile && screenReader) {
      _prepare();
    } else {
      _fallback = PdfControllerPinch(
          document: PdfDocument.openAsset(widget.path),
          initialPage: widget.start_at);
      _preparing = false;
    }
  }

  Future<void> _prepare() async {
    try {
      final supported = await NativePdfSupport.isSupported();
      final path = await NativePdfSupport.prepareAsset(widget.path);
      if (!mounted) return;
      setState(() {
        _supported = supported;
        _documentPath = path;
        _preparing = false;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _failed = true;
          _preparing = false;
        });
    }
  }

  Future<void> _external() async {
    final path = _documentPath;
    if (path == null) return;
    try {
      await NativePdfSupport.openExternally(path);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Die PDF-Datei konnte nicht geöffnet werden. Bitte installiere eine PDF-App und versuche es erneut.'),
        ));
    }
  }

  Future<void> _jump(int page) async {
    if (_jumping || _pages == null || page < 1 || page > _pages!) return;
    setState(() => _jumping = true);
    try {
      await _reader.currentState?.jumpToPage(page);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Die Seite konnte nicht geöffnet werden.'),
        ));
    } finally {
      if (mounted) setState(() => _jumping = false);
    }
  }

  Widget _body() {
    if (_fallback != null) return PdfViewPinch(controller: _fallback!);
    if (_preparing)
      return const Center(
          child: CircularProgressIndicator(
              semanticsLabel: 'Hilfsmittel werden geladen'));
    if (_failed || !_supported) {
      return Center(
          child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(
              _failed
                  ? 'Die Hilfsmittel konnten nicht angezeigt werden.'
                  : 'Öffne die Hilfsmittel in deiner PDF-App, um sie mit TalkBack zu lesen.',
              textAlign: TextAlign.center),
          const SizedBox(height: 16),
          if (_android && _documentPath != null)
            FilledButton.icon(
                onPressed: _external,
                icon: const Icon(Icons.open_in_new),
                label: const Text('In PDF-App öffnen')),
          TextButton(
              onPressed: () {
                setState(() {
                  _failed = false;
                  _preparing = true;
                  _pages = null;
                });
                _prepare();
              },
              child: const Text('Erneut versuchen')),
        ]),
      ));
    }
    return Stack(children: [
      NativePdfReader(
        key: _reader,
        path: _documentPath!,
        initialPage: widget.start_at,
        onLoaded: (pages, page) => setState(() {
          _pages = pages;
          _page = page;
        }),
        onPageChanged: (page) => setState(() => _page = page),
        onError: () => setState(() => _failed = true),
      ),
      if (_pages == null)
        const Center(
            child: CircularProgressIndicator(
                semanticsLabel: 'Hilfsmittel werden geladen')),
    ]);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.title), actions: [
          if (_android && _documentPath != null)
            IconButton(
                onPressed: _external,
                icon: const Icon(Icons.open_in_new),
                tooltip: 'In PDF-App öffnen'),
        ]),
        body: _body(),
        bottomNavigationBar: _pages == null || _failed
            ? null
            : SafeArea(
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                          tooltip: 'Vorherige Seite',
                          icon: const Icon(Icons.navigate_before),
                          onPressed: _page > 1 && !_jumping
                              ? () => _jump(_page - 1)
                              : null),
                      Flexible(
                          child: Semantics(
                              liveRegion: true,
                              child: Text('Seite $_page von $_pages'))),
                      IconButton(
                          tooltip: 'Nächste Seite',
                          icon: const Icon(Icons.navigate_next),
                          onPressed: _page < _pages! && !_jumping
                              ? () => _jump(_page + 1)
                              : null),
                    ]),
              ),
      );

  @override
  void dispose() {
    _fallback?.dispose();
    super.dispose();
  }
}
