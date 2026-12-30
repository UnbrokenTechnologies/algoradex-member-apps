import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:share_plus/share_plus.dart';
import 'package:algoradex_member_mobile/core/widgets/async_state_view.dart';

class WhitePaperScreen extends StatefulWidget {
  const WhitePaperScreen({super.key});

  @override
  State<WhitePaperScreen> createState() => _WhitePaperScreenState();
}

class _WhitePaperScreenState extends State<WhitePaperScreen> {
  PdfControllerPinch? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initPdf();
  }

  Future<void> _initPdf() async {
    try {
      setState(() => _error = null);
      _controller = PdfControllerPinch(
        document: PdfDocument.openAsset('assets/docs/whitepaper.pdf'),
      );
      if (mounted) setState(() {});
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to open White Paper PDF.');
      }
    }
  }

  Future<void> _sharePdf() async {
    try {
      final data = await rootBundle.load('assets/docs/whitepaper.pdf');
      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/algoradex_whitepaper.pdf');
      await file.writeAsBytes(data.buffer.asUint8List(), flush: true);
      await Share.shareXFiles([
        XFile(file.path, mimeType: 'application/pdf'),
      ], subject: 'Algoradex White Paper');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Unable to export PDF on this device.')),
      );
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
      appBar: AppBar(
        title: const Text('White Paper'),
        actions: [
          IconButton(
            tooltip: 'Share or open in external PDF viewer',
            onPressed: _sharePdf,
            icon: const Icon(Icons.share_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: _error != null
            ? AsyncStateView(
                kind: ViewStateKind.error,
                title: 'White Paper unavailable',
                message: _error,
                onRetry: _initPdf,
              )
            : _controller == null
            ? const AsyncStateView(
                kind: ViewStateKind.loading,
                title: 'Opening White Paper…',
              )
            : PdfViewPinch(
                controller: _controller!,
                builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
                  options: const DefaultBuilderOptions(),
                  documentLoaderBuilder: (_) =>
                      const Center(child: CircularProgressIndicator()),
                  pageLoaderBuilder: (_) =>
                      const Center(child: CircularProgressIndicator()),
                  errorBuilder: (_, error) => AsyncStateView(
                    kind: ViewStateKind.error,
                    title: 'Could not render document',
                    message: error.toString(),
                    onRetry: _initPdf,
                  ),
                ),
              ),
      ),
    );
  }
}
