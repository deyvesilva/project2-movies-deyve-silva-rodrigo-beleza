# Movie Tracker 🎬

## 1. Visão geral

O Movie Tracker é uma aplicação Android, feita em Flutter, para gerir uma
biblioteca pessoal de filmes. Foi desenvolvida no Projeto 2 da unidade
curricular Sistemas Móveis Empresariais, na Universidade Lusófona.

Para usar a app é preciso iniciar sessão com o Firebase Authentication, com
email e password ou com uma conta Google. O registo envia um email de
verificação e o ecrã de entrada permite recuperar a password. Cada utilizador
tem a sua própria biblioteca no Cloud Firestore, atualizada em tempo real e
protegida por regras de segurança: ninguém vê os filmes de outra conta.

Cada filme guarda o título, o realizador, o género, a duração, o estado
(Quero ver, A ver ou Visto), uma avaliação de 0 a 5 estrelas e notas
pessoais. A lista ordena-se pela avaliação e filtra-se por estado, e uma só
ação marca todos os filmes como vistos. Cada filme pode ter um poster, tirado
com a câmara ou escolhido da galeria, comprimido no próprio telemóvel e
guardado no Firebase Storage.

A API pública ZenQuotes mostra a citação do dia no ecrã principal e permite
acrescentar citações às notas dos filmes, com cache local e funcionamento sem
rede. Nas definições escolhe-se o tema claro, escuro ou o do sistema, a
ordenação por omissão da lista e o bloqueio da app com impressão digital ou
rosto.

As alterações feitas sem ligação ficam guardadas no dispositivo e são
sincronizadas quando a rede voltar. Os erros aparecem com mensagens claras em
português, sem texto técnico, e a app inclui testes automáticos à lógica que
não depende do telemóvel.

Vídeo de demonstração: https://youtu.be/WNmrO5yLM1Y

### Galeria

| | |
|---|---|
| ![Ecrã de entrada](docs/screenshots/01-login.png)<br>**Entrar:** email e password, Google e recuperação de password | ![Criar conta](docs/screenshots/02-registo.png)<br>**Criar conta:** registo com email de verificação |
| ![Lista de filmes](docs/screenshots/03-lista-filmes.png)<br>**Biblioteca:** citação do dia e filmes ordenados pela avaliação | ![Filtro por estado](docs/screenshots/04-filtro-estado.png)<br>**Filtro:** só os filmes num estado |
| ![Adicionar filme com poster](docs/screenshots/05-adicionar-com-poster.png)<br>**Adicionar filme:** poster da câmara ou da galeria | ![Detalhes do filme](docs/screenshots/06-detalhes.png)<br>**Detalhes:** poster e dados do filme |
| ![Citações](docs/screenshots/07-citacoes.png)<br>**Citações:** lote da ZenQuotes, para ver ou inserir nas notas | ![Perfil](docs/screenshots/08-perfil.png)<br>**Perfil:** dados da conta e terminar sessão |
| ![Definições em modo escuro](docs/screenshots/09-definicoes-modo-escuro.png)<br>**Definições:** tema, ordenação e biometria (modo escuro) | ![Bloqueio biométrico](docs/screenshots/10-bloqueio-biometrico.png)<br>**Bloqueio:** impressão digital ou rosto para entrar |

## 2. Funcionalidades

### Requisitos do enunciado

**Autenticação (Firebase Authentication)**

- Login com **email e password** e com **conta Google** (`google_sign_in` 7).
- Registo com confirmação da password (mínimo de 6 caracteres) e **email de
  verificação**, que não impede a entrada na app. O perfil mostra se o email
  já foi verificado.
- **Recuperação de password** ("Esqueceste-te da password?"). A mensagem não
  revela se o email tem conta.
- **Terminar sessão** no perfil (e no ecrã de bloqueio).
- Um `StreamBuilder` sobre `authStateChanges` (`AuthGate`, em `main.dart`)
  mostra o login ou o ecrã principal. Ao mudar de utilizador, fecha os ecrãs
  da sessão anterior.

**Cloud Firestore em tempo real**

- Filmes por utilizador em `users/{uid}/movies`, lidos com `snapshots()`: a
  lista atualiza-se sozinha, também se o filme mudar noutro dispositivo.
- Criar, editar (com confirmação) e apagar (com confirmação) filmes.
- **Ordenação** pela avaliação (botão ★ para alternar) e **filtro por
  estado** (Todos, Quero ver, A ver, Visto), feitos na consulta do Firestore
  (`orderBy`, `where`) e limitados a 50 filmes.
- **Batch write**: "Marcar todos como vistos" (em grupos de 500 operações) e
  o contador `movieCount`, atualizado no mesmo batch que adiciona ou apaga.
- **Transaction**: criação de `users/{uid}` no primeiro login.
- **Sem rede**: as escritas têm um tempo limite de 8 segundos. Se o servidor
  não responder, a alteração fica pendente no dispositivo e a app avisa que
  será sincronizada.

**Firebase Storage**

