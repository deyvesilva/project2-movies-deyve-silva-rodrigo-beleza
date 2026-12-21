import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';

import '../utils/constants.dart';

/// Caminho de um poster no Storage: `users/{uid}/posters/{movieId}_{n}.jpg`.
///
/// [version] (o instante do upload, em milissegundos) dá um nome novo a cada
/// upload: trocar o poster não escreve por cima do antigo, que só é apagado
/// depois de o filme estar gravado com o novo.
String posterStoragePath(String uid, String movieId, int version) =>
    'users/$uid/posters/${movieId}_$version.jpg';

/// `true` se [path] é um poster da pasta de [uid]. A app só apaga ficheiros
/// que passem esta verificação.
bool isPosterPathOf(String uid, String? path) {
  if (path == null || uid.isEmpty) return false;
  final prefix = 'users/$uid/posters/';
  return path.startsWith(prefix) &&
      path.length > prefix.length &&
      !path.substring(prefix.length).contains('/') &&
      !path.contains('..');
}

/// Que posters apagar em cada situação, sem deixar ficheiros órfãos. Só
/// decide: quem apaga é o `DataProvider`, com o [StorageService].
class PosterCleanup {
  const PosterCleanup._();

  /// O filme ficou gravado (ou pendente, sem rede). Apaga o poster antigo se
  /// foi trocado por [newPath] ou removido ([removed]); nunca o novo.
  static List<String> afterSave({
    required String uid,
    String? oldPath,
    String? newPath,
    bool removed = false,
  }) {
    if (oldPath == null || oldPath == newPath) return const [];
    if (newPath == null && !removed) return const [];
    return _own(uid, [oldPath]);
  }

  /// Gravar o filme falhou depois do upload: apaga o ficheiro novo, que não
  /// ficou ligado a nenhum filme. O antigo fica (o filme ainda o usa).
  static List<String> afterFailedSave({required String uid, String? newPath}) =>
      newPath == null ? const [] : _own(uid, [newPath]);

  /// O filme foi apagado: apaga o poster dele, se tiver.
  static List<String> afterDelete({required String uid, String? posterPath}) =>
      posterPath == null ? const [] : _own(uid, [posterPath]);

  static List<String> _own(String uid, List<String> paths) =>
      paths.where((path) => isPosterPathOf(uid, path)).toList();
}

/// Porque é que o upload do poster falhou.
enum PosterUploadError {
  /// Sem ligação à Internet (ou o Storage não respondeu a tempo).
  noConnection,

  /// As regras do Storage recusaram (sessão terminada ou ficheiro inválido).
  unauthorized,

  /// Sem espaço disponível no Storage do projeto.
  quotaExceeded,

  /// O upload foi cancelado.
  canceled,

  /// Outro erro.
  unknown,
}

/// Converte o código de uma [FirebaseException] do Storage.
PosterUploadError posterUploadErrorForCode(String code) {
  switch (code) {
    case 'retry-limit-exceeded':
    case 'network-request-failed':
    case 'unavailable':
      return PosterUploadError.noConnection;
    case 'unauthorized':
    case 'unauthenticated':
    case 'permission-denied':
      return PosterUploadError.unauthorized;
    case 'quota-exceeded':
      return PosterUploadError.quotaExceeded;
    case 'canceled':
    case 'cancelled':
      return PosterUploadError.canceled;
    default:
      return PosterUploadError.unknown;
  }
}

class PosterUploadException implements Exception {
  const PosterUploadException(this.error, [this.cause]);

  final PosterUploadError error;
  final Object? cause;

  @override
  String toString() => 'PosterUploadException(${error.name}: $cause)';
}

/// Poster guardado no Storage.
class StoredPoster {
  const StoredPoster({required this.url, required this.path});

  final String url;
  final String path;
}

