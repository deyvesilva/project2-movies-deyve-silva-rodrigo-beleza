# Movie Tracker 🎬

Aplicação Flutter para gerir uma biblioteca pessoal de filmes, desenvolvida
para o Midterm de Sistemas Móveis Empresariais (ULHT).

Os filmes ficam guardados no **Cloud Firestore** (coleção `movies`) e a lista
é atualizada em tempo real. No topo do ecrã principal aparece uma citação
inspiradora obtida da API pública **ZenQuotes**.

Para usar a app é preciso iniciar sessão com **Firebase Authentication**
(email e password ou conta Google). Por agora, todos os utilizadores veem a
mesma coleção de filmes: os dados por utilizador são o passo seguinte.

## Ecrãs

| Ecrã | Ficheiro | Descrição |
|------|----------|-----------|
| Entrar | `lib/screens/auth/login_screen.dart` | Login com email e password, botão **Entrar com Google**, recuperação de password ("Esqueceste-te da password?") e ligação para o registo. |
| Criar conta | `lib/screens/auth/register_screen.dart` | Registo com email, password e confirmação. Envia o email de verificação, sem impedir a entrada na app. |
| Perfil | `lib/screens/profile/profile_screen.dart` | Email, se o email está verificado e fornecedor de login (Google ou email e password), com o botão **Terminar sessão**. Abre-se pelo ícone de perfil no ecrã principal. |
| Biblioteca (principal) | `lib/screens/home/home_screen.dart` | Citação da ZenQuotes, lista de filmes ordenada pela avaliação, botão para alternar a ordenação (crescente/decrescente), acesso ao perfil e botão **+** para adicionar um filme. |
| Detalhes do filme | `lib/screens/detail/movie_detail_screen.dart` | Mostra todos os dados do filme, com botões para editar e para apagar (com diálogo de confirmação). |
| Adicionar / Editar filme | `lib/screens/form/add_edit_screen.dart` | Formulário com título, realizador, género, duração, estado de visualização, avaliação (0 a 5 estrelas) e notas pessoais. Tem botões **Guardar Filme** e **Cancelar**. |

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
- **CRUD completo no Firestore**: criar, ler, editar e apagar filmes.
- **Lista em tempo real**: alterações no Firestore aparecem logo na lista.
- **Ordenação por avaliação**: crescente ou decrescente, a partir da barra superior.
- **Validação do formulário**:
  - o título e o realizador são obrigatórios e não podem conter só espaços;
  - a duração é opcional mas, se for preenchida, tem de ser um número inteiro positivo.
- **Confirmações**: diálogo antes de guardar uma edição e antes de apagar um filme.
- **Mensagens de resultado**: aviso de sucesso ao criar, editar e apagar.
- **Funcionamento sem rede**: as escritas no Firestore têm um tempo limite
  (8 segundos). Se o servidor não responder, a alteração fica guardada no
  dispositivo e a app avisa que será sincronizada quando houver ligação.
- **Erros compreensíveis**: os erros do Firebase (por exemplo `permission-denied`
  ou `unavailable`) são mostrados com mensagens em português, sem texto técnico.
- **Citação do dia**: pedida uma vez e guardada no Provider; o botão ↻ pede
  uma nova citação. Sem rede (tempo limite de 6 segundos) é mostrada uma
  citação offline.

## Estrutura de pastas

