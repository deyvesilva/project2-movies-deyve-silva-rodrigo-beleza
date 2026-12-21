import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show PlatformException;
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';

import '../utils/constants.dart';

/// De onde vem o poster.
enum PosterSource { camera, gallery }

/// Porque é que não foi possível obter o poster.
enum PosterPickError {
  /// O utilizador fechou a câmara ou a galeria sem escolher nada.
  cancelled,

  /// O dispositivo não tem câmara (ou nenhuma app de câmara disponível).
  cameraUnavailable,

  /// A permissão da câmara foi recusada.
  cameraPermissionDenied,

  /// A permissão das fotos foi recusada.
  galleryPermissionDenied,

  /// O ficheiro não é uma imagem que se consiga abrir.
  invalidImage,

  /// Já há uma câmara ou galeria aberta.
  alreadyActive,

  /// Outro erro.
  unknown,
}

/// Converte o código de erro do `image_picker` (PlatformException).
PosterPickError posterPickErrorForCode(String code) {
  switch (code) {
    case 'camera_access_denied':
      return PosterPickError.cameraPermissionDenied;
    case 'photo_access_denied':
      return PosterPickError.galleryPermissionDenied;
    case 'no_available_camera':
      return PosterPickError.cameraUnavailable;
    case 'invalid_image':
      return PosterPickError.invalidImage;
    case 'already_active':
      return PosterPickError.alreadyActive;
    default:
      return PosterPickError.unknown;
  }
}

/// A imagem não se conseguiu abrir (formato desconhecido ou ficheiro
/// estragado).
class PosterImageException implements Exception {
  const PosterImageException([this.cause]);

  final Object? cause;

  @override
  String toString() => 'PosterImageException($cause)';
}

/// Comprime o poster: no máximo [maxDimension] píxeis no lado maior (sem
/// aumentar imagens pequenas), orientação EXIF aplicada e JPEG com
/// [quality]. As zonas transparentes (PNG) ficam brancas.
///
/// Lança [PosterImageException] se [bytes] não for uma imagem.
Uint8List compressPosterImage(
  Uint8List bytes, {
  int maxDimension = posterMaxDimension,
  int quality = posterJpegQuality,
}) {
  img.Image? decoded;
  try {
    decoded = img.decodeImage(bytes);
  } catch (e) {
    throw PosterImageException(e);
  }
  if (decoded == null) throw const PosterImageException();

  var image = img.bakeOrientation(decoded);

  final longest = math.max(image.width, image.height);
  if (longest > maxDimension) {
    image = image.width >= image.height
        ? img.copyResize(
            image,
            width: maxDimension,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            image,
            height: maxDimension,
            interpolation: img.Interpolation.average,
          );
  }

  if (image.hasAlpha) {
    final background = img.Image(width: image.width, height: image.height);
    img.fill(background, color: img.ColorRgb8(255, 255, 255));
    image = img.compositeImage(background, image);
  }

  return img.encodeJpg(image, quality: quality);
}

/// Resultado de escolher um poster: a imagem já comprimida ou o erro.
class PosterPickResult {
  const PosterPickResult.success(Uint8List this.bytes) : error = null;
  const PosterPickResult.failure(PosterPickError this.error) : bytes = null;

  final Uint8List? bytes;
  final PosterPickError? error;
}

/// Tira uma foto ou escolhe uma imagem da galeria (`image_picker`) e
/// comprime-a ([compressPosterImage]) fora da thread da interface.
///
/// Há uma só instância na app (registada no `MultiProvider`), para que o
/// `AuthGate` saiba, por [isPicking], que a app foi para segundo plano por
/// causa da câmara ou da galeria e não peça a biometria ao voltar.
class PosterPickerService {
  PosterPickerService({ImagePicker? picker})
    : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;
  bool _isPicking = false;

  /// `true` enquanto a câmara ou a galeria estão abertas.
  bool get isPicking => _isPicking;

  Future<PosterPickResult> pick(PosterSource source) async {
    if (_isPicking) {
      return const PosterPickResult.failure(PosterPickError.alreadyActive);
    }
    _isPicking = true;
    XFile? file;
    try {
      file = await _picker.pickImage(
        source: source == PosterSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: posterPickMaxDimension,
        maxHeight: posterPickMaxDimension,
        requestFullMetadata: false,
      );
    } on PlatformException catch (e) {
      print(
        'PosterPickerService Erro (${source.name}): ${e.code} ${e.message}',
      );
      return PosterPickResult.failure(posterPickErrorForCode(e.code));
    } catch (e) {
      print('PosterPickerService Erro (${source.name}): $e');
      return const PosterPickResult.failure(PosterPickError.unknown);
    } finally {
      _isPicking = false;
    }

    if (file == null) {
      return const PosterPickResult.failure(PosterPickError.cancelled);
    }
    return _prepare(file);
  }

  /// No Android, a app pode ser fechada pelo sistema enquanto a câmara está
  /// aberta. Ao voltar, a foto tirada fica disponível aqui (uma só vez).
  /// Devolve `null` se não houver nada para recuperar.
  Future<PosterPickResult?> recoverLostPhoto() async {
    try {
      final response = await _picker.retrieveLostData();
      if (response.isEmpty) return null;
      final file = response.file;
      if (file != null) return await _prepare(file);
      final code = response.exception?.code;
      return PosterPickResult.failure(
        code == null ? PosterPickError.unknown : posterPickErrorForCode(code),
      );
    } catch (e) {
      // Só existe no Android; noutras plataformas não há nada a recuperar.
      print('PosterPickerService: retrieveLostData indisponível ($e).');
      return null;
    }
  }

  Future<PosterPickResult> _prepare(XFile file) async {
    try {
      final bytes = await file.readAsBytes();
      final compressed = await Isolate.run(() => compressPosterImage(bytes));
      print(
        'PosterPickerService: Poster comprimido de ${bytes.length} para '
        '${compressed.length} bytes.',
      );
      return PosterPickResult.success(compressed);
    } catch (e) {
      print('PosterPickerService Erro (preparar imagem): $e');
      return const PosterPickResult.failure(PosterPickError.invalidImage);
    }
  }
}