/// Posters de um utilizador no Firebase Storage (`users/{uid}/posters/`).
///
/// Cada instância trabalha só com o [uid] que recebe, tal como o
/// `FirestoreService`.
class StorageService {
  StorageService(
    this.uid, {
    FirebaseStorage? storage,
    Future<bool> Function()? hasConnection,
    int Function()? version,
  }) : _storage = storage ?? FirebaseStorage.instance,
       _hasConnection = hasConnection ?? _lookupStorageHost,
       _version = version ?? (() => DateTime.now().millisecondsSinceEpoch) {
    // Sem rede, o Storage tentaria durante vários minutos: assim o erro
    // chega em [storageRetryTime].
    _storage.setMaxUploadRetryTime(storageRetryTime);
    _storage.setMaxOperationRetryTime(storageRetryTime);
  }

  final String uid;
  final FirebaseStorage _storage;
  final Future<bool> Function() _hasConnection;
  final int Function() _version;

  /// Confirma se o servidor do Storage está acessível (DNS), para avisar
  /// logo que não há rede em vez de esperar pelas novas tentativas.
  static Future<bool> _lookupStorageHost() async {
    try {
      final result = await InternetAddress.lookup(
        'firebasestorage.googleapis.com',
      ).timeout(storageConnectionCheckTimeout);
      return result.isNotEmpty;
    } on SocketException {
      return false;
    } on TimeoutException {
      return false;
    }
  }

  /// Envia [jpegBytes] para `users/{uid}/posters/{movieId}_{n}.jpg` e
  /// devolve o link e o caminho. [onProgress] recebe o progresso (0 a 1)
  /// a partir dos `snapshotEvents` do upload.
  ///
  /// Lança [PosterUploadException] se falhar.
  Future<StoredPoster> uploadPoster({
    required String movieId,
    required Uint8List jpegBytes,
    void Function(double progress)? onProgress,
  }) async {
    if (!await _hasConnection()) {
      throw const PosterUploadException(PosterUploadError.noConnection);
    }

    final path = posterStoragePath(uid, movieId, _version());
    final ref = _storage.ref(path);
    final task = ref.putData(
      jpegBytes,
      SettableMetadata(contentType: 'image/jpeg'),
    );
    final subscription = task.snapshotEvents.listen(
      (snapshot) {
        final total = snapshot.totalBytes;
        if (total > 0) onProgress?.call(snapshot.bytesTransferred / total);
      },
      // Os erros chegam também pelo await abaixo.
      onError: (_) {},
    );

    try {
      await task;
    } catch (e) {
      print('StorageService Erro (upload $path): $e');
      throw _uploadException(e);
    } finally {
      await subscription.cancel();
    }
    onProgress?.call(1);
    print('StorageService: Poster enviado para $path.');

    try {
      return StoredPoster(url: await ref.getDownloadURL(), path: path);
    } catch (e) {
      print('StorageService Erro (link de $path): $e');
      // O ficheiro ficou guardado, mas sem link não serve: não fica órfão.
      await deletePoster(path);
      throw _uploadException(e);
    }
  }

  static PosterUploadException _uploadException(Object e) =>
      PosterUploadException(
        e is FirebaseException
            ? posterUploadErrorForCode(e.code)
            : PosterUploadError.unknown,
        e,
      );

  /// Apaga o poster em [path]. Nunca lança: uma falha (por exemplo, sem
  /// rede) fica registada e o ficheiro fica órfão, sem impedir a operação
  /// principal. Devolve `true` se o ficheiro já não existe.
  Future<bool> deletePoster(String path) async {
    if (!isPosterPathOf(uid, path)) {
      print('StorageService: $path não é um poster de $uid, não apagado.');
      return false;
    }
    try {
      await _storage.ref(path).delete();
      print('StorageService: Poster $path apagado.');
      return true;
    } on FirebaseException catch (e) {
      if (e.code == 'object-not-found') return true;
      print('StorageService Erro (apagar $path): ${e.code} ${e.message}');
      return false;
    } catch (e) {
      print('StorageService Erro (apagar $path): $e');
      return false;
    }
  }
}