```
lib/
├── main.dart                         # Inicializa o Firebase e regista os Providers
├── firebase_options.dart             # Configuração gerada pelo FlutterFire CLI (só Android)
├── models/
│   └── movie.dart                    # Modelo Movie + conversão de/para Firestore
├── providers/
│   ├── auth_provider.dart            # Sessão: utilizador atual, login, registo e erros
│   ├── data_provider.dart            # Estado dos filmes, ordenação e operações CRUD
│   └── quote_provider.dart           # Guarda o pedido da citação da ZenQuotes
├── screens/
│   ├── auth/
│   │   ├── login_screen.dart         # Login (email/password e Google) e recuperação de password
│   │   └── register_screen.dart      # Registo com email de verificação
│   ├── home/
│   │   └── home_screen.dart          # Ecrã principal (lista de filmes)
│   ├── detail/
│   │   └── movie_detail_screen.dart  # Detalhes de um filme
│   ├── form/
│   │   └── add_edit_screen.dart      # Formulário para adicionar/editar
│   └── profile/
│       └── profile_screen.dart       # Dados da conta e "Terminar sessão"
├── services/
│   ├── auth_service.dart             # Firebase Auth e Google Sign-In
│   ├── firestore_service.dart        # Acesso à coleção "movies" do Firestore
│   └── api_service.dart              # Pedido HTTP à API ZenQuotes
├── utils/
│   ├── constants.dart                # Géneros, estados, tempos limite e tamanho mínimo da password
│   ├── error_messages.dart           # Converte erros do Firebase e do login em mensagens legíveis
│   └── validators.dart               # Validações dos formulários (filmes, email e password)
└── widgets/
    ├── common/
    │   └── quote_banner.dart         # Faixa com a citação e o botão "Nova citação"
    └── specific/
        └── movie_card.dart           # Cartão de um filme na lista
test/
├── auth_error_messages_test.dart     # Mensagens dos erros de autenticação
├── validators_test.dart              # Validações dos formulários
└── widget_test.dart                  # Testes unitários a Movie.fromFirestore e toFirestore
```

A gestão de estado usa o package **provider** (`AuthProvider`, `DataProvider` e `QuoteProvider`).

O `firebase_auth` também exporta uma classe `AuthProvider`. Por isso, os
ficheiros que importam o `firebase_auth` junto com o nosso provider importam
só o que precisam (`show User`), para não haver conflito de nomes.

Em `widgets/`, a pasta `common/` tem widgets que não dependem dos filmes e
podem ser usados em qualquer ecrã. A pasta `specific/` tem widgets ligados
ao domínio dos filmes.

## Modelo de dados

Cada documento da coleção `movies` tem os seguintes campos:

| Campo | Tipo | Descrição |
|-------|------|-----------|
| `title` | string | Título do filme |
| `director` | string | Realizador |
| `genre` | string | Género (Ação, Comédia, Drama, …) |
| `duration` | number | Duração em minutos (`0` se não for indicada) |
| `status` | string | `Quero ver`, `A ver` ou `Visto` |
| `rating` | number | Avaliação de 0.0 a 5.0 |
| `notes` | string | Notas pessoais |

O ID do filme é o ID do documento no Firestore.

## Configuração do Firebase

O projeto já inclui a configuração do Firebase para o projeto
**`movie-library-p2`**, gerada com o FlutterFire CLI **apenas para Android**:

- `lib/firebase_options.dart`: opções da app Android;
- `android/app/google-services.json`: configuração nativa do Android;
- `firebase.json`: registo da configuração usada pelo FlutterFire CLI.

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
   e ativar o **Cloud Firestore**.
2. Instalar as ferramentas e voltar a gerar a configuração:
   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```
3. Ativar os fornecedores Email/Password e Google em **Authentication**,
   registar a SHA-1 e descarregar de novo o `google-services.json`.
4. Os filmes ainda não estão separados por utilizador, por isso as regras do
   Firestore têm de permitir leitura e escrita na coleção `movies` (por
   exemplo, a utilizadores autenticados).
5. A lista é ordenada pelo campo `rating`, o que não exige índices compostos.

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
- **Endpoint usado:** `GET https://zenquotes.io/api/random`, que devolve uma
  citação aleatória (`q`) e o respetivo autor (`a`).
- **Onde é usada:** `lib/services/api_service.dart`, chamada através do
  `QuoteProvider` e mostrada pelo widget `QuoteBanner` no ecrã principal.

**Porque foi escolhida:**

- é gratuita e não precisa de chave de API nem de registo, por isso não há
  segredos no código;
- a resposta é um JSON simples, fácil de tratar com o package `http`;
- dá um toque pessoal ao ecrã principal sem interferir com os dados dos filmes;
- se o pedido falhar ou demorar, a app mostra uma citação offline e continua
  a funcionar normalmente.

A app mostra a indicação "Citações: zenquotes.io" para identificar a fonte.

## Dependências

`firebase_core`, `cloud_firestore`, `firebase_auth`, `google_sign_in`, `provider`,
`http` e `cupertino_icons`.
