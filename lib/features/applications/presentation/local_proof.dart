import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/member_widgets.dart';

/// La copie locale est indépendante du dépôt. Aucun chemin ni contenu ne
/// figure dans les commandes Supabase. Le sélecteur système limite l'accès
/// au fichier choisi, sans autorisation générale sur le stockage.
class LocalProof extends StatefulWidget {
  static bool validSize(int width, int height) =>
      width > 0 &&
      height > 0 &&
      width <= 12000 &&
      height <= 12000 &&
      width * height <= 40000000;

  const LocalProof({super.key, required this.account, required this.step});
  final String account, step;
  @override
  State<LocalProof> createState() => _LocalProofState();
}

class _LocalProofState extends State<LocalProof> {
  static const channel = MethodChannel('roleap/proof');
  File? file;
  bool present = false, busy = true, failed = false;
  @override
  void initState() {
    super.initState();
    _run(() async {
      final uuid = RegExp(r'^[\da-f]{8}-(?:[\da-f]{4}-){3}[\da-f]{12}$');
      if (!uuid.hasMatch(widget.account) || !uuid.hasMatch(widget.step)) return;
      final path = await channel.invokeMethod<String>('directory');
      if (path == null || path.isEmpty) return;
      file = File('$path/${widget.account}_${widget.step}.image');
      present = await file!.exists();
    });
  }

  Future<void> _run(Future<void> Function() work) async {
    busy = true;
    failed = false;
    try {
      await work();
    } catch (_) {
      failed = true;
    }
    if (mounted) setState(() => busy = false);
  }

  Future<void> _choose() async {
    if (!mounted || busy || file == null) return;
    setState(() => busy = true);
    await _run(() async {
      final bytes = await channel.invokeMethod<Uint8List>('choose');
      if (bytes == null || !mounted) return;
      // Vérifier le format et les dimensions avant le décodage.
      if (bytes.length < 8 ||
          bytes.length > 8388608 ||
          !((bytes[0] == 255 && bytes[1] == 216 && bytes[2] == 255) ||
              (bytes[0] == 137 &&
                  bytes[1] == 80 &&
                  bytes[2] == 78 &&
                  bytes[3] == 71))) {
        throw const FormatException();
      }
      final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
      try {
        final descriptor = await ui.ImageDescriptor.encoded(buffer);
        try {
          if (!LocalProof.validSize(descriptor.width, descriptor.height)) {
            throw const FormatException();
          }
          // Borner les deux axes, même si le fichier est très étroit.
          final codec = await descriptor.instantiateCodec(
            targetWidth: descriptor.width.clamp(1, 128),
            targetHeight: descriptor.height.clamp(1, 128),
          );
          try {
            (await codec.getNextFrame()).image.dispose();
          } finally {
            codec.dispose();
          }
        } finally {
          descriptor.dispose();
        }
      } finally {
        buffer.dispose();
      }
      if (!mounted) return;
      final tmp = File('${file!.path}.tmp');
      try {
        await tmp.writeAsBytes(bytes, flush: true);
        await tmp.rename(file!.path);
        present = true;
      } finally {
        if (await tmp.exists()) await tmp.delete();
      }
    });
  }

  ResizeImage get _preview => ResizeImage(
    FileImage(file!),
    width: 1200,
    height: 1600,
    policy: ResizeImagePolicy.fit,
  );

  @override
  void dispose() {
    if (file != null) _preview.evict();
    super.dispose();
  }

  Future<void> _remove() async {
    final ok = await memberSheet<bool>(
      context,
      'Retirer la copie locale ?',
      Builder(
        builder: (sheet) => Column(
          children: [
            const Text(
              'Le fichier d’origine et la confirmation de dépôt seront conservés.',
            ),
            TextButton(
              onPressed: () => Navigator.pop(sheet, true),
              child: const Text('Retirer de ce téléphone'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => busy = true);
    await _run(() async {
      await file!.delete();
      await _preview.evict();
      present = false;
    });
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (present)
        Wrap(
          children: [
            TextButton.icon(
              onPressed: busy
                  ? null
                  : () => memberSheet<void>(
                      context,
                      'Justificatif local',
                      Image(
                        image: _preview,
                        errorBuilder: (_, _, _) =>
                            const Text('Image illisible.'),
                      ),
                    ),
              icon: const Icon(Icons.image_outlined),
              label: const Text('Voir la preuve'),
            ),
            IconButton(
              tooltip: 'Retirer la preuve',
              onPressed: busy ? null : _remove,
              icon: const Icon(Icons.delete_outline),
            ),
          ],
        )
      else
        OutlinedButton.icon(
          onPressed: busy || file == null ? null : _choose,
          icon: const Icon(Icons.attach_file),
          label: const Text('Ajouter une preuve'),
        ),
      Text(
        'JPEG ou PNG · 8 Mo maximum. La copie reste sur ce téléphone, même si vous annulez la saisie.',
        style: Theme.of(context).textTheme.bodySmall,
      ),
      if (failed)
        const InlineError(
          'Justificatif indisponible. Vérifiez le fichier et son format.',
        ),
    ],
  );
}
