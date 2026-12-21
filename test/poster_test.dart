import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart' show FieldValue;
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:movie_tracker_app/models/movie.dart';
import 'package:movie_tracker_app/services/firestore_service.dart';
import 'package:movie_tracker_app/services/poster_picker_service.dart';
import 'package:movie_tracker_app/services/storage_service.dart';
import 'package:movie_tracker_app/utils/error_messages.dart';

const uid = 'user123';

Movie movie({String id = 'm1', String? posterUrl, String? posterPath}) => Movie(
  id: id,
  title: 'Inception',
  director: 'Christopher Nolan',
  genre: 'Ação',
  duration: 148,
  status: 'Visto',
  rating: 4.5,
  posterUrl: posterUrl,
  posterPath: posterPath,
);

/// Imagem de teste ([width] x [height]) codificada em PNG.
Uint8List png(int width, int height, {bool transparent = false}) {
  final image = img.Image(
    width: width,
    height: height,
    numChannels: transparent ? 4 : 3,
  );
  img.fill(
    image,
    color: transparent
        ? img.ColorRgba8(0, 0, 0, 0)
        : img.ColorRgb8(200, 30, 30),
  );
  return img.encodePng(image);
}

bool isJpeg(Uint8List bytes) =>
    bytes.length > 3 &&
    bytes[0] == 0xFF &&
    bytes[1] == 0xD8 &&
    bytes[2] == 0xFF;

