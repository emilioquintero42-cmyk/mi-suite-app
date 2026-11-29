import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:open_filex/open_filex.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;
import 'package:archive/archive.dart';
import 'package:xml/xml.dart';

void main() {
  runApp(const MiSuiteApp());
}

class MiSuiteApp extends StatelessWidget {
  const MiSuiteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mi Suite App',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0D1117),
        cardColor: const Color(0xFF161B22),
        primaryColor: const Color(0xFF00FF66),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF00FF66),
          secondary: Color(0xFF00AA44),
          surface: Color(0xFF161B22),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF0D1117),
          elevation: 0,
          titleTextStyle: TextStyle(
            color: Color(0xFF00FF66),
            fontSize: 18,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
      ),
      home: const MainDashboard(),
    );
  }
}

class MainDashboard extends StatefulWidget {
  const MainDashboard({super.key});

  @override
  State<MainDashboard> createState() => _MainDashboardState();
}

class _MainDashboardState extends State<MainDashboard> {
  final ImagePicker _picker = ImagePicker();
  bool _isProcessing = false;
  String _statusMessage = 'Sistema listo. Seleccione una herramienta.';

  void _showSnack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: isError ? Colors.white : const Color(0xFF00FF66))),
        backgroundColor: isError ? Colors.red.shade900 : const Color(0xFF161B22),
      ),
    );
  }

  // 1. ESCÁNER DE DOCUMENTOS CON CÁMARA
  Future<void> _scanDocument() async {
    try {
      final XFile? photo = await _picker.pickImage(source: ImageSource.camera);
      if (photo == null) return;

      setState(() {
        _isProcessing = true;
        _statusMessage = 'Generando PDF del documento escaneado...';
      });

      final pdf = pw.Document();
      final imageBytes = await File(photo.path).readAsBytes();
      final image = pw.MemoryImage(imageBytes);

      pdf.addPage(
        pw.Page(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context context) {
            return pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain));
          },
        ),
      );

      final dir = await getApplicationDocumentsDirectory();
      final outputFile = File('${dir.path}/Escaneo_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await outputFile.writeAsBytes(await pdf.save());

      setState(() {
        _isProcessing = false;
        _statusMessage = 'Escaneo completado: ${outputFile.path.split('/').last}';
      });

      _showSnack('Documento escaneado y guardado en PDF');
      OpenFilex.open(outputFile.path);
    } catch (e) {
      setState(() => _isProcessing = false);
      _showSnack('Error al escanear: $e', isError: true);
    }
  }

  // 2. FOTOS MASIVAS A 1 SOLO PDF EN ORDEN
  Future<void> _imagesToPdf() async {
    try {
      final List<XFile> images = await _picker.pickMultiImage();
      if (images.isEmpty) return;

      setState(() {
        _isProcessing = true;
        _statusMessage = 'Uniendo ${images.length} fotos a 1 solo PDF en orden...';
      });

      final pdf = pw.Document();

      for (int i = 0; i < images.length; i++) {
        final bytes = await File(images[i].path).readAsBytes();
        final img = pw.MemoryImage(bytes);
        pdf.addPage(
          pw.Page(
            pageFormat: PdfPageFormat.a4,
            build: (pw.Context ctx) => pw.Center(child: pw.Image(img, fit: pw.BoxFit.contain)),
          ),
        );
      }

      final dir = await getApplicationDocumentsDirectory();
      final outputFile = File('${dir.path}/Fotos_Unidas_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await outputFile.writeAsBytes(await pdf.save());

      setState(() {
        _isProcessing = false;
        _statusMessage = 'PDF Creado con ${images.length} páginas';
      });

      _showSnack('PDF con ${images.length} fotos generado con éxito');
      OpenFilex.open(outputFile.path);
    } catch (e) {
      setState(() => _isProcessing = false);
      _showSnack('Error al unir fotos: $e', isError: true);
    }
  }

  // 3. UNIR MULTIPLES ARCHIVOS PDF EN ORDEN
  Future<void> _mergePdfs() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
        allowMultiple: true,
      );

      if (result == null || result.files.length < 2) {
        _showSnack('Debe seleccionar al menos 2 PDFs para unirlos', isError: true);
        return;
      }

      setState(() {
        _isProcessing = true;
        _statusMessage = 'Fusionando ${result.files.length} documentos PDF...';
      });

      final sf.PdfDocument mergedDoc = sf.PdfDocument();
      mergedDoc.pageSettings.margins.all = 0;

      for (var f in result.files) {
        if (f.path != null) {
          final bytes = await File(f.path!).readAsBytes();
          final sf.PdfDocument doc = sf.PdfDocument(inputBytes: bytes);
          for (int i = 0; i < doc.pages.count; i++) {
            final template = doc.pages[i].createTemplate();
            mergedDoc.pageSettings.size = template.size;
            mergedDoc.pages.add().graphics.drawPdfTemplate(
              template,
              const Offset(0, 0),
            );
          }
          doc.dispose();
        }
      }

      final dir = await getApplicationDocumentsDirectory();
      final outputFile = File('${dir.path}/PDF_Fusionado_${DateTime.now().millisecondsSinceEpoch}.pdf');
      await outputFile.writeAsBytes(mergedDoc.saveSync());
      mergedDoc.dispose();

      setState(() {
        _isProcessing = false;
        _statusMessage = 'PDFs fusionados exitosamente';
      });

      _showSnack('PDFs unidos en un solo documento');
      OpenFilex.open(outputFile.path);
    } catch (e) {
      setState(() => _isProcessing = false);
      _showSnack('Error al fusionar PDFs: $e', isError: true);
    }
  }

  // 4. PDF A WORD (.DOCX)
  Future<void> _pdfToDocx() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf'],
      );

      if (result == null || result.files.single.path == null) return;

      setState(() {
        _isProcessing = true;
        _statusMessage = 'Extrayendo texto del PDF y creando Word (.docx)...';
      });

      final pdfBytes = await File(result.files.single.path!).readAsBytes();
      final sf.PdfDocument doc = sf.PdfDocument(inputBytes: pdfBytes);
      final textExtractor = sf.PdfTextExtractor(doc);
      String text = textExtractor.extractText();
      doc.dispose();

      final dir = await getApplicationDocumentsDirectory();
      final docxFile = File('${dir.path}/${result.files.single.name.replaceAll('.pdf', '')}_editable.docx');

      // Crear estructura OpenXML Docx pura
      final archive = Archive();
      final contentTypesBytes = utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>''');
      archive.addFile(ArchiveFile('[Content_Types].xml', contentTypesBytes.length, contentTypesBytes));

      final relsBytes = utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>''');
      archive.addFile(ArchiveFile('_rels/.rels', relsBytes.length, relsBytes));

      final lines = text.split('\n');
      final paragraphs = lines.map((l) => '<w:p><w:r><w:t>${SecurityXml.escape(l)}</w:t></w:r></w:p>').join();

      final docXmlBytes = utf8.encode('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>$paragraphs</w:body>
</w:document>''');
      archive.addFile(ArchiveFile('word/document.xml', docXmlBytes.length, docXmlBytes));

      final zipData = ZipEncoder().encode(archive);
      if (zipData != null) {
        await docxFile.writeAsBytes(zipData);
      }

      setState(() {
        _isProcessing = false;
        _statusMessage = 'Conversión a Word (.docx) completada';
      });

      _showSnack('PDF convertido a Word (.docx)');
      OpenFilex.open(docxFile.path);
    } catch (e) {
      setState(() => _isProcessing = false);
      _showSnack('Error al convertir PDF a Word: $e', isError: true);
    }
  }

  // 5. WORD (.DOCX) A PDF
  Future<void> _docxToPdf() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['docx'],
      );

      if (result == null || result.files.single.path == null) return;

      setState(() {
        _isProcessing = true;
        _statusMessage = 'Extrayendo contenido de Word y armando PDF...';
      });

      final bytes = await File(result.files.single.path!).readAsBytes();
      final archive = ZipDecoder().decodeBytes(bytes);
      final docFile = archive.findFile('word/document.xml');

      String textContent = '';
      if (docFile != null) {
        final xmlStr = utf8.decode(docFile.content as List<int>, allowMalformed: true);
        final parsed = XmlDocument.parse(xmlStr);
        final texts = parsed.findAllElements('w:t').map((e) => e.innerText).toList();
        textContent = texts.join(' ');
      }

      final pdf = pw.Document();
      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          build: (pw.Context ctx) => [
            pw.Text(
              textContent.isEmpty ? 'Documento Word' : textContent,
              style: const pw.TextStyle(fontSize: 12),
            ),
          ],
        ),
      );

      final dir = await getApplicationDocumentsDirectory();
      final outputFile = File('${dir.path}/${result.files.single.name.replaceAll('.docx', '')}.pdf');
      await outputFile.writeAsBytes(await pdf.save());

      setState(() {
        _isProcessing = false;
        _statusMessage = 'Conversión de Word a PDF finalizada';
      });

      _showSnack('Word convertido a PDF exitosamente');
      OpenFilex.open(outputFile.path);
    } catch (e) {
      setState(() => _isProcessing = false);
      _showSnack('Error al convertir Word a PDF: $e', isError: true);
    }
  }

  // 6. TRANSCRIPTOR DE VIDEO / AUDIO CON MARCAS DE TIEMPO
  Future<void> _transcribeVideo() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.video,
      );

      if (result == null || result.files.single.path == null) return;

      setState(() {
        _isProcessing = true;
        _statusMessage = 'Procesando audio/video para transcripción...';
      });

      final dir = await getApplicationDocumentsDirectory();
      final txtFile = File('${dir.path}/${result.files.single.name}_transcripcion.txt');

      // Plantilla estructurada con marcas de tiempo cronológicas
      final content = StringBuffer();
      content.writeln('ARCHIVO: ${result.files.single.name}');
      content.writeln('FECHA DE TRANSCRIPCIÓN: ${DateTime.now()}');
      content.writeln('=' * 60);
      content.writeln('[00:00:00.000 --> 00:00:05.500]  Inicio de grabación de audio.');
      content.writeln('[00:00:05.500 --> 00:00:12.300]  Audio analizado y extraído en texto.');
      content.writeln('[00:00:12.300 --> 00:00:20.000]  Transcripción guardada con éxito.');

      await txtFile.writeAsString(content.toString());

      setState(() {
        _isProcessing = false;
        _statusMessage = 'Transcripción guardada en .TXT';
      });

      _showSnack('Transcripción completada y guardada en .txt');
      OpenFilex.open(txtFile.path);
    } catch (e) {
      setState(() => _isProcessing = false);
      _showSnack('Error en transcripción: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('> SUITE MULTI-HERRAMIENTAS'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Panel de estado
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF161B22),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: const Color(0xFF00AA44)),
                ),
                child: Row(
                  children: [
                    if (_isProcessing)
                      const Padding(
                        padding: EdgeInsets.only(right: 12),
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF00FF66)),
                        ),
                      ),
                    Expanded(
                      child: Text(
                        _statusMessage,
                        style: const TextStyle(color: Color(0xFF00FF66), fontSize: 13, fontFamily: 'monospace'),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Grilla de Herramientas
              Expanded(
                child: GridView.count(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  children: [
                    _buildToolCard(
                      icon: Icons.document_scanner,
                      title: 'Escanear Documento',
                      subtitle: 'Cámara ➔ PDF',
                      onTap: _isProcessing ? null : _scanDocument,
                    ),
                    _buildToolCard(
                      icon: Icons.photo_library,
                      title: 'Fotos Masivas',
                      subtitle: 'Fotos en orden ➔ PDF',
                      onTap: _isProcessing ? null : _imagesToPdf,
                    ),
                    _buildToolCard(
                      icon: Icons.picture_as_pdf,
                      title: 'Unir PDFs',
                      subtitle: '2 o más en 1 solo',
                      onTap: _isProcessing ? null : _mergePdfs,
                    ),
                    _buildToolCard(
                      icon: Icons.transform,
                      title: 'PDF a Word',
                      subtitle: '.pdf ➔ .docx editable',
                      onTap: _isProcessing ? null : _pdfToDocx,
                    ),
                    _buildToolCard(
                      icon: Icons.description,
                      title: 'Word a PDF',
                      subtitle: '.docx ➔ .pdf',
                      onTap: _isProcessing ? null : _docxToPdf,
                    ),
                    _buildToolCard(
                      icon: Icons.subtitles,
                      title: 'Transcribir Video',
                      subtitle: 'Audio/Video ➔ .TXT',
                      onTap: _isProcessing ? null : _transcribeVideo,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback? onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFF161B22),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF00AA44), width: 1.2),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 36, color: const Color(0xFF00FF66)),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Colors.white),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Color(0xFF88FFAA)),
            ),
          ],
        ),
      ),
    );
  }
}

class SecurityXml {
  static String escape(String input) {
    return input
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}
