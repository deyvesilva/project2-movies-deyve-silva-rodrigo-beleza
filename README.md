# Movie Tracker 🎬

Aplicação Flutter para gerir uma biblioteca pessoal de filmes, desenvolvida
para o Midterm de Sistemas Móveis Empresariais (ULHT).

Para usar a app é preciso iniciar sessão com **Firebase Authentication**
(email e password ou conta Google). Cada utilizador tem a sua biblioteca no
**Cloud Firestore** (`users/{uid}/movies`), atualizada em tempo real e
protegida por regras de segurança: ninguém vê os filmes de outra conta. A API
pública **ZenQuotes** mostra a citação do dia no ecrã principal e permite
inserir citações nas notas dos filmes (ver [API externa](#api-externa-zenquotes)).
Cada filme pode ter um poster, tirado com a câmara ou escolhido da galeria e
guardado no **Firebase Storage** (ver [Posters](#posters-firebase-storage)).

## Ecrãs

| Ecrã | Ficheiro | Descrição |
|------|----------|-----------|
| Entrar | `lib/screens/auth/login_screen.dart` | Login com email e password, botão **Entrar com Google**, recuperação de password ("Esqueceste-te da password?") e ligação para o registo. |
| Criar conta | `lib/screens/auth/register_screen.dart` | Registo com email, password e confirmação. Envia o email de verificação, sem impedir a entrada na app. |
| Bloqueio | `lib/screens/auth/lock_screen.dart` | Pede a biometria quando o bloqueio está ligado (ao abrir a app e ao voltar depois de mais de 30 segundos fora dela). Tem os botões **Tentar de novo** e **Terminar sessão**. |
| Perfil | `lib/screens/profile/profile_screen.dart` | Só os dados da conta: email, se o email está verificado, fornecedor de login (Google ou email e password), número de filmes guardados e botão **Terminar sessão**. Abre-se pelo ícone de perfil no ecrã principal. |
| Definições | `lib/screens/settings/settings_screen.dart` | **Tema** (Sistema, Claro, Escuro), **Ordenação por omissão** da lista (decrescente ou crescente) e interruptor **Bloquear a app com biometria**. Abre-se pelo ícone ⚙ no ecrã principal. Ver [Definições e modo escuro](#definições-e-modo-escuro). |
| Biblioteca (principal) | `lib/screens/home/home_screen.dart` | Citação do dia da ZenQuotes (com os botões **Nova citação** ↻ e **Ver citações** ❝), filtro por estado (Todos, Quero ver, A ver, Visto), lista de filmes ordenada pela avaliação, botão para alternar a ordenação (crescente/decrescente), ação **Marcar todos como vistos** (✓✓), acesso ao perfil e às definições e botão **+** para adicionar um filme. |
| Detalhes do filme | `lib/screens/detail/movie_detail_screen.dart` | Mostra o poster (ou o ícone por omissão) e todos os dados do filme, com botões para editar e para apagar (com diálogo de confirmação). |
| Adicionar / Editar filme | `lib/screens/form/add_edit_screen.dart` | Poster no topo, com pré-visualização, **Escolher poster** / **Trocar poster** (**Tirar foto** ou **Escolher da galeria**) e **Remover poster**. Formulário com título, realizador, género, duração, estado de visualização, avaliação (0 a 5 estrelas) e notas pessoais. Por baixo das notas, **Inserir citação nas notas** acrescenta a citação mostrada no ecrã principal e **Escolher outra** abre o ecrã de citações. Tem botões **Guardar Filme** e **Cancelar**. |
| Citações | `lib/screens/quotes/quotes_screen.dart` | Lista do lote de 50 citações (guardado durante 24 horas), com "puxar para atualizar". Aberto pelo formulário, um toque acrescenta a citação às notas do filme; aberto pelo ecrã principal, mostra-a num diálogo com a opção **Copiar**. |

## Funcionalidades

- **Autenticação**: email e password, ou conta Google.
  - Ao abrir a app, um `StreamBuilder` sobre `authStateChanges` (em
    `main.dart`) mostra o login ou o ecrã principal.
  - Quando o utilizador entra ou sai, os ecrãs e diálogos que estavam abertos
    são fechados, para que não fique nenhum ecrã da sessão anterior.
  - O registo valida o email, a password (mínimo de 6 caracteres) e a
    confirmação, e envia um email de verificação.
  - A recuperação de password envia um email com um link para definir uma
    nova password.
  - Erros de autenticação em português claro: email ou password incorretos
    (`invalid-credential`), email já registado (`email-already-in-use`), sem
    rede, demasiadas tentativas e login com Google cancelado.
- **Dados por utilizador**: cada conta só vê e altera os seus filmes. Ao
  entrar, sair ou trocar de conta, o `DataProvider` cria um novo
  `FirestoreService` para o novo `uid` e novos streams, por isso nunca
  aparecem filmes da sessão anterior.
- **CRUD completo no Firestore**: criar, ler, editar e apagar filmes.
- **Lista em tempo real**: alterações no Firestore aparecem logo na lista.
- **Consultas com `where`, `orderBy` e `limit`**: o filtro por estado usa
  `where('status', isEqualTo: …)`, a lista é ordenada por `rating`
  (crescente ou decrescente, a partir da barra superior) e são pedidos no
  máximo 50 filmes (`moviesQueryLimit`). Quando a lista chega a esse limite,
  aparece a indicação "A mostrar os primeiros 50 filmes".
- **Batch write**: **Marcar todos como vistos** (com confirmação) muda para
  "Visto" todos os filmes da conta num batch (em grupos de 500 operações, o
  máximo do Firestore). Adicionar e apagar um filme também são batches: o
  filme e o contador `movieCount` mudam juntos (`FieldValue.increment`).
- **Transaction**: no login, `users/{uid}` é criado numa transaction que lê o
  documento primeiro, para gravar `createdAt` e `movieCount: 0` só da
  primeira vez (ver [Estrutura de dados](#estrutura-de-dados)).
- **Contador de filmes**: mostrado no perfil, em tempo real.
- **Validação do formulário**:
  - o título e o realizador são obrigatórios e não podem conter só espaços;
  - a duração é opcional mas, se for preenchida, tem de ser um número inteiro positivo.
- **Confirmações**: diálogo antes de guardar uma edição e antes de apagar um filme.
- **Mensagens de resultado**: aviso de sucesso ao criar, editar e apagar.
- **Posters (Firebase Storage)**: foto da câmara ou imagem da galeria,
  comprimida (1024 px, JPEG 80) e enviada com barra de progresso. Aparece no
  cartão da lista e nos detalhes. Os ficheiros que deixam de ser usados são
  apagados. Ver [Posters](#posters-firebase-storage).
- **Funcionamento sem rede**: as escritas no Firestore têm um tempo limite
  (8 segundos). Se o servidor não responder, a alteração fica guardada no
  dispositivo e a app avisa que será sincronizada quando houver ligação.
  Isto vale também para os batches (adicionar, apagar e marcar todos como
  vistos); sem rede, a lista para marcar como vistos vem da cache local.
- **Erros compreensíveis**: os erros do Firebase (por exemplo `permission-denied`
  ou `unavailable`) são mostrados com mensagens em português, sem texto técnico.
- **Citações (API ZenQuotes)**: citação do dia no ecrã principal (pedida
  uma vez por dia), citação aleatória no botão ↻, lote de 50 citações no
  ecrã de citações e inserção de citações nas notas dos filmes. Cache local,
  limite de pedidos e funcionamento sem rede descritos em
  [API externa](#api-externa-zenquotes).
- **Bloqueio com biometria (funcionalidade nativa)**: opção nas definições
  para pedir a impressão digital ou o rosto ao abrir a app e ao voltar a ela
  depois de mais de 30 segundos. Ver
  [Funcionalidade nativa](#funcionalidade-nativa-biometria).
- **Definições e modo escuro (extra)**: tema do sistema, claro ou escuro,
  e ordenação por omissão da lista, guardados no dispositivo. Ver
  [Definições e modo escuro](#definições-e-modo-escuro).

## Estrutura de pastas

```
lib/
├── main.dart                         # Inicializa o Firebase, lê as definições, regista os Providers e aplica o tema
├── firebase_options.dart             # Configuração gerada pelo FlutterFire CLI (só Android)
├── models/
│   ├── movie.dart                    # Modelo Movie + conversão de/para Firestore
│   └── quote.dart                    # Modelo Quote (texto e autor) + leitura do JSON da ZenQuotes
├── providers/
│   ├── auth_provider.dart            # Sessão: utilizador atual, login, registo e erros
│   ├── data_provider.dart            # Filmes do utilizador atual: streams, filtro, ordenação e escritas
│   ├── quote_provider.dart           # Citação do dia, citação aleatória e lote (com cache e reserva)
│   └── settings_provider.dart        # Definições do dispositivo (tema, ordenação por omissão, biometria), em shared_preferences
├── screens/
│   ├── auth/
│   │   ├── lock_screen.dart          # Ecrã de bloqueio (biometria, tentar de novo, terminar sessão)
│   │   ├── login_screen.dart         # Login (email/password e Google) e recuperação de password
│   │   └── register_screen.dart      # Registo com email de verificação
│   ├── home/
│   │   └── home_screen.dart          # Ecrã principal (lista de filmes)
│   ├── detail/
│   │   └── movie_detail_screen.dart  # Detalhes de um filme
│   ├── form/
│   │   └── add_edit_screen.dart      # Formulário para adicionar/editar
│   ├── profile/
│   │   └── profile_screen.dart       # Dados da conta e "Terminar sessão"
│   ├── quotes/
│   │   └── quotes_screen.dart        # Lote de citações (ver, copiar ou inserir nas notas)
│   └── settings/
│       └── settings_screen.dart      # Tema, ordenação por omissão e bloqueio com biometria
├── services/
│   ├── app_lock.dart                 # Quando bloquear (arranque e regresso do segundo plano), com relógio injetável
│   ├── auth_service.dart             # Firebase Auth e Google Sign-In
│   ├── biometric_service.dart        # local_auth: disponibilidade e pedido de biometria
│   ├── firestore_service.dart        # users/{uid} e users/{uid}/movies: consultas, batches, transaction e ID do filme novo
│   ├── api_service.dart              # Pedidos à ZenQuotes (random, today, quotes) e QuoteApiException
│   ├── poster_picker_service.dart    # image_picker (câmara/galeria), compressão com o package image e erros
│   ├── quote_cache.dart              # Cache das citações (shared_preferences) e regras de validade
│   ├── rate_limiter.dart             # Limite de 5 pedidos por 30 segundos no cliente
│   └── storage_service.dart          # Firebase Storage: upload com progresso, apagar, caminho dos posters e PosterCleanup
├── utils/
│   ├── app_theme.dart                # Temas claro e escuro (ColorScheme.fromSeed) e cores de sucesso/aviso (StatusColors)
│   ├── constants.dart                # Géneros, estados, tempos limite (incl. bloqueio), password e limites do Firestore e da ZenQuotes
│   ├── error_messages.dart           # Converte erros do Firebase, do login, da API de citações e da biometria em mensagens legíveis
│   └── validators.dart               # Validações dos formulários (filmes, email e password)
└── widgets/
    ├── common/
    │   ├── quote_banner.dart         # Faixa com a citação e os botões "Nova citação" e "Ver citações"
    │   └── status_snack_bar.dart     # SnackBars de sucesso, aviso e erro com as cores do tema
    └── specific/
        ├── movie_card.dart           # Cartão de um filme na lista (com o poster)
        └── movie_poster.dart         # Poster 2:3: imagem, a carregar, erro ou ícone por omissão
test/
├── auth_error_messages_test.dart     # Mensagens dos erros de autenticação
├── biometric_lock_test.dart          # Quando bloquear e BiometricService (sem hardware)
├── data_layer_test.dart              # Divisão em batches, erros do Firestore e DataProvider sem sessão
├── poster_test.dart                  # Caminho do poster, o que apagar, Movie com e sem poster, compressão e erros
├── quote_api_test.dart               # Respostas da ZenQuotes, limite de pedidos, cache e QuoteProvider
├── fixtures/
│   └── zenquotes_quotes.json         # Resposta real de /api/quotes (50 citações)
├── settings_provider_test.dart       # SettingsProvider, ordenação no DataProvider, contraste dos temas e ecrã de definições
├── validators_test.dart              # Validações dos formulários
└── widget_test.dart                  # Testes unitários a Movie.fromFirestore e toFirestore
firebase_rules/
├── firestore.rules                   # Regras do Cloud Firestore
└── storage.rules                     # Regras do Firebase Storage
firestore.indexes.json                # Índices compostos do Firestore
```

A gestão de estado usa o package **provider** (`AuthProvider`, `DataProvider`,
`QuoteProvider` e `SettingsProvider`).

O `firebase_auth` também exporta uma classe `AuthProvider`. Por isso, os
ficheiros que importam o `firebase_auth` junto com o nosso provider importam
só o que precisam (`show User`), para não haver conflito de nomes.

Em `widgets/`, a pasta `common/` tem widgets que não dependem dos filmes e
podem ser usados em qualquer ecrã. A pasta `specific/` tem widgets ligados
ao domínio dos filmes.

## Estrutura de dados

```
users/{uid}                    # um documento por conta
└── movies/{movieId}           # os filmes dessa conta
```

A antiga coleção `movies` (na raiz, partilhada por todos) deixou de ser usada
e não foi migrada. As regras bloqueiam o acesso a ela.

### `users/{uid}`

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `email` | string | Email da conta (atualizado em cada login) |
| `provider` | string | Fornecedor de login: `google.com` ou `password` (atualizado em cada login) |
| `createdAt` | timestamp | Data de criação do documento (gravada só da primeira vez) |
| `movieCount` | number | Número de filmes da conta |

O documento é criado no primeiro login numa **transaction**
(`FirestoreService.ensureUserDocument`): lê o documento e usa `set` com
`merge`, gravando `createdAt` e `movieCount: 0` só se ainda não existirem.
Assim, os logins seguintes não apagam nada nem repõem o contador. Sem rede, a
transaction falha sem afetar a app e volta a ser tentada no login seguinte.

O `movieCount` é atualizado no mesmo **batch** que adiciona ou apaga o
filme, com `FieldValue.increment(1)` / `FieldValue.increment(-1)`. Escolheu-se
um batch em vez de uma transaction porque é igualmente atómico e, ao
contrário das transactions, funciona sem rede (fica pendente e sincroniza
depois).

### `users/{uid}/movies/{movieId}`

Cada filme tem os seguintes campos:

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `title` | string | Título do filme |
| `director` | string | Realizador |
| `genre` | string | Género (Ação, Comédia, Drama, …) |
| `duration` | number | Duração em minutos (`0` se não for indicada) |
| `status` | string | `Quero ver`, `A ver` ou `Visto` |
| `rating` | number | Avaliação de 0.0 a 5.0 |
| `notes` | string | Notas pessoais |
| `posterUrl` | string (opcional) | Link de download do poster no Storage |
| `posterPath` | string (opcional) | Caminho do poster no Storage (`users/{uid}/posters/{movieId}_{n}.jpg`), usado para o apagar |

O ID do filme é o ID do documento no Firestore. É gerado na app antes de
gravar (`FirestoreService.newMovieId`), para o poster poder ser enviado com
esse ID no nome antes de o filme existir.

Os filmes sem poster (incluindo os antigos, de antes desta versão) não têm
os campos `posterUrl` e `posterPath`: `Movie.fromFirestore` lê-os como
`null` e `toFirestore` não os escreve. Ao remover o poster numa edição, os
dois campos são apagados (`FieldValue.delete`).

### Consultas e índices

| Consulta | Onde | Índice |
|----------|------|--------|
| `orderBy('rating').limit(50)` | Lista com o filtro **Todos** | Automático (um só campo) |
| `where('status', isEqualTo: …).orderBy('rating').limit(50)` | Lista com um estado selecionado | **Composto**: `status` + `rating` |
| `where('status', isNotEqualTo: 'Visto')` | Marcar todos como vistos | Automático (um só campo) |

O filtro por estado junta `where` num campo com `orderBy` noutro, por isso o
Firestore exige um **índice composto** na coleção `movies`, um por cada
sentido da ordenação:

- `status` ascendente + `rating` descendente;
- `status` ascendente + `rating` ascendente.

Estão definidos em `firestore.indexes.json`. Sem o índice, a lista filtrada
mostra "a base de dados ainda não está preparada para esta consulta" (erro
`failed-precondition`).

## Regras de segurança

As regras estão em `firebase_rules/` e o `firebase.json` aponta para elas
(e para `firestore.indexes.json`), mas não são publicadas automaticamente.

**Firestore** (`firebase_rules/firestore.rules`):

- só o dono (`request.auth.uid == uid`) lê e escreve `users/{uid}` e
  `users/{uid}/movies/{movieId}`;
- ao criar ou editar um filme, `title` tem de ser texto não vazio (sem
  contar espaços) e `rating` um número entre 0 e 5;
- `posterUrl` e `posterPath` são opcionais, mas, se existirem, têm de ser
  texto (função `isOptionalString`);
- tudo o resto é negado, incluindo a antiga coleção `movies` e qualquer
  pedido sem sessão iniciada.

Não se usa o wildcard recursivo `users/{uid}/{document=**}`: no Firestore as
regras somam-se, e esse wildcard deixaria gravar filmes sem passar pela
validação.

**Storage** (`firebase_rules/storage.rules`), para as imagens:

- só o dono lê, cria, altera e apaga ficheiros em `users/{uid}/**` (os
  posters ficam em `users/{uid}/posters/`);
- só são aceites imagens (`contentType` `image/*`) com no máximo 5 MB. A app
  envia os posters como `image/jpeg`, já comprimidos (normalmente bem abaixo
  de 1 MB).

## Configuração do Firebase

O projeto já inclui a configuração do Firebase para o projeto
**`movie-library-p2`**, gerada com o FlutterFire CLI **apenas para Android**:

- `lib/firebase_options.dart`: opções da app Android;
- `android/app/google-services.json`: configuração nativa do Android;
- `firebase.json`: registo da configuração usada pelo FlutterFire CLI, e
  caminhos das regras e dos índices para a Firebase CLI.

As outras plataformas (iOS, macOS, Web, Windows e Linux) não estão
configuradas. Se a app for aberta numa delas, `DefaultFirebaseOptions`
lança um `UnsupportedError` no arranque. Por isso, a app tem de ser
corrida num emulador ou dispositivo Android.

### Autenticação

Na consola do Firebase estão ativos os fornecedores **Email/Password** e
**Google**. Para o login com Google no Android:

- a impressão digital **SHA-1** do certificado de assinatura tem de estar
  registada na app Android do Firebase. Para obter a SHA-1 de debug, corre
  `cd android && ./gradlew signingReport`;
- o `google-services.json` tem de ser descarregado de novo depois de registar
  a SHA-1, para incluir os clientes OAuth. O `google_sign_in` lê daí o client
  ID web (`default_web_client_id`), por isso não é preciso indicá-lo no código.

Para usar outro projeto Firebase:

1. Criar um projeto na [consola do Firebase](https://console.firebase.google.com/)
   e ativar o **Cloud Firestore** e o **Storage**.
2. Instalar as ferramentas e voltar a gerar a configuração:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
3. Ativar os fornecedores Email/Password e Google em **Authentication**,
   registar a SHA-1 e descarregar de novo o `google-services.json`.
4. Publicar as regras e os índices, colando o conteúdo de
   `firebase_rules/firestore.rules` e `firebase_rules/storage.rules` na
   consola (**Firestore Database → Regras** e **Storage → Regras**) e criando
   os dois índices compostos em **Firestore Database → Índices**, ou com a
   Firebase CLI:
   ```bash
   firebase deploy --only firestore:rules,firestore:indexes,storage
   ```

## Como correr

Requisitos: Flutter com Dart SDK `^3.13.2` e um emulador ou dispositivo Android.

```bash
flutter pub get      # instalar dependências
flutter run          # correr a app
flutter test         # correr os testes
flutter analyze      # análise estática
```

## API externa: ZenQuotes

- **Site:** [https://zenquotes.io](https://zenquotes.io)
- **Chave:** não é precisa (plano gratuito), por isso não há segredos no código.
- **Código:** `lib/services/api_service.dart` (pedidos e erros),
  `lib/services/rate_limiter.dart` (limite de pedidos),
  `lib/services/quote_cache.dart` (cache) e
  `lib/providers/quote_provider.dart` (o que se mostra e quando se pede).

**Porque foi escolhida:** é gratuita e sem registo, devolve um JSON simples
(fácil de tratar com o package `http`), e as citações encaixam nas notas
pessoais dos filmes sem mexer nos dados do Firestore.

**Atribuição:** o plano gratuito obriga a identificar a fonte. A app mostra
"Citações: zenquotes.io" na faixa do ecrã principal e no ecrã de citações.

### Endpoints

Os três devolvem uma **lista JSON** de objetos com `q` (texto da citação) e
`a` (autor). A app só usa `q` e `a`; os outros campos (`h` = HTML, `i` =
imagem do autor, `c` = número de caracteres, `date`) são ignorados.

| Método | Endpoint | Devolve | Onde é usado |
|--------|----------|---------|--------------|
| `fetchTodayQuote()` | `GET /api/today` | A citação do dia (a mesma durante todo o dia) | Faixa do ecrã principal, ao abrir a app |
| `fetchRandomQuote()` | `GET /api/random` | Uma citação aleatória | Botão **Nova citação** (↻) na faixa |
| `fetchQuotes()` | `GET /api/quotes` | Um lote de 50 citações aleatórias | Ecrã de citações e reserva sem rede |

URL base: `https://zenquotes.io/api`. Exemplos de respostas reais (16/12/2026):

`GET https://zenquotes.io/api/today`

```json
[{"q":"A dream you dream alone is only a dream. A dream you dream together is reality.","a":"Yoko Ono","i":"https:\/\/zenquotes.io\/img\/yoko-ono.jpg","h":"<blockquote>&ldquo;A dream you dream alone is only a dream. A dream you dream together is reality.&rdquo; &mdash; <footer>Yoko Ono<\/footer><\/blockquote>","date":"2026-12-16"}]
```

`GET https://zenquotes.io/api/random`

```json
[{"q":"Whatever your heart clings to and confides in, that is really your God.","a":"Martin Luther","h":"<blockquote>&ldquo;Whatever your heart clings to and confides in, that is really your God.&rdquo; &mdash; <footer>Martin Luther<\/footer><\/blockquote>"}]
```

`GET https://zenquotes.io/api/quotes` (excerto: são 50 elementos; a resposta
completa está em `test/fixtures/zenquotes_quotes.json`)

```json
[{"q":"A pessimist is one who makes difficulties of his opportunities and an optimist is one who makes opportunities of his difficulties.","a":"Harry S. Truman","c":130,"h":"<blockquote>&ldquo;A pessimist is one who makes difficulties of his opportunities and an optimist is one who makes opportunities of his difficulties.&rdquo; &mdash; <footer>Harry S. Truman</footer></blockquote>"},
 {"q":"Well done is better than well said.","a":"Benjamin Franklin","c":35,"h":"<blockquote>&ldquo;Well done is better than well said.&rdquo; &mdash; <footer>Benjamin Franklin</footer></blockquote>"},
 ...]
```

O `/api/random` responde com `Content-Type: application/json`, sem charset.
Nesse caso o package `http` descodificaria o texto como latin1 e estragaria
os acentos e as aspas tipográficas, por isso a app descodifica sempre os bytes
como UTF-8.

### Limite de pedidos

O plano gratuito aceita **5 pedidos por 30 segundos por IP**. Acima disso, a
ZenQuotes responde com **HTTP 429** e, no lugar da citação, uma mensagem
(resposta real):

```json
[{"q":"Too many requests. Obtain an auth key for unlimited access.","a":"zenquotes.io","h":"Too many requests. Obtain an auth key for unlimited access @ zenquotes.io"}]
```

A app protege-se de três formas:

1. **No cliente:** todos os pedidos passam por um `RateLimiter` (janela
   deslizante de 30 segundos). O 6.º pedido dentro da janela não chega a ser
   feito.
2. **Na resposta:** tanto o HTTP 429 como a mensagem "Too many requests" (com
   o autor `zenquotes.io`, mesmo que venha com HTTP 200) contam como limite
   atingido. A mensagem nunca é mostrada como se fosse uma citação.
3. **Depois de um limite do servidor:** a app não faz mais pedidos durante 30
   segundos (`RateLimiter.blockFor`), mesmo que ainda tenha vagas do seu lado.
   Isto acontece, por exemplo, se outros pedidos saírem do mesmo IP.

Com a cache, o uso normal fica muito abaixo do limite: ao abrir a app há no
máximo 2 pedidos (citação do dia e lote), e no resto do dia só o botão ↻ e o
"puxar para atualizar" fazem pedidos.

### Cache local

A cache usa o package `shared_preferences` e fica no dispositivo (é a mesma
para todas as contas, porque as citações não são dados pessoais).

| Chave | Conteúdo | Validade |
|-------|----------|----------|
| `quote_cache.daily` | Citação do dia + dia local em que foi obtida (`aaaa-mm-dd`) | Até o dia mudar: `/api/today` só volta a ser pedido no dia seguinte |
| `quote_cache.batch` | Lote de 50 citações + momento da obtenção | 24 horas: o lote só volta a ser pedido quando tiver 24 horas ou mais (ou ao puxar para atualizar no ecrã de citações) |

O dia conta pelo relógio do dispositivo (hora local), e não pelo campo `date`
da API, para mudar à meia-noite de quem usa a app. Se a data guardada do
lote estiver no futuro (relógio mudado), o lote conta como expirado. Dados
estragados na cache são ignorados.

Um lote expirado **não é apagado**: se não for possível obter um novo, ainda
serve como reserva sem rede.

### Erros e funcionamento sem rede

Os erros são lançados como `QuoteApiException`, com um tipo, e convertidos em
mensagens por `quoteErrorMessage` (`lib/utils/error_messages.dart`):

| Tipo | Quando | Mensagem |
|------|--------|----------|
| `noConnection` | Sem Internet (`ClientException`) | "Sem ligação à Internet." |
| `timeout` | Sem resposta em 6 s (`random`, `today`) ou 30 s (`quotes`, que nos testes chegou a demorar ~20 s) | "O serviço de citações demorou demasiado a responder." |
| `rateLimited` | Limite no cliente, HTTP 429 ou "Too many requests" | "Foram pedidas demasiadas citações em pouco tempo. Espera meio minuto." |
| `server` | Outro código HTTP que não 200 | "O serviço de citações está indisponível de momento." |
| `invalidResponse` | JSON inválido, lista vazia, ou sem `q` ou `a` | "O serviço de citações devolveu uma resposta inválida." |

Quando a citação do dia ou a aleatória falham, o `QuoteProvider` mostra, por
esta ordem:

1. uma citação do **lote guardado** (diferente da atual), com a etiqueta
   "Citação guardada" e o aviso "… A mostrar uma citação guardada.";
2. se não houver lote, a frase de reserva "A vida é como um filme, escreve o
   teu próprio final." (etiqueta "Modo offline"), com o aviso do erro.

No ecrã de citações, se o lote não puder ser atualizado, continuam a
aparecer as citações guardadas, com o aviso do erro. Se não houver nenhuma,
aparece o botão **Tentar novamente**. Os erros da API nunca afetam os filmes.

## Funcionalidade nativa: biometria

Bloqueio da app com impressão digital ou rosto, com o package
[`local_auth`](https://pub.dev/packages/local_auth) (versão 3), que usa o
`BiometricPrompt` do Android.

**Como funciona**

- Nas **Definições**, o interruptor **Bloquear a app com biometria** liga a opção.
  Para a ligar é preciso confirmar a biometria uma vez; desligar não pede
  nada. Se o dispositivo não tiver sensor ou não tiver nenhuma biometria
  registada, o interruptor fica desativado com a explicação.
- Com a opção ligada e sessão iniciada, a app mostra o ecrã de bloqueio:
  - ao **abrir** (arranque a frio com sessão guardada);
  - ao **voltar ao primeiro plano** depois de **mais de 30 segundos** em
    segundo plano (`appLockTimeout`). O tempo em que o próprio diálogo de
    biometria está aberto não conta.
- O ecrã de login nunca é bloqueado, e entrar com email ou Google também
  não (o utilizador acabou de se autenticar).
- O ecrã de bloqueio abre por cima de todos os outros ecrãs, por isso um
  formulário a meio continua lá depois de desbloquear. O botão "voltar" não
  o fecha. Tem **Tentar de novo** e **Terminar sessão**, para ninguém ficar
  preso.
- **Terminar sessão desliga o bloqueio neste dispositivo.** A opção é do
  dispositivo (`shared_preferences`, chave `settings.biometric_lock`), não da
  conta. Assim, quem sai pelo ecrã de bloqueio (por exemplo, porque a
  biometria deixou de funcionar) volta a entrar sem ficar preso, e a próxima
  conta começa com a opção desligada.
- Só aceita biometria (`biometricOnly: true`), sem o PIN do telemóvel como
  alternativa. O diálogo do sistema aparece em português
  (`AndroidAuthMessages`).

**Erros tratados** (mensagens em `lib/utils/error_messages.dart`): sem sensor,
sem biometria registada, biometria não reconhecida, cancelado, bloqueado
temporariamente por tentativas a mais (esperar uns segundos) e bloqueado até
desbloquear o telemóvel com PIN, padrão ou password.

**Código:** `lib/services/biometric_service.dart` (local_auth),
`lib/services/app_lock.dart` (quando bloquear, sem dependência do hardware),
`lib/providers/settings_provider.dart`, `lib/screens/auth/lock_screen.dart`
e o `AuthGate` em `lib/main.dart` (ciclo de vida da app).

**Configuração Android** (pedida pela documentação do `local_auth_android`):

- `MainActivity.kt` herda de `FlutterFragmentActivity` (o `BiometricPrompt`
  precisa de uma `FragmentActivity`);
- `AndroidManifest.xml` tem a permissão `android.permission.USE_BIOMETRIC`;
- `res/values/styles.xml` e `res/values-night/styles.xml`: `LaunchTheme` e
  `NormalTheme` passam a herdar de `Theme.AppCompat.DayNight.NoActionBar`
  (evita erros no Android 8 e anteriores).

### Como testar no emulador

1. Usar uma imagem do emulador com Google APIs ou Google Play (API 28 ou
   superior). Os perfis "Pixel" têm sensor de impressão digital.
2. No emulador, abrir **Definições → Segurança → Desbloqueio com impressão
   digital** (o nome muda conforme a versão). O Android pede primeiro um PIN,
   padrão ou password para o ecrã de bloqueio.
3. Quando pedir para tocar no sensor, abrir os controlos do emulador
   (**⋯ Extended controls → Fingerprint**) e carregar em **Touch the
   sensor** algumas vezes, até a impressão ficar registada. Também dá pela
   linha de comandos:
   ```bash
   adb -e emu finger touch 1
   ```
4. Na app: **Definições (⚙) → Bloquear a app com biometria**. Quando aparecer o
   diálogo, tocar no sensor com o **Finger 1** (registado). Um dedo
   diferente (por exemplo `adb -e emu finger touch 2`) conta como não
   reconhecido; cinco falhas seguidas bloqueiam a biometria durante uns
   segundos.
5. Para ver o bloqueio: fechar a app e voltar a abrir, ou ir para o ecrã
   inicial, esperar mais de 30 segundos e voltar.

Sem impressão digital registada, o interruptor fica desativado com a
explicação. Depois de registar uma, sair das Definições e voltar a entrar.

## Definições e modo escuro

O ecrã **Definições** (ícone ⚙ na barra do ecrã principal) junta as opções
do dispositivo. Ficam guardadas com `shared_preferences`, **não** no
Firestore: são deste telemóvel, não da conta (outra conta no mesmo telemóvel
vê as mesmas, e a mesma conta noutro telemóvel começa com os valores por
omissão).

| Definição | Opções | Por omissão | Chave em `shared_preferences` |
|-----------|--------|-------------|-------------------------------|
| Tema | Sistema, Claro, Escuro | Sistema | `settings.theme_mode` (`system`, `light` ou `dark`) |
| Ordenação por omissão | Decrescente (melhor avaliação primeiro), Crescente | Decrescente | `settings.default_sort_descending` (`bool`) |
| Bloquear a app com biometria | ligado / desligado | desligado | `settings.biometric_lock` (`bool`) |

**SettingsProvider** (`lib/providers/settings_provider.dart`)

- `load()` lê tudo uma vez. Se a leitura falhar, ficam os valores por
  omissão. Um valor guardado **inválido** (um tema desconhecido ou um valor
  de outro tipo) também volta ao valor por omissão, sem afetar os outros.
- Cada setter (`setThemeMode`, `setDefaultSortDescending`,
  `setBiometricLockEnabled`) muda o valor, avisa os listeners e guarda-o. Se
  guardar falhar, o valor fica em memória até a app fechar.

**Modo escuro**

- `main.dart` cria os dois temas com `ColorScheme.fromSeed` (semente
  `Colors.indigo`, `useMaterial3: true`), um com `Brightness.light` e outro
  com `Brightness.dark` (`lib/utils/app_theme.dart`). O `MaterialApp`
  recebe `theme`, `darkTheme` e `themeMode` do `SettingsProvider`.
- Com **Sistema**, a app segue o tema do telemóvel e muda sozinha quando
  ele muda. A troca de tema é animada pelo próprio `MaterialApp`.
- **Sem piscar no arranque**: `main()` espera pelo `SettingsProvider.load()`
  antes do `runApp`, por isso o primeiro frame já tem o tema guardado.
- Os ecrãs não usam cores fixas para texto e fundos: usam
  `Theme.of(context).colorScheme` (`primary`, `onSurfaceVariant` para o
  texto secundário, `primaryContainer` na faixa da citação,
  `surfaceContainerHighest` nas notas, `error` nos erros). O verde de
  sucesso e o laranja de aviso, que o `ColorScheme` não tem, estão em
  `StatusColors` (uma `ThemeExtension`), com tons escuros no tema claro e
  tons claros no tema escuro. As SnackBars de sucesso, aviso e erro passam
  por `StatusSnackBars` (`lib/widgets/common/status_snack_bar.dart`).
- A barra superior é índigo com texto branco no tema claro e índigo escuro
  (`primaryContainer`) no tema escuro. Os testes confirmam que o texto
  destas combinações tem contraste de pelo menos 4,5:1 nos dois temas.

**Ordenação por omissão**

- O `DataProvider` começa com a ordenação das definições e volta a ela
  sempre que o utilizador muda (entrar, sair ou trocar de conta).
- O botão ★ do ecrã principal continua a alternar a ordem, mas só até
  fechar a app ou terminar sessão: não muda a definição.
- Mudar a ordenação por omissão nas definições aplica-a logo à lista.

## Posters (Firebase Storage)

Cada filme pode ter um poster, guardado no Firebase Storage (bucket
`movie-library-p2.firebasestorage.app`).

**Escolher o poster** (formulário de adicionar e editar)

- **Escolher poster** (ou **Trocar poster**) abre um menu com **Tirar foto**
  (câmara) e **Escolher da galeria** (`image_picker`). **Remover poster**
  tira o poster ao filme.
- A imagem é comprimida logo ao escolher, fora da thread da interface
  (`Isolate.run`): no máximo **1024 px no lado maior**, **JPEG com qualidade
  80**, com a orientação da foto aplicada (`compressPosterImage`, em
  `lib/services/poster_picker_service.dart`). O `image_picker` já reduz a foto
  a 2048 px, para a compressão ser mais rápida.
- A pré-visualização mostra o poster novo. Só é enviado ao carregar em
  **Guardar Filme**.

**Compressão: package `image`**. É Dart puro: não tem código nativo, por
isso funciona com qualquer versão do Flutter sem configuração Android e dá
para testar sem telemóvel (`test/poster_test.dart`). O custo é ser mais lento
do que uma biblioteca nativa (como o `flutter_image_compress`). Isso é
compensado por correr num isolate e pela redução prévia do `image_picker`.

**Guardar** (`DataProvider.saveMovie`)

1. Um filme novo recebe logo o ID do Firestore (`FirestoreService.newMovieId`,
   sem gravar nada). O `addMovie` usa esse ID.
2. O poster é enviado para `users/{uid}/posters/{movieId}_{n}.jpg`, em que
   `n` é o instante do upload em milissegundos. A barra de progresso segue
   os `snapshotEvents` do upload ("A enviar o poster... 45%").
3. O filme é gravado no Firestore com `posterUrl` (link de download) e
   `posterPath`.

Cada upload tem um nome novo (`_{n}`) para nunca escrever por cima do poster
antigo. Assim, o antigo só é apagado depois de o filme estar gravado com o
novo, e, se gravar falhar, o filme continua com o poster antigo intacto. Com
um nome fixo, o upload substituía o ficheiro e o link antigo deixava de
funcionar.

**Ficheiros órfãos** (`PosterCleanup`, em `lib/services/storage_service.dart`)

| Situação | O que é apagado no Storage |
|----------|----------------------------|
| Apagar um filme | O poster dele, depois de o filme ser apagado |
| Trocar o poster | O antigo, só depois de o filme ficar gravado com o novo |
| Remover o poster | O antigo, depois de gravar o filme sem poster |
| Upload correu bem, mas gravar no Firestore falhou | O poster acabado de enviar (o filme fica como estava) |
| Upload correu bem, mas não foi possível obter o link | O ficheiro enviado |

Estas limpezas correm em segundo plano. Uma falha a apagar (por exemplo, sem
rede) fica registada no log e **nunca** impede a operação principal. Só são
apagados ficheiros dentro de `users/{uid}/posters/` (`isPosterPathOf`).

**Sem rede e outros erros**

- Antes do upload, a app confirma se o Storage está acessível. Sem rede, o
  Storage desiste ao fim de 30 segundos (`storageRetryTime`), em vez dos 10
  minutos por omissão.
- Se o upload falhar, nada é gravado e aparece o diálogo **Poster não
  enviado**, com a razão ("Sem ligação à Internet: o poster só pode ser
  enviado com rede."). A opção **Guardar sem o poster** grava o filme sem o
  poster novo (numa edição, fica o que já tinha) e avisa que pode ser
  acrescentado mais tarde. **Voltar** mantém o formulário com o poster
  escolhido, para tentar de novo.
- Há mensagens em português para: permissão da câmara ou das fotos recusada,
  dispositivo sem câmara, câmara ou galeria fechada sem escolher nada, imagem
  que não se consegue abrir, upload recusado pelo servidor e falta de espaço.
- Ao carregar um poster (lista e detalhes) aparece um indicador. Se falhar
  (sem rede ou ficheiro apagado), aparece um ícone de imagem partida e, nos
  detalhes, "Não foi possível carregar o poster.". Os filmes sem poster
  mostram o ícone por omissão (na lista, com a cor do estado).

**Câmara e bloqueio com biometria**: o tempo com a câmara ou a galeria
abertas não conta para o bloqueio de 30 segundos
(`PosterPickerService.isPicking`, consultado pelo `AuthGate`).

**Configuração nativa** (pedida pela documentação das versões instaladas:
`image_picker` 1.2.4, `image_picker_android` 0.8.13+25, `firebase_storage`
14.2.0):

- **Android**: não é preciso nada. O `image_picker` usa as intents da câmara
  e da galeria (Photo Picker no Android 13+), sem permissões no manifesto. O
  `minSdk` 24 pedido pelo `image_picker_android` e pelo `firebase_storage` é
  o valor por omissão do Flutter 3.47. Para o caso de o Android fechar a app
  enquanto a câmara está aberta, o formulário chama `retrieveLostData()` ao
  abrir e recupera a foto.
- **iOS** (a app não está configurada para iOS, mas fica preparada):
  `NSCameraUsageDescription` e `NSPhotoLibraryUsageDescription` em
  `ios/Runner/Info.plist`.

**Limitações**

- Sem rede, um poster removido ou de um filme apagado não é apagado do
  Storage (fica registado no log) e fica órfão.
- Os posters não ficam em cache no disco: sem rede, os que ainda não foram
  vistos nesta sessão aparecem com o ícone de erro.
- Um poster novo só pode ser enviado com rede (o Storage, ao contrário do
  Firestore, não guarda uploads para mais tarde).

## Dependências

`firebase_core`, `cloud_firestore`, `firebase_auth`, `google_sign_in`, `provider`,
`http`, `shared_preferences` (cache das citações e definições), `local_auth` e
`local_auth_android` (biometria; o segundo só para os textos do diálogo em
português), `firebase_storage` (posters), `image_picker` (câmara e galeria),
`image` (compressão dos posters) e `cupertino_icons`.