void main() {
  group('Caminho do poster no Storage', () {
    test('users/{uid}/posters/{movieId}_{n}.jpg', () {
      expect(
        posterStoragePath(uid, 'abc', 1734789000000),
        'users/user123/posters/abc_1734789000000.jpg',
      );
    });

    test('cada upload tem um nome novo (trocar não escreve por cima)', () {
      expect(
        posterStoragePath(uid, 'abc', 1),
        isNot(posterStoragePath(uid, 'abc', 2)),
      );
    });

    test('isPosterPathOf aceita só posters da pasta do utilizador', () {
      expect(isPosterPathOf(uid, posterStoragePath(uid, 'abc', 1)), isTrue);
      expect(isPosterPathOf(uid, 'users/outro/posters/abc_1.jpg'), isFalse);
      expect(isPosterPathOf(uid, 'users/user123/posters/'), isFalse);
      expect(isPosterPathOf(uid, 'users/user123/posters/a/b.jpg'), isFalse);
      expect(isPosterPathOf(uid, 'users/user123/posters/../x.jpg'), isFalse);
      expect(isPosterPathOf(uid, 'users/user123/movies/abc.jpg'), isFalse);
      expect(isPosterPathOf(uid, null), isFalse);
      expect(isPosterPathOf('', 'users//posters/abc_1.jpg'), isFalse);
    });
  });

  group('PosterCleanup: o que apagar', () {
    final oldPath = posterStoragePath(uid, 'm1', 1);
    final newPath = posterStoragePath(uid, 'm1', 2);

    test('trocar o poster apaga o antigo (depois de gravar), nunca o novo', () {
      expect(
        PosterCleanup.afterSave(uid: uid, oldPath: oldPath, newPath: newPath),
        [oldPath],
      );
    });

    test('primeiro poster: não há nada para apagar', () {
      expect(PosterCleanup.afterSave(uid: uid, newPath: newPath), isEmpty);
    });

    test('remover o poster apaga o antigo', () {
      expect(
        PosterCleanup.afterSave(uid: uid, oldPath: oldPath, removed: true),
        [oldPath],
      );
      expect(PosterCleanup.afterSave(uid: uid, removed: true), isEmpty);
    });

    test('guardar sem mexer no poster não apaga nada', () {
      expect(PosterCleanup.afterSave(uid: uid, oldPath: oldPath), isEmpty);
      expect(PosterCleanup.afterSave(uid: uid), isEmpty);
    });

    test('o mesmo caminho nunca é apagado', () {
      expect(
        PosterCleanup.afterSave(uid: uid, oldPath: oldPath, newPath: oldPath),
        isEmpty,
      );
    });

    test('gravar falhou: apaga o poster acabado de enviar, não o antigo', () {
      expect(PosterCleanup.afterFailedSave(uid: uid, newPath: newPath), [
        newPath,
      ]);
      expect(PosterCleanup.afterFailedSave(uid: uid), isEmpty);
    });

    test('apagar o filme apaga o poster dele', () {
      expect(PosterCleanup.afterDelete(uid: uid, posterPath: oldPath), [
        oldPath,
      ]);
      expect(PosterCleanup.afterDelete(uid: uid), isEmpty);
    });

    test('nunca apaga ficheiros fora da pasta do utilizador', () {
      const other = 'users/outro/posters/m1_1.jpg';
      expect(
        PosterCleanup.afterSave(uid: uid, oldPath: other, newPath: newPath),
        isEmpty,
      );
      expect(PosterCleanup.afterFailedSave(uid: uid, newPath: other), isEmpty);
      expect(PosterCleanup.afterDelete(uid: uid, posterPath: other), isEmpty);
    });
  });

  group('Movie com e sem poster', () {
    final oldDocument = {
      'title': 'Parasitas',
      'director': 'Bong Joon-ho',
      'genre': 'Thriller',
      'duration': 132,
      'status': 'A ver',
      'rating': 5.0,
      'notes': '',
    };

    test(
      'um filme antigo (sem poster) continua a ser lido e escrito igual',
      () {
        final m = Movie.fromFirestore(oldDocument, 'id-1');
        expect(m.posterUrl, isNull);
        expect(m.posterPath, isNull);
        expect(m.hasPoster, isFalse);
        // Não acrescenta campos novos ao documento.
        expect(m.toFirestore(), oldDocument);
      },
    );

    test('lê e escreve posterUrl e posterPath', () {
      final data = {
        ...oldDocument,
        'posterUrl': 'https://example.com/p.jpg',
        'posterPath': 'users/u/posters/id-1_1.jpg',
      };
      final m = Movie.fromFirestore(data, 'id-1');
      expect(m.posterUrl, 'https://example.com/p.jpg');
      expect(m.posterPath, 'users/u/posters/id-1_1.jpg');
      expect(m.hasPoster, isTrue);
      expect(m.toFirestore(), data);
    });

    test('valores inválidos ou vazios contam como sem poster', () {
      final m = Movie.fromFirestore({
        ...oldDocument,
        'posterUrl': 42,
        'posterPath': '',
      }, 'x');
      expect(m.posterUrl, isNull);
      expect(m.posterPath, isNull);
      expect(m.hasPoster, isFalse);
    });

    test('copyWith troca o ID e mantém, troca ou remove o poster', () {
      final m = movie(id: '', posterUrl: 'u1', posterPath: 'p1');
      final withId = m.copyWith(id: 'novo');
      expect(withId.id, 'novo');
      expect(withId.posterUrl, 'u1');
      expect(withId.title, m.title);

      final replaced = m.copyWith(posterUrl: 'u2', posterPath: 'p2');
      expect((replaced.posterUrl, replaced.posterPath), ('u2', 'p2'));

      final removed = m.copyWith(removePoster: true);
      expect(removed.posterUrl, isNull);
      expect(removed.posterPath, isNull);
      expect(removed.id, m.id);
    });

    test('editar sem poster apaga os campos do poster no Firestore', () {
      final data = movieUpdateData(movie());
      expect(data['posterUrl'], isA<FieldValue>());
      expect(data['posterPath'], isA<FieldValue>());
      expect(data['title'], 'Inception');
    });

    test('editar com poster escreve os dois campos', () {
      final data = movieUpdateData(movie(posterUrl: 'u', posterPath: 'p'));
      expect(data['posterUrl'], 'u');
      expect(data['posterPath'], 'p');
    });
  });

  group('compressPosterImage', () {
    test('reduz o lado maior para 1024 px e mantém a proporção', () {
      final landscape = img.decodeJpg(compressPosterImage(png(3000, 1500)))!;
      expect((landscape.width, landscape.height), (1024, 512));

      final portrait = img.decodeJpg(compressPosterImage(png(1000, 2000)))!;
      expect((portrait.width, portrait.height), (512, 1024));
    });

    test('não aumenta imagens pequenas', () {
      final small = img.decodeJpg(compressPosterImage(png(300, 200)))!;
      expect((small.width, small.height), (300, 200));
    });

    test('o resultado é sempre JPEG', () {
      expect(isJpeg(compressPosterImage(png(50, 50))), isTrue);
    });

    test('a qualidade é configurável (80 por omissão)', () {
      // Uma imagem com ruído, para a qualidade fazer diferença no tamanho.
      final noisy = img.Image(width: 400, height: 600);
      for (final pixel in noisy) {
        pixel
          ..r = (pixel.x * 37 + pixel.y * 11) % 256
          ..g = (pixel.x * 13 ^ pixel.y * 7) % 256
          ..b = (pixel.x * pixel.y) % 256;
      }
      final bytes = img.encodePng(noisy);
      final q80 = compressPosterImage(bytes);
      final q30 = compressPosterImage(bytes, quality: 30);
      final q100 = compressPosterImage(bytes, quality: 100);
      expect(q30.length, lessThan(q80.length));
      expect(q80.length, lessThan(q100.length));
    });

    test('zonas transparentes ficam brancas', () {
      final result = img.decodeJpg(
        compressPosterImage(png(20, 20, transparent: true)),
      )!;
      final pixel = result.getPixel(10, 10);
      expect(pixel.r, greaterThan(240));
      expect(pixel.g, greaterThan(240));
      expect(pixel.b, greaterThan(240));
    });

    test('bytes que não são uma imagem dão PosterImageException', () {
      expect(
        () => compressPosterImage(Uint8List.fromList([1, 2, 3, 4])),
        throwsA(isA<PosterImageException>()),
      );
      expect(
        () => compressPosterImage(Uint8List(0)),
        throwsA(isA<PosterImageException>()),
      );
    });
  });

  group('Erros do poster', () {
    test('códigos do image_picker', () {
      expect(
        posterPickErrorForCode('camera_access_denied'),
        PosterPickError.cameraPermissionDenied,
      );
      expect(
        posterPickErrorForCode('photo_access_denied'),
        PosterPickError.galleryPermissionDenied,
      );
      expect(
        posterPickErrorForCode('no_available_camera'),
        PosterPickError.cameraUnavailable,
      );
      expect(
        posterPickErrorForCode('invalid_image'),
        PosterPickError.invalidImage,
      );
      expect(
        posterPickErrorForCode('already_active'),
        PosterPickError.alreadyActive,
      );
      expect(posterPickErrorForCode('xpto'), PosterPickError.unknown);
    });

    test('códigos do Storage', () {
      expect(
        posterUploadErrorForCode('retry-limit-exceeded'),
        PosterUploadError.noConnection,
      );
      expect(
        posterUploadErrorForCode('unauthorized'),
        PosterUploadError.unauthorized,
      );
      expect(
        posterUploadErrorForCode('quota-exceeded'),
        PosterUploadError.quotaExceeded,
      );
      expect(posterUploadErrorForCode('canceled'), PosterUploadError.canceled);
      expect(posterUploadErrorForCode('xpto'), PosterUploadError.unknown);
    });

    test('cada erro tem uma mensagem diferente, em português', () {
      final pick = PosterPickError.values.map(posterPickErrorMessage).toSet();
      expect(pick, hasLength(PosterPickError.values.length));
      final upload = PosterUploadError.values
          .map(posterUploadErrorMessage)
          .toSet();
      expect(upload, hasLength(PosterUploadError.values.length));
      expect(
        posterUploadErrorMessage(PosterUploadError.noConnection),
        contains('Sem ligação à Internet'),
      );
      expect(
        posterPickErrorMessage(PosterPickError.cameraPermissionDenied),
        contains('permissão'),
      );
    });
  });
}