- Poster de cada filme em `users/{uid}/posters/{movieId}_{n}.jpg`, com barra
  de progresso do upload.
- Comprimido antes de enviar: no máximo 1024 px no lado maior, JPEG com
  qualidade 80.
- Sem ficheiros órfãos: o poster é apagado com o filme, o antigo só é
  apagado depois de o novo estar gravado, e um upload cujo filme não chegou a
  ser gravado também é apagado.

**Funcionalidades nativas**

- **Câmara e galeria** (`image_picker`): "Tirar foto" e "Escolher da
  galeria", com mensagens para permissão recusada, câmara indisponível,
  cancelamento e imagem inválida.
- **Biometria** (`local_auth`): impressão digital ou rosto, usando o
  `BiometricPrompt` do Android (ver Extras).

**API externa (ZenQuotes)**

- Citação do dia no ecrã principal, citação aleatória (↻), lote de 50
  citações num ecrã próprio e inserção de citações nas notas dos filmes.
  Detalhes na [secção 6](#6-documentação-da-api-zenquotes).

**Gestão de estado com Provider**

- Quatro providers: `AuthProvider`, `DataProvider`, `QuoteProvider` e
  `SettingsProvider` (ver [secção 3](#3-arquitetura)).

**Arquitetura**

- Camadas separadas: ecrãs e widgets (UI), providers (estado), services
  (Firebase, API e plugins) e modelos.

### Extras

- **Modo escuro**: tema Sistema, Claro ou Escuro, gerado com
  `ColorScheme.fromSeed` (Material 3). O tema guardado é lido antes do
  primeiro frame, por isso a app não abre com o tema errado. As cores de texto
  e fundo vêm do tema, com contraste de pelo menos 4,5:1 verificado nos testes.
- **Bloqueio com biometria**: opção nas definições. Para a ligar é preciso
  confirmar a biometria uma vez. Com ela ligada, a app pede a biometria ao
  abrir e ao voltar depois de mais de 30 segundos em segundo plano. Terminar
  sessão desliga a opção neste dispositivo.
- **Cache local**:
  - citações em `shared_preferences` (citação do dia até o dia mudar, lote
    durante 24 horas), com reserva sem rede;
  - definições do dispositivo (tema, ordenação por omissão e biometria) em
    `shared_preferences`;
  - cache do próprio Firestore, que guarda as escritas feitas sem rede.
- **Ordenação por omissão** configurável nas definições.

## 3. Arquitetura

### Estrutura de pastas (`lib/`)

```
lib/
├── main.dart              # Firebase, definições, Providers, tema e AuthGate (login, ecrã principal e bloqueio)
├── firebase_options.dart  # Configuração do Firebase gerada pelo FlutterFire CLI (só Android)
├── models/                # Classes de dados
│   ├── movie.dart         #   Movie: conversão de/para Firestore (com poster opcional)
│   └── quote.dart         #   Quote: leitura do JSON da ZenQuotes
├── providers/             # Estado da app (ChangeNotifier)
│   ├── auth_provider.dart
│   ├── data_provider.dart
│   ├── quote_provider.dart
│   └── settings_provider.dart
├── screens/               # Ecrãs completos, um por pasta
│   ├── auth/              #   login, registo e ecrã de bloqueio
│   ├── detail/            #   detalhes do filme
│   ├── form/              #   adicionar e editar filme (com poster)
│   ├── home/              #   biblioteca (ecrã principal)
│   ├── profile/           #   dados da conta
│   ├── quotes/            #   lote de citações
│   └── settings/          #   tema, ordenação e biometria
├── services/              # Acesso a Firebase, API e plugins, sem interface
│   ├── api_service.dart             # Pedidos à ZenQuotes
│   ├── app_lock.dart                # Quando bloquear a app (sem depender do hardware)
│   ├── auth_service.dart            # Firebase Auth e Google Sign-In
│   ├── biometric_service.dart       # local_auth
│   ├── firestore_service.dart       # users/{uid} e users/{uid}/movies
│   ├── poster_picker_service.dart   # image_picker e compressão (package image)
│   ├── quote_cache.dart             # Cache das citações
│   ├── rate_limiter.dart            # Limite de 5 pedidos por 30 s
│   └── storage_service.dart         # Posters no Storage e o que apagar
├── utils/                 # Constantes, tema, mensagens de erro e validações
│   ├── app_theme.dart
│   ├── constants.dart
│   ├── error_messages.dart
│   └── validators.dart
└── widgets/
    ├── common/            # Widgets sem ligação aos filmes (faixa da citação, SnackBars)
    └── specific/          # Widgets dos filmes (cartão da lista, poster)
```

- **`models/`**: só dados e conversões. `Movie.fromFirestore` aceita
  documentos antigos sem poster.
- **`providers/`**: guardam o estado, chamam os services e avisam a interface
  com `notifyListeners`.
- **`screens/`**: um ecrã por pasta. Leem o estado com `context.watch` e
  pedem ações aos providers com `context.read`.
- **`services/`**: falam com o Firebase, a ZenQuotes e os plugins nativos, e
  lançam as exceções originais.
- **`utils/`**: valores fixos (tempos limite, limites, géneros e estados),
  temas claro e escuro, conversão de erros em mensagens em português e
  validações dos formulários.
- **`widgets/`**: peças reutilizadas por vários ecrãs.

### Providers e services partilhados

Registados num `MultiProvider` em `main.dart`:

| Classe | Tipo | O que faz | Usa |
|--------|------|-----------|-----|
| `AuthProvider` | `ChangeNotifier` | Utilizador atual, login, registo, recuperação de password, terminar sessão, estado de carregamento e mensagens de erro | `AuthService` |
| `DataProvider` | `ChangeNotifier` | Filmes do utilizador atual: streams da lista e do contador, filtro, ordenação, guardar e apagar (com poster), progresso do upload | `FirestoreService`, `StorageService` |
| `QuoteProvider` | `ChangeNotifier` | Citação do dia, citação aleatória e lote, com cache e reserva sem rede | `ApiService`, `QuoteCache` |
| `SettingsProvider` | `ChangeNotifier` | Tema, ordenação por omissão e bloqueio com biometria, guardados no dispositivo | `shared_preferences` |
| `BiometricService` | `Provider` (uma instância) | Disponibilidade da biometria e pedido de autenticação; `isAuthenticating` diz ao `AuthGate` que a app saiu para o diálogo do sistema | `local_auth` |
| `PosterPickerService` | `Provider` (uma instância) | Câmara, galeria e compressão; `isPicking` evita que o regresso da câmara dispare o bloqueio | `image_picker`, `image` |

O `DataProvider` ouve o `authStateChanges` do Firebase Auth: quando o
utilizador muda, cria um `FirestoreService` e um `StorageService` novos para
esse `uid`, e nunca mostra filmes da sessão anterior. Também ouve o
`SettingsProvider`, para aplicar a ordenação por omissão.

### Fluxo de dados

```mermaid
flowchart LR
    UI["Ecrãs e widgets"] -- "context.read: ações" --> P["Providers"]
    P -- "notifyListeners / Streams" --> UI
    P --> S["Services"]
    S --> AUTH["Firebase Auth"]
    S --> FS["Cloud Firestore"]
    S --> ST["Firebase Storage"]
    S --> ZQ["API ZenQuotes"]
    S --> SP["shared_preferences"]
    S --> NAT["local_auth / image_picker"]
    FS -- "snapshots em tempo real" --> S
```

Exemplo, adicionar um filme com poster:

1. O formulário (`AddEditScreen`) valida os campos e chama
   `DataProvider.saveMovie`.
2. O `DataProvider` pede um ID novo ao `FirestoreService`, envia o poster com
   o `StorageService` (o progresso aparece numa barra) e grava o filme com o
   `FirestoreService`.
3. O Firestore emite a lista nova pelo `snapshots()`. O `StreamBuilder` do
   ecrã principal mostra o filme, sem nenhuma chamada extra.

### Modelo de dados do Firestore

```
users/{uid}                      documento do utilizador
└── movies/{movieId}             filmes desse utilizador
```

**`users/{uid}`**

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `email` | string | Email da conta (atualizado em cada login) |
| `provider` | string | `google.com` ou `password` (atualizado em cada login) |
| `createdAt` | timestamp | Gravado só da primeira vez |
| `movieCount` | number | Número de filmes, com `FieldValue.increment` |

Criado no primeiro login numa **transaction**
(`FirestoreService.ensureUserDocument`), que lê o documento antes de
escrever: `createdAt` e `movieCount: 0` só são gravados se ainda não
existirem.

**`users/{uid}/movies/{movieId}`**

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `title` | string | Título (obrigatório) |
| `director` | string | Realizador (obrigatório) |
| `genre` | string | Género (Ação, Animação, Comédia, …) |
| `duration` | number | Duração em minutos (`0` se não for indicada) |
| `status` | string | `Quero ver`, `A ver` ou `Visto` |
| `rating` | number | Avaliação de 0.0 a 5.0 |
| `notes` | string | Notas pessoais |
| `posterUrl` | string (opcional) | Link de download do poster |
| `posterPath` | string (opcional) | Caminho do poster no Storage, usado para o apagar |

O ID do filme é gerado na app antes de gravar (`FirestoreService.newMovieId`),
para o poster poder ser enviado com esse ID no nome. Os filmes sem poster
não têm os campos `posterUrl` e `posterPath`.

**Storage:** `users/{uid}/posters/{movieId}_{n}.jpg`, em que `n` é o instante
do upload em milissegundos.

## 4. Instalação e configuração

### Pré-requisitos

- **Flutter 3.47.2** (canal stable), com **Dart 3.13.2**. O `pubspec.yaml`
  pede `sdk: ^3.13.2`.
- Android SDK e um emulador ou dispositivo Android. O `minSdk` é o valor por
  omissão do Flutter (24), que é também o que o `image_picker_android` e o
  `firebase_storage` pedem.
- JDK 17 (o `android/app/build.gradle.kts` compila para Java 17).
- Uma conta Google para criar o projeto Firebase.

A app só está configurada para **Android**. Noutras plataformas,
`DefaultFirebaseOptions` lança um `UnsupportedError` no arranque.

### 1. Clonar e instalar as dependências

```bash
git clone https://github.com/deyvesilva/project2-movies-deyve-silva-rodrigo-beleza.git
cd project2-movies-deyve-silva-rodrigo-beleza
flutter pub get
```

### 2. Criar o projeto Firebase

1. Na [consola do Firebase](https://console.firebase.google.com/), criar um
   projeto.
2. Ativar o **Cloud Firestore**.
3. Ativar o **Storage**. É preciso o plano Blaze (ver
   [secção 5](#5-configuração-do-firebase-e-regras-de-segurança)).
4. Em **Authentication → Sign-in method**, ativar **Email/Password** e
   **Google**.

### 3. Gerar a configuração com o FlutterFire CLI

```bash
dart pub global activate flutterfire_cli
flutterfire configure
```

Escolher o projeto criado e a plataforma **Android**. O comando gera
`lib/firebase_options.dart` e `android/app/google-services.json`, e atualiza
o `firebase.json`.

**Sobre estes ficheiros:** não estão no `.gitignore`. O
`lib/firebase_options.dart`, o `android/app/google-services.json` e o
`firebase.json` estão no repositório, configurados para o projeto
`movie-library-p2`. Contêm só **identificadores públicos de cliente** (ID do
projeto, ID da app, chave de API do Android e nome do bucket), que vão dentro
de qualquer APK e não dão acesso aos dados. A proteção dos dados está nas
regras de segurança e na autenticação. Quem usar outro projeto Firebase gera
os seus com `flutterfire configure`, que os substitui.

### 4. Registar o SHA-1 (login com Google)

O login com Google no Android exige que a impressão digital **SHA-1** do
certificado de assinatura esteja registada na app Android do Firebase.

```bash
cd android
./gradlew signingReport      # no Windows: gradlew.bat signingReport
```

Copiar o `SHA1` da variante `debug` para **Definições do projeto → As tuas
apps → app Android → Adicionar impressão digital** e voltar a descarregar o
`google-services.json` (ou correr `flutterfire configure` outra vez), para
incluir o cliente OAuth. O `google_sign_in` lê daí o client ID, por isso não
é preciso escrevê-lo no código.

O `gradlew` não está no repositório (o `android/.gitignore` exclui-o). Se não
existir, corre-se `flutter build apk --debug` uma vez para o Flutter o criar.

### 5. Publicar as regras e os índices

Ver a [secção 5](#5-configuração-do-firebase-e-regras-de-segurança): colar
as regras na consola ou usar a Firebase CLI:

```bash
firebase deploy --only firestore:rules,firestore:indexes,storage
```

### 6. Executar

```bash
flutter run          # correr a app no emulador ou dispositivo
flutter test         # correr os testes automáticos
flutter analyze      # análise estática
```

**Testar a biometria no emulador:** usar uma imagem com Google APIs ou Google
Play (API 28 ou superior). Registar uma impressão digital em **Definições →
Segurança** do emulador (pede primeiro um PIN) e simular o toque em
**Extended controls → Fingerprint → Touch the sensor**, ou com
`adb -e emu finger touch 1`. Depois, na app: **Definições (⚙) → Bloquear a
app com biometria**.

## 5. Configuração do Firebase e regras de segurança

As regras estão em `firebase_rules/` e o `firebase.json` aponta para elas e
para `firestore.indexes.json`. Não são publicadas automaticamente pela app.

### Firestore (`firebase_rules/firestore.rules`)

```
rules_version = '2';
service cloud.firestore {
  match /databases/{database}/documents {

    function isOwner(userId) {
      return request.auth != null && request.auth.uid == userId;
    }

    function isOptionalString(data, field) {
      return !(field in data) || data[field] is string;
    }

    function isValidMovie(movie) {
      return movie.title is string
        && movie.title.trim().size() > 0
        && movie.rating is number
        && movie.rating >= 0
        && movie.rating <= 5
        && isOptionalString(movie, 'posterUrl')
        && isOptionalString(movie, 'posterPath');
    }

    match /users/{userId} {
      allow read, write: if isOwner(userId);

      match /movies/{movieId} {
        allow read, delete: if isOwner(userId);
        allow create, update: if isOwner(userId)
          && isValidMovie(request.resource.data);
      }
    }
  }
}
```

(Excerto sem os comentários do ficheiro.)

- `rules_version = '2'`: versão atual da linguagem de regras.
- `isOwner(userId)`: há sessão iniciada (`request.auth != null`) e o `uid`
  de quem pede é o mesmo do caminho.
- `isOptionalString`: um campo que não existe é aceite; se existir, tem de ser
  texto. Os filmes antigos, sem poster, continuam válidos.
- `isValidMovie`: `title` tem de ser texto e não pode ficar vazio depois de
  tirar os espaços (`trim().size() > 0`). `rating` tem de ser um número entre
  0 e 5. `posterUrl` e `posterPath` são opcionais, mas em texto.
- `match /users/{userId}`: só o dono lê e escreve o seu documento
  (`email`, `provider`, `createdAt`, `movieCount`).
- `match /movies/{movieId}`: só o dono lê e apaga. Criar e editar também
  exigem `isValidMovie` sobre `request.resource.data`, o documento como fica
  depois da escrita. Numa atualização parcial (por exemplo, "Marcar todos
  como vistos", que só muda `status`), a validação é feita ao documento
  completo.
- Tudo o que não está aqui é negado: qualquer outra coleção (incluindo a
  antiga coleção `movies` do Projeto 1) e qualquer pedido sem sessão.

**Porque não há wildcard recursivo.** Não se usa
`match /users/{userId}/{document=**}`. No Firestore, quando várias regras se
aplicam ao mesmo documento, basta uma permitir. Um wildcard recursivo com
`allow write: if isOwner(userId)` deixaria gravar filmes sem passar pelo
`isValidMovie`. Por isso cada coleção tem a sua regra.

### Storage (`firebase_rules/storage.rules`)

```
rules_version = '2';
service firebase.storage {
  match /b/{bucket}/o {

    function isOwner(userId) {
      return request.auth != null && request.auth.uid == userId;
    }

    match /users/{userId}/{allPaths=**} {
      allow read, delete: if isOwner(userId);
      allow create, update: if isOwner(userId)
        && request.resource.size <= 5 * 1024 * 1024
        && request.resource.contentType.matches('image/.*');
    }
  }
}
```

(Excerto sem os comentários do ficheiro.)

- `match /b/{bucket}/o`: todos os ficheiros do bucket.
- `match /users/{userId}/{allPaths=**}`: tudo dentro da pasta do utilizador,
  incluindo `users/{uid}/posters/`. Aqui o wildcard recursivo não traz o
  problema do Firestore, porque é a única regra do Storage.
- `allow read, delete: if isOwner(userId)`: só o dono vê e apaga os seus
  ficheiros. Apagar não tem limites de tipo nem de tamanho (não há ficheiro
  novo para verificar).
- `request.resource.size <= 5 * 1024 * 1024`: no máximo **5 MB** por ficheiro.
- `request.resource.contentType.matches('image/.*')`: só **imagens**. A app
  envia os posters como `image/jpeg`, já comprimidos (normalmente bem abaixo
  de 1 MB).

### Índices compostos do Firestore

O filtro por estado junta `where('status', isEqualTo: …)` com
`orderBy('rating')`. Um `where` num campo com `orderBy` noutro exige um
**índice composto**, um por cada sentido da ordenação. Estão em
`firestore.indexes.json`:

| Coleção | Campos | Usado em |
|---------|--------|----------|
| `movies` | `status` ascendente + `rating` **descendente** | Filtro por estado, melhor avaliação primeiro |
| `movies` | `status` ascendente + `rating` **ascendente** | Filtro por estado, pior avaliação primeiro |

As outras consultas (lista com o filtro **Todos** e "Marcar todos como
vistos") usam um só campo e o índice automático.

Como criar:

- **Firebase CLI:** `firebase deploy --only firestore:indexes`;
- **Consola:** **Firestore Database → Índices → Criar índice**, coleção
  `movies`, âmbito "Coleção", com os campos da tabela;
- ou abrir o link que o Firestore escreve no log quando a consulta falha.

Sem o índice, a lista filtrada mostra uma mensagem a dizer que a base de
dados ainda não está preparada para esta consulta (erro
`failed-precondition`).

### Storage: plano Blaze e região

- Desde setembro de 2024, criar um bucket do Cloud Storage for Firebase exige
  o plano **Blaze** (pagamento conforme o uso). Desde 3 de fevereiro de 2026,
  o mesmo vale para os buckets antigos. No plano Spark os pedidos ao Storage
  são recusados (erros 402 ou 403).
- O Blaze mantém uma utilização sem custo. Nos buckets
  `PROJECT_ID.firebasestorage.app` (o formato deste projeto:
  `movie-library-p2.firebasestorage.app`), essa utilização é de 5 GB
  guardados, 100 GB descarregados por mês, 5 mil operações de upload e 50 mil
  de download por mês.
- Esse nível sem custo **só existe nas regiões US-CENTRAL1, US-EAST1 e
  US-WEST1**. Por isso, ao criar o bucket deve escolher-se US-CENTRAL1 (ou uma
  das outras duas). A região **não pode ser mudada** depois de criar o bucket.
- Recomenda-se definir um alerta de orçamento na consola do Google Cloud.
  Com os posters comprimidos (normalmente bem abaixo de 1 MB), o uso de um
  projeto académico fica muito abaixo destes limites.

Valores da [página de preços do Firebase](https://firebase.google.com/pricing)
e das [perguntas frequentes sobre o Storage](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024),
consultadas em dezembro de 2026.

## 6. Documentação da API (ZenQuotes)

- **Site:** [https://zenquotes.io](https://zenquotes.io). Plano gratuito,
  sem chave, por isso não há segredos no código.
- **URL base:** `https://zenquotes.io/api`.
- **Código:** `lib/services/api_service.dart` (pedidos e erros),
  `lib/services/rate_limiter.dart` (limite de pedidos),
  `lib/services/quote_cache.dart` (cache) e
  `lib/providers/quote_provider.dart` (o que se mostra e quando se pede).

### Endpoints e onde são usados

Os três devolvem uma **lista JSON** de objetos com `q` (texto) e `a` (autor).
A app só usa `q` e `a`. Os outros campos (`h` = HTML, `i` = imagem do autor,
`c` = número de caracteres, `date`) são ignorados.

| Endpoint | Método no `ApiService` | Devolve | Onde é usado na app |
|----------|------------------------|---------|---------------------|
| `GET /api/today` | `fetchTodayQuote()` | A citação do dia | Faixa do ecrã principal, ao abrir a app (`QuoteProvider.init`) |
| `GET /api/random` | `fetchRandomQuote()` | Uma citação aleatória | Botão **Nova citação** (↻) na faixa |
| `GET /api/quotes` | `fetchQuotes()` | Um lote de 50 citações | Ecrã **Citações** (ver, copiar, "puxar para atualizar"), **Escolher outra** no formulário e reserva sem rede |

No formulário do filme, **Inserir citação nas notas** usa a citação que está
na faixa, sem novo pedido.

### Exemplos de respostas reais

Respostas reais de 16/12/2026, usadas nos testes (`test/quote_api_test.dart`).

`GET https://zenquotes.io/api/today`

```json
[{"q":"A dream you dream alone is only a dream. A dream you dream together is reality.","a":"Yoko Ono","i":"https:\/\/zenquotes.io\/img\/yoko-ono.jpg","h":"<blockquote>&ldquo;A dream you dream alone is only a dream. A dream you dream together is reality.&rdquo; &mdash; <footer>Yoko Ono<\/footer><\/blockquote>","date":"2026-12-16"}]
```

`GET https://zenquotes.io/api/random`

```json
[{"q":"Whatever your heart clings to and confides in, that is really your God.","a":"Martin Luther","h":"<blockquote>&ldquo;Whatever your heart clings to and confides in, that is really your God.&rdquo; &mdash; <footer>Martin Luther<\/footer><\/blockquote>"}]
```

`GET https://zenquotes.io/api/quotes`: excerto com os dois primeiros dos 50
elementos. A resposta completa está em `test/fixtures/zenquotes_quotes.json`.

```json
[{"q":"A pessimist is one who makes difficulties of his opportunities and an optimist is one who makes opportunities of his difficulties.","a":"Harry S. Truman","c":130,"h":"<blockquote>&ldquo;A pessimist is one who makes difficulties of his opportunities and an optimist is one who makes opportunities of his difficulties.&rdquo; &mdash; <footer>Harry S. Truman</footer></blockquote>"},
 {"q":"Well done is better than well said.","a":"Benjamin Franklin","c":35,"h":"<blockquote>&ldquo;Well done is better than well said.&rdquo; &mdash; <footer>Benjamin Franklin</footer></blockquote>"},
 ...]
```

O `/api/random` responde com `Content-Type: application/json`, sem charset.
O package `http` descodificaria o texto como latin1 e estragaria os acentos e
as aspas, por isso a app descodifica sempre os bytes como UTF-8.

### Limite de pedidos e HTTP 429

O plano gratuito aceita **5 pedidos por 30 segundos por IP**. Acima disso, a
ZenQuotes responde com **HTTP 429** e, no lugar da citação, uma mensagem
(resposta real, também usada nos testes):

```json
[{"q":"Too many requests. Obtain an auth key for unlimited access.","a":"zenquotes.io","h":"Too many requests. Obtain an auth key for unlimited access @ zenquotes.io"}]
```

A app protege-se de três formas:

1. **No cliente:** todos os pedidos passam pelo `RateLimiter` (janela
   deslizante de 30 segundos). O 6.º pedido dentro da janela não chega a ser
   feito.
2. **Na resposta:** o HTTP 429 e a mensagem "Too many requests" (com o autor
   `zenquotes.io`, mesmo com HTTP 200) contam como limite atingido. A
   mensagem nunca aparece como se fosse uma citação.
3. **Depois de um 429:** a app não faz mais pedidos durante 30 segundos
   (`RateLimiter.blockFor`), mesmo que ainda tenha vagas do seu lado.

Com a cache, ao abrir a app há no máximo 2 pedidos (citação do dia e lote).

### Tempos limite

| Endpoint | Tempo limite | Constante |
|----------|--------------|-----------|
| `/api/random`, `/api/today` | 6 segundos | `quoteRequestTimeout` |
| `/api/quotes` | 30 segundos (nos testes chegou a demorar cerca de 20 s) | `quoteBatchRequestTimeout` |

### Cache em `shared_preferences`

| Chave | Conteúdo | Validade |
|-------|----------|----------|
| `quote_cache.daily` | Citação do dia e o dia local em que foi obtida | Até o dia mudar (relógio do dispositivo): `/api/today` só volta a ser pedido no dia seguinte |
| `quote_cache.batch` | Lote de 50 citações e o momento em que foi obtido | 24 horas (`quoteBatchMaxAge`), ou até "puxar para atualizar" |

A cache é do dispositivo, não da conta (as citações não são dados pessoais).
Uma data guardada no futuro conta como expirada, e dados estragados são
ignorados. Um lote expirado não é apagado: continua a servir de reserva.

### Erros e modo offline

| Tipo (`QuoteApiErrorType`) | Quando | Mensagem |
|----------------------------|--------|----------|
| `noConnection` | Sem Internet | "Sem ligação à Internet." |
| `timeout` | Sem resposta no tempo limite | "O serviço de citações demorou demasiado a responder." |
| `rateLimited` | Limite no cliente, HTTP 429 ou "Too many requests" | "Foram pedidas demasiadas citações em pouco tempo. Espera meio minuto." |
| `server` | Outro código HTTP que não 200 | "O serviço de citações está indisponível de momento." |
| `invalidResponse` | JSON inválido, lista vazia, ou sem `q` ou `a` | "O serviço de citações devolveu uma resposta inválida." |

Se a citação do dia ou a aleatória falharem, a faixa mostra, por esta ordem:

1. uma citação do **lote guardado**, com a etiqueta "Citação guardada" e o
   aviso "… A mostrar uma citação guardada.";
2. sem lote, a frase de reserva "A vida é como um filme, escreve o teu
   próprio final.", com a etiqueta "Modo offline".

No ecrã de citações, as citações guardadas continuam a aparecer com o aviso
do erro. Sem nenhuma, aparece o botão **Tentar novamente**. Os erros da API
nunca afetam os filmes.

### Atribuição

O plano gratuito obriga a identificar a fonte. A app mostra
**"Citações: zenquotes.io"** na faixa do ecrã principal e no ecrã de
citações.

## 7. Tecnologias

Flutter 3.47.2 e Dart 3.13.2, com Material 3. Packages do `pubspec.yaml`:

| Package | Versão | Para que serve |
|---------|--------|----------------|
| `firebase_core` | ^5.1.0 | Inicializar o Firebase |
| `firebase_auth` | ^7.1.0 | Login com email/password e Google, registo, verificação e recuperação de password |
| `google_sign_in` | ^7.2.0 | Escolha da conta Google (API nova da versão 7) |
| `cloud_firestore` | ^7.1.0 | Filmes e documento do utilizador, em tempo real; batches, transaction e escritas sem rede |
| `firebase_storage` | ^14.2.0 | Upload, link e remoção dos posters |
| `provider` | ^6.1.5+1 | Gestão de estado (`ChangeNotifierProvider`, `MultiProvider`) |
| `http` | ^1.6.0 | Pedidos à API ZenQuotes |
| `shared_preferences` | ^2.5.6 | Cache das citações e definições do dispositivo |
| `local_auth` | ^3.0.4 | Biometria (impressão digital ou rosto) |
| `local_auth_android` | ^2.4.0 | Textos em português do diálogo de biometria do Android |
| `image_picker` | ^1.2.4 | Câmara e galeria para o poster |
| `image` | ^4.13.1 | Compressão do poster (redimensionar e JPEG), em Dart puro |
| `cupertino_icons` | ^1.0.8 | Ícones iOS, incluído pelo modelo do Flutter (a app usa os ícones Material) |

Desenvolvimento:

| Package | Versão | Para que serve |
|---------|--------|----------------|
| `flutter_test` | SDK | Testes unitários e de widgets (137 testes) |
| `flutter_lints` | ^6.0.0 | Regras do `flutter analyze` |

Serviços: Firebase Authentication, Cloud Firestore, Cloud Storage for
Firebase e a API ZenQuotes.

## 8. Desafios e soluções

**Conflito de nomes com `AuthProvider`.** O `firebase_auth` também exporta
uma classe `AuthProvider`, que entrava em conflito com o nosso provider. Os
ficheiros que precisam dos dois importam só o que usam do `firebase_auth`
(`import 'package:firebase_auth/firebase_auth.dart' show User;`).

**`google_sign_in` 7 (API nova).** A versão 7 mudou a forma de usar o
package. Agora é preciso chamar `GoogleSignIn.instance.initialize()` uma única
vez antes de qualquer outro método (o `AuthService` guarda esse `Future`) e
usar `authenticate()` em vez do antigo `signIn()`. A credencial do Firebase é
criada só com o `idToken`. O cancelamento chega como `GoogleSignInException`
com o código `canceled` e é mostrado sem fundo de erro. Ao terminar sessão
também se faz `signOut()` no Google, para a escolha de conta voltar a
aparecer.

**Índices compostos para `where` + `orderBy`.** O filtro por estado com
ordenação pela avaliação falhava com `failed-precondition`. A solução foram
dois índices compostos (`status` + `rating`, ascendente e descendente) em
`firestore.indexes.json`, e uma mensagem clara em vez do erro técnico.

**Limite de pedidos da ZenQuotes.** Com 5 pedidos por 30 segundos, carregar
várias vezes em ↻ esgota o limite, e a API devolve a mensagem "Too many
requests" no lugar da citação, por vezes com HTTP 200. Ficou um `RateLimiter` no cliente, a
deteção do 429 e da mensagem, uma pausa de 30 s depois de um limite do
servidor e a cache (citação do dia por dia, lote 24 h).

**Bloqueio biométrico a disparar ao voltar da câmara.** A câmara e a galeria
põem a app em segundo plano. Tirar uma foto pode demorar mais de 30 segundos
e, ao voltar, o ecrã de bloqueio aparecia por cima do formulário. O tempo
com a câmara ou a galeria abertas não conta
(`PosterPickerService.isPicking`), tal como o do próprio diálogo de
biometria (`BiometricService.isAuthenticating`).

**Upload do poster sem ficheiros órfãos.** Com um nome fixo por filme, trocar
o poster escreveria por cima do antigo, e o link guardado no filme deixaria
de funcionar se a gravação no Firestore falhasse. A solução foi um nome novo por
upload (`{movieId}_{n}.jpg`), apagar o antigo só depois de o filme ficar
gravado com o novo, e apagar o novo se a gravação falhar. As regras de
limpeza (`PosterCleanup`) são funções puras, com testes. Uma falha a apagar
só fica registada e nunca desfaz a operação principal.

**Storage exige o plano Blaze.** O Storage não pode ser ativado no plano
Spark. Foi preciso passar o projeto para o Blaze, e a região do bucket decide
se há nível sem custo (ver secção 5). Para não esperar 10 minutos sem rede, o
`StorageService` confirma a ligação antes do upload e limita as novas
tentativas a 30 segundos. Sem rede, o filme pode ser guardado sem o poster.

**Regras do Firestore sem wildcard recursivo.** Uma regra
`users/{uid}/{document=**}` parecia mais simples, mas as regras somam-se e
deixaria gravar filmes sem validação. Cada coleção tem a sua regra.

**Modo offline com escritas pendentes.** Sem rede, o `Future` de uma escrita
no Firestore só termina quando o servidor confirmar, e a app ficava presa a
carregar. As escritas têm um tempo limite de 8 segundos
(`firestoreWriteTimeout`): sem resposta, a operação conta como pendente, a
app avisa que vai ser sincronizada e volta ao ecrã anterior. As operações
usam batches (que funcionam sem rede) em vez de transactions, exceto a
criação do documento do utilizador, que volta a ser tentada no login
seguinte.

**Acentos estragados no `/api/random`.** A resposta não indica o charset e o
`http` usava latin1. A app passou a descodificar sempre os bytes como UTF-8.

## 9. Melhorias futuras

- **iOS:** configurar o Firebase para iOS (`flutterfire configure`), o login
  com Google e testar a câmara e o Face ID. As descrições de câmara e fotos já
  estão no `Info.plist`.
- **Mais fornecedores de login:** Apple, Microsoft ou GitHub no Firebase
  Authentication.
- **Notificações push** com Firebase Cloud Messaging, por exemplo para
  lembrar os filmes em "Quero ver".
- **Pesquisa avançada:** por título, realizador ou género, e filtros
  combinados (com os índices compostos necessários).
- **Multi-idioma:** ficheiros de localização (por exemplo português e
  inglês) e um seletor de idioma nas definições.
- **Cache de imagens em disco**, para os posters aparecerem sem rede.
- **Analytics** (Firebase Analytics) para perceber que funcionalidades são
  usadas.
- **Cloud Functions** para apagar os posters que ficam órfãos quando a
  limpeza falha sem rede, e para apagar os dados de uma conta removida.
- **Paginação** da lista para lá dos primeiros 50 filmes.

## 10. Créditos

- **Autores:** Deyve Silva (a22403432) e Rodrigo Beleza (a22407392).
- **Universidade Lusófona**, unidade curricular **Sistemas Móveis
  Empresariais**.
- **[ZenQuotes](https://zenquotes.io):** citações da API gratuita.
- **[Firebase](https://firebase.google.com):** Authentication, Cloud
  Firestore e Cloud Storage.
- **[Flutter](https://flutter.dev)** e **Dart**.
- **Packages:** `firebase_core`, `firebase_auth`, `cloud_firestore`,
  `firebase_storage`, `google_sign_in`, `provider`, `http`,
  `shared_preferences`, `local_auth`, `local_auth_android`, `image_picker`,
  `image`, `cupertino_icons` e `flutter_lints`, com os respetivos autores e
  contribuidores em [pub.dev](https://pub.dev).
