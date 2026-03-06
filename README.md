# Conteúdos 📖

 * [Tecnologias utilizadas](#tecnologias-utilizadas-)
 * [Pré-requisitos](#pré-requisitos-)
 * [Rodando o projeto](#rodando-o-projeto-️)
    *[.env](#env-)
 * [Explicação do BFF por diretório](#explicação-superficial-de-classes-e-métodos-dos-diretórios-)
 * [Vídeos e referências](#vídeos-e-referências-️)


# Tecnologias utilizadas 📱
<div style="display: inline_block">
  <img align="center" alt="Java_Icon" height="70" width="70" src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/java/java-original-wordmark.svg" />
  <img align="center" alt="Spring_Icon" height="50" width="50" src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/spring/spring-original.svg" />
  <img align="center" alt="Maven_Icon" height="75" width="75" src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/maven/maven-original-wordmark.svg" />
  <img align="center" alt="Keycloak_Icon" height="65" width="65" src="https://img.icons8.com/?size=100&id=37PBwQwtRMDZ&format=png&color=000000" />
  <img align="center" alt="Docker_Icon" height="65" width="65" src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/docker/docker-plain-wordmark.svg" />
</div>

# Pré-requisitos 🔍
 - Possuir Java 21
 - Possuir Maven instalado
 - Possuir Docker instalado

# Rodando o projeto 🛠️

Você pode ver como rodar o projeto [aqui](../../../README.md).

### .env 🔒
Crie um arquivo .env na raiz do projeto --- Pasta que contém o pom.xml

Copie as propriedades do .env.example e cole no .env.

Cole a Client Secret do admin-cli do Keycloak nesta propriedade.

Verifique se a client secret está diferente de asteriscos: *******
Se estiver desta forma, clique em Regenerate, em Client Secret, no keycloak. Copie novamente e cole na propriedade.

# Explicação do BFF por diretório 📄

No desenvolvimento do BFF, diversas classes foram construídas, separada por diretórios relacionados às suas especificações como: config, controller, model, service. Dentro de cada diretório está presente diversas classes que serão explicadas, superficialmente, suas funcionalidades.

## Diretório Config:

Neste diretório, tudo que está relacionado a configuração do sistema está presente nele.

#### CorsConfig:
```
@Configuration
public class CorsConfig implements WebMvcConfigurer {

    @Override
    public void addCorsMappings(CorsRegistry registry) {
        registry.addMapping("/**") // permite CORS para todas as rotas
                .allowedOrigins("http://localhost:5173") // ou "*" para liberar para qualquer origem
                .allowedMethods("GET", "POST", "PUT", "DELETE", "OPTIONS")
                .allowedHeaders("*")
                .allowCredentials(true);
    }
}
```

**CORS** é um mecanismo de segurança que controla o acesso a recursos de diferentes origens, especificando quais origens podem acessar seus recursos. No caso deste trecho de código, é definido que para qualquer rota do projeto, a única origem com permissão de ter acesso ao projeto é a "http://localhost:5173" (frontend), sendo permitido que esta rota realize diferntes tipos de métodos contanto que tenha as credencias corretas.

#### CustomOAuth2SuccessHandler:
```
@Component
public class CustomOAuth2SuccessHandler implements AuthenticationSuccessHandler {

    private final RedisSessionService redisSessionService;
    private final OAuth2AuthorizedClientService oAuth2AuthorizedClientService;
    private final OAuth2AuthorizedClientService authorizedClientService;

    public CustomOAuth2SuccessHandler(RedisSessionService redisSessionService, OAuth2AuthorizedClientService oAuth2AuthorizedClientService, OAuth2AuthorizedClientService authorizedClientService) {
        this.redisSessionService = redisSessionService;
        this.oAuth2AuthorizedClientService = oAuth2AuthorizedClientService;
        this.authorizedClientService = authorizedClientService;
    }

    @Override
    public void onAuthenticationSuccess(HttpServletRequest request, HttpServletResponse response, Authentication authentication) throws IOException, ServletException {

        OAuth2AuthenticationToken authToken = (OAuth2AuthenticationToken) authentication;
        OidcUser user = (OidcUser) authToken.getPrincipal();

        OAuth2AuthorizedClient client = authorizedClientService.loadAuthorizedClient(authToken.getAuthorizedClientRegistrationId(), authToken.getName()); // Pega as informações de um usuário autenticado pelo seu token

        String accessToken = client.getAccessToken() != null ? client.getAccessToken().getTokenValue() : null; // Passa esse Token para uma string
        String refreshToken = client.getRefreshToken() != null ? client.getRefreshToken().getTokenValue() : null;

        if (accessToken == null) {
            throw new IllegalStateException("Acess token null - failed to login"); // Verifica se, caso o token de acesso seja nulo, mensagem de erro
        }

        String sessionId = UUID.randomUUID().toString(); // Cria uma sessão
        redisSessionService.saveSession(sessionId, accessToken, refreshToken); // Salva as informações dessa sessão em um Redis

        response.setHeader("Set-Cookie", "session-id=" + sessionId + "; HttpOnly; Secure; Path=/");
        response.sendRedirect("http://localhost:5173");
    }
}
```

Esta classe define o comportamento da aplicação após a autenticação bem-sucedida do usuário. Dentro desta classe há o método onAuthenticationSuccess que pega as informações do usuário autenticado por meio do token do usuário, passa esse Token para um string, cria uma sessão e salva as informações da sessão no Redis.

#### KeycloakConfig:

```
@Configuration
public class KeycloakConfig {

    @Value("${keycloak.client-id}")
    private String clientId;

    @Value("${keycloak.server}")
    private String serverUrl;

    @Value("${keycloak.realm}")
    private String realmName;

    @Value("${keycloak.client-secret}")
    private String clientSecret;

    @Value("${keycloak.grant-type}")
    private String grantType;

    @Value("${keycloak.username}")
    private String username;

    @Value("${keycloak.password}")
    private String password;


    @Bean
    public Keycloak keycloak() {
        return KeycloakBuilder.builder()
                .clientId(clientId)
                .clientSecret(clientSecret)
                .grantType("client_credentials")
                .realm(realmName)
                .serverUrl(serverUrl)
                .build();
    }
}
```

Classe que configura o keycloak com as informações indicadas no application.properties dentro da pasta resources, permitinddo assim, acessar o keycloak que, no estágio de produção, roda no Docker.

#### SecurityConfig:

``` 
@Configuration
@Slf4j
public class SecurityConfig {

    @Autowired
    @Lazy
    private CustomOAuth2SuccessHandler successHandler;

    @Bean
    public OAuth2AuthorizedClientService authorizedClientService(ClientRegistrationRepository clientRegistrationRepository) {
        return new InMemoryOAuth2AuthorizedClientService(clientRegistrationRepository);
    }

    @Bean
    public SecurityFilterChain securityFilterChain(HttpSecurity http) throws Exception {
        http
                .authorizeHttpRequests(auth -> auth
                        .requestMatchers("/user/interprete", "/oauth2/**", "/login/**", "/auth/**").permitAll()
                        .requestMatchers("/audiencia", "/audiencia/**").hasRole("SERVIDOR")
                        .requestMatchers("/audiencia/*").hasAnyRole("SERVIDOR", "INTERPRETE")
                        .requestMatchers("/user/servidor").hasRole("ADMIN")
                        .requestMatchers(HttpMethod.POST, "/user/interprete").permitAll()
                        .anyRequest().authenticated()
                )
                .csrf(AbstractHttpConfigurer::disable)
                .oauth2Login(oauth -> oauth
                        .successHandler(successHandler)
                        .userInfoEndpoint(userInfo -> userInfo.oidcUserService(this.oidcUserService()))
                );


        return http.build();
    }


    private AccessToken getToken(String token) throws VerificationException {
        return TokenVerifier.create(token, AccessToken.class).getToken();
    }

    private OAuth2UserService<OidcUserRequest, OidcUser> oidcUserService(){
        final OidcUserService delegate = new OidcUserService();
        return (userRequest ) -> {
            OidcUser oidcUser = delegate.loadUser(userRequest);
            List<GrantedAuthority> mappedAuthorities = new ArrayList<>(oidcUser.getAuthorities());

            OAuth2AccessToken accessToken = userRequest.getAccessToken();
            try {
                AccessToken token = getToken(accessToken.getTokenValue());
                Set<String> roles = token.getRealmAccess().getRoles();
                roles.forEach(role -> {
                    SimpleGrantedAuthority authority = new SimpleGrantedAuthority("ROLE_" + role);
                    mappedAuthorities.add(authority);
                });
            } catch (VerificationException e) {
                throw new RuntimeException(e);
            }

            ClientRegistration.ProviderDetails providerDetails = userRequest.getClientRegistration().getProviderDetails();
            String userNameAttributeName = providerDetails.getUserInfoEndpoint().getUserNameAttributeName();
            if (StringUtils.hasText(userNameAttributeName)) {
                oidcUser = new DefaultOidcUser(mappedAuthorities, oidcUser.getIdToken(), oidcUser.getUserInfo(), userNameAttributeName);
            } else {
                oidcUser = new DefaultOidcUser(mappedAuthorities, oidcUser.getIdToken(), oidcUser.getUserInfo());
            }
            return oidcUser;
        };
    }
}
```

Classe que configura o sistema de segurança do Spring Security. Possui o objeto SecurityFilterChain que tem a função de definir a sequência de filtros de segurança aplicados a uma requisição HTTP. Também possui o método getToken que retorna o Token criado e o método oidcUserService que reconstrói um usuário que será usado pelo Spring Security durante o login via OpenID Connect (OIDC) quando o Keycloak é o provedor de autenticação seguindo as seguintes etapas: Delega para o OidcUserService (delegate) buscar os dados básicos do usuário no Keycloak, adiciona as roles (presentes no token do usuário) do Keycloak ao usuário autenticado e atribui suas novas roles, ID Token e Informações, devolvendo esse OidcUser para ser usado pelo Spring Security durante a sessão. 

## Diretório Controller:

Neste diretório, todas as classes que realizam o controle de autenticação, do usuário e da audiência estão presentes.

#### AuthController:

```
@Controller
@RequestMapping("/auth")
public class AuthController {

    @Autowired
    private OAuth2AuthorizedClientService authorizedClientService;

    @Autowired
    private RestTemplate restTemplate;


    @GetMapping("/roles")
    public ResponseEntity<?> getRoles(@AuthenticationPrincipal OAuth2User user){
        Collection<?> roles = user.getAuthorities(); 
        return ResponseEntity.ok(roles);
    }

    @GetMapping("/session")
    public ResponseEntity<?> getSession(HttpServletRequest request) { // Redireciona para a sessão com as informações necessárias
        HttpSession session = request.getSession(false);
        if (session != null) {
            OidcUser user = (OidcUser) SecurityContextHolder.getContext().getAuthentication().getPrincipal();

            List<String> roles = user.getAuthorities().stream().map(GrantedAuthority::getAuthority).toList();
            UserData userData = new UserData(user.getEmail(), roles);

            ResponseEntity<String> response = restTemplate.postForEntity("http://localhost:8081/api/v1/auth/me", userData, String.class);

            Map<String, Object> sessionInfo = new HashMap<>();
            sessionInfo.put("id", response.getBody());
            sessionInfo.put("username", user.getPreferredUsername());
            sessionInfo.put("email", user.getEmail());
            sessionInfo.put("access_token", user.getIdToken().getTokenValue());

            return ResponseEntity.ok(sessionInfo);
        }
        return ResponseEntity.status(401).body("No session found");
    }

    @GetMapping("/redirect")
    public String redirectToKeycloak() { // Redireciona para a página de login
        return "redirect:/oauth2/authorization/keycloak";
    }

    @PostMapping("/logout")
    public ResponseEntity<?> logout(HttpServletRequest request) { // Redireciona após dar logout
        HttpSession session = request.getSession(false);
        if (session != null) {
            session.invalidate();
        }
        return ResponseEntity.ok("User logged out");
    }

}
```

Esta classe tem diversas funções como: Receber as roles dos usuários, Redirecionar para a sessão as informações do usuário, redirecionar para o Keycloak para realizar o login e logout.

#### HearingController:

```
@RestController
@RequestMapping("/audiencia")
@RequiredArgsConstructor
public class HearingController {

    private final String BACKEND_URL = "http://localhost:8081/api/v1/audiencia";

    private final RestTemplate restTemplate;
    private HearingServiceImpl hearingService = new  HearingServiceImpl();

    @PostMapping("/servidor/{id}")
    public ResponseEntity<?> createHearing(@RequestBody HearingRecord audiencia, /*@RequestPart MultipartFile pdf,*/ @PathVariable Integer id) throws JsonProcessingException {
        try {

            ResponseEntity<String> backendResponse = restTemplate.postForEntity(BACKEND_URL + "/servidor/" + id, audiencia, String.class);

            return ResponseEntity.status(backendResponse.getStatusCode()).build();

        } catch ( HttpClientErrorException ex) {
            String backendErrorJson = ex.getResponseBodyAsString();
            HttpStatus status = (HttpStatus) ex.getStatusCode();

            return ResponseEntity.status(status).body(backendErrorJson);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body("{\"Error\": \"Erro inesperado no BFF.\"}");
        }
    }

    @GetMapping("/{id}")
    public ResponseEntity<?> getHearing(@PathVariable Integer id){
        try {
            ResponseEntity<String> backendResponse = restTemplate.getForEntity(BACKEND_URL + "/" + id, String.class);
            return ResponseEntity.status(backendResponse.getStatusCode()).body(backendResponse.getBody());

        }  catch ( HttpClientErrorException ex) {
            String backendErrorJson = ex.getResponseBodyAsString();
            HttpStatus status = (HttpStatus) ex.getStatusCode();

            return ResponseEntity.status(status).body(backendErrorJson);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body("{\"Error\": \"Erro inesperado no BFF.\"}");
        }
    }

    @GetMapping("/servidor/{id}")
    public ResponseEntity<?> getAllHearings(@PathVariable Integer id){
        try {
            ResponseEntity<String> backendResponse = restTemplate.getForEntity(BACKEND_URL + "/servidor/" + id, String.class);
            return ResponseEntity.status(backendResponse.getStatusCode()).body(backendResponse.getBody());

        } catch ( HttpClientErrorException ex) {
            String backendErrorJson = ex.getResponseBodyAsString();
            HttpStatus status = (HttpStatus) ex.getStatusCode();

            return ResponseEntity.status(status).body(backendErrorJson);
        } catch (Exception e) {
            throw new RuntimeException(e);
        }
    }
}
```

Esta classe tem a função de pegar as informações fornecidas no frontend e enviá-las para o backend após checar a segurança da informação enviada. Tem como métodos: Redirecionar as informações de criação da audiência, receber o id da audiência salva no backend e receber o id de todas as audiências salvas no backend.

#### UserController:

```
@RestController
@RequestMapping("/user")
public class UserController {

    private final String BACKEND_URL = "http://localhost:8081/api/v1";
    private final UserService userService;
    private final RestTemplate restTemplate;
    private UserServiceImpl userServiceImpl;

    @Autowired
    UserController(UserService userService, RestTemplate restTemplate, UserServiceImpl userServervice) {
        this.userService = userService;
        this.restTemplate = restTemplate;
        this.userServiceImpl = userServervice;
    }


    @PostMapping("/interprete")
    public ResponseEntity<?> createInterprete(@RequestPart InterpreteRequest interprete, @RequestPart MultipartFile foto, @RequestPart MultipartFile pdf, HttpServletRequest servletRequest) throws JsonProcessingException {
        try {
            userService.registerKeycloakUser(interprete);
            ResponseEntity<String> backendResponse = restTemplate.postForEntity(BACKEND_URL + "/interprete", userServiceImpl.createRequestFormData(interprete, foto, pdf), String.class);

            userServiceImpl.verifyBackendError(backendResponse, interprete);

            return ResponseEntity.status(backendResponse.getStatusCode())
                    .body(backendResponse.getBody());

            // Trecho para tratamento de erro (Revisar posteriormente)
        } catch (HttpClientErrorException | HttpServerErrorException ex) {
            // Recebe resposta do backend como JSON
            String backendErrorJson = ex.getResponseBodyAsString();
            HttpStatus status = (HttpStatus) ex.getStatusCode();

            // Repassa JSON para o frontend
            return ResponseEntity.status(status).body(backendErrorJson);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body("{\"Error\": \"Erro inesperado no BFF.\"}" + e.getMessage());
        }
    }

    @GetMapping("/sendCookieToBack")
    public ResponseEntity<?> sendCookie(@RequestHeader HttpHeaders headers){
        try {
            List<String> cookie = headers.get("cookie");

            if (cookie == null || cookie.isEmpty()){
                throw new RuntimeException("Cookie não encontrado no BFF.");
            }

            HttpEntity<String> cookieHeader = userServiceImpl.createCookieHeader(cookie.get(0));
            ResponseEntity<String> response = restTemplate.postForEntity(BACKEND_URL + "/interprete/getEmailInterpreteFromCookie", cookieHeader, String.class);

            return ResponseEntity.ok(response.getBody());
        } catch (HttpClientErrorException | HttpServerErrorException ex) {
            // Recebe resposta do backend como JSON
            String backendErrorJson = ex.getResponseBodyAsString();
            HttpStatus status = (HttpStatus) ex.getStatusCode();

            // Repassa JSON para o frontend
            return ResponseEntity.status(status).body(backendErrorJson);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body("{\"Error\": \"Erro inesperado no BFF.\"}" + e.getMessage());
        }


    }


    @PostMapping("/servidor")
    public ResponseEntity<?> createServidor(@RequestBody ServidorRequest servidor) {
        try {
            userService.registerKeycloakUser(servidor);
            ResponseEntity<String> backendResponse = restTemplate.postForEntity(BACKEND_URL + "/servidor", servidor, String.class);

            return ResponseEntity.status(backendResponse.getStatusCode())
                    .body(backendResponse.getBody());

            // Trecho para tratamento de erro (Revisar posteriormente)
        } catch (HttpClientErrorException | HttpServerErrorException ex) {
            // Recebe resposta do backend como JSON
            String backendErrorJson = ex.getResponseBodyAsString();
            HttpStatus status = (HttpStatus) ex.getStatusCode();

            // Repassa JSON para o frontend
            return ResponseEntity.status(status).body(backendErrorJson);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body("{\"Error\": \"Erro inesperado no BFF.\"}" + e.getMessage());
        }
    }

    // Quase a mesma coisa que o Post, diferença é que o RestTemplate não possui putForEntity, mas sim, exchange que suporta PUT, PATCH e DELETE.
    // Neste caso, estamos trabalhando com o put para alteração das informações de usuário.
    @PutMapping("/interprete")
    public ResponseEntity<?> updateInterprete(@RequestPart InterpreteRequest interprete, @RequestPart MultipartFile foto, @RequestPart MultipartFile pdf, HttpServletRequest servletRequest) throws JsonProcessingException {
        try {
            // Resquest das informações, necessário o requestEntity para o Spring construir o header e body que será lido
            //diferente do método post que tem alta abstração e consege por si só coanstruir o header e body  das informações.
            HttpEntity<MultiValueMap<String, Object>> requestEntity = userServiceImpl.createRequestFormData(interprete, foto, pdf);

            // Define header como tipo multipart/form-data
            HttpHeaders headers = new HttpHeaders();
            headers.setContentType(MediaType.MULTIPART_FORM_DATA);

            ResponseEntity<String> backendResponse = restTemplate.exchange(BACKEND_URL + "/interprete", HttpMethod.PUT, requestEntity, String.class);

            return ResponseEntity.status(backendResponse.getStatusCode())
                    .body(backendResponse.getBody());

        } catch (HttpClientErrorException | HttpServerErrorException ex) {
            // Recebe resposta do backend como JSON
            String backendErrorJson = ex.getResponseBodyAsString();
            HttpStatus status = (HttpStatus) ex.getStatusCode();

            // Repassa JSON para o frontend
            return ResponseEntity.status(status).body(backendErrorJson);
        } catch (Exception e) {
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body("{\"Error\": \"Erro inesperado no BFF.\"}" + e.getMessage());
        }
    }

    // USANDO GET PARA RETORNAR QUE O INTÉRPRETE ACEITOU (adicionado à lista de aceitação do intérprete)
    @GetMapping("/audiencia/{idAudiencia}/interprete/{idInterprete}/accepted")
    public ResponseEntity getHearingAccepted(@PathVariable Integer idAudiencia, @PathVariable Integer idInterprete, @RequestHeader HttpHeaders headers) {
        List<String> cookie = headers.get("cookie");

        if (cookie == null || cookie.isEmpty()){
            throw new RuntimeException("Cookie não encontrado no BFF.");
        }

        HttpEntity<String> cookieHeader = userServiceImpl.createCookieHeader(cookie.get(0));
        ResponseEntity<String> response = restTemplate.postForEntity(BACKEND_URL + "/audiencia/" + idAudiencia + "/interprete/" + idInterprete + "/accepted", cookieHeader, String.class);

        return ResponseEntity.status(HttpStatus.OK).body(cookieHeader); // Devolve o status e o body

    }
}
```

Esta classe tem a função de pegar as informações fornecidas no frontend e enviá-las para o backend após checar a segurança da informação enviada. Tem como métodos: Redirecionar as informações de criação do usuário, enviar o cookie do usuário para o backend, redirecionar as informações de criação do servidor, redirecionar as informações que devem ser atualizadas do usuário e verificar se o intérprete aceitou participar da audiência para ser adicionado no backend à lista de aceitação de intérprete.

## Diretório Model:

Extremamente semelhantes entre si, são arquivos tipo record (um tipo de classe que não se pode alterar as informações das variáveis) que recebem as informações do frontend, às separam em cada variável da classe e são tratadas no BFF para serem redirecionadas ao backend.

## Diretório Service:

Este direório possui diversos arquivos tipo interface (um tipo de classe que define os métodos que uma classe deve ter sem implementá-las de fato) com os métodos implementados dentro do diretório impl. Dentro do diretório impl há HearingServiceImpl, RoleServiceImpl e UserServiceImpl. Objetivo é construir os serviços a serem realizados no site.

#### HearingServiceImpl:
```
@Service
public class HearingServiceImpl {

    // Colocando o MultipartFile pdf para a possibilidade de enviar arquivos sobre a audiência para o intérprete:
    // TODO: Verificar a necessidade de enviar o arquivo PDF para o Intérprete ler sobre a audiência.
    // TODO: Verificar porque o HttpEntity<> está dando erro aqui enquanto no UserServiceImpl funciona normalmente.
    public HttpEntity<MultiValueMap<String, Object>> createRequestFormData(HearingRecord audiencia, MultipartFile pdf) throws JsonProcessingException {

        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.MULTIPART_FORM_DATA);

        MultiValueMap<String, Object> body = new LinkedMultiValueMap<>();
        ObjectMapper mapper = new ObjectMapper();

        body.add("audiencia", new HttpEntity<>(mapper.writeValueAsString(audiencia), createJsonPartHeader()));

        body.add("pdf", new HttpEntity<>(pdf.getResource(), createFilePartHeader(pdf.getContentType(), pdf.getOriginalFilename())));

        HttpEntity<MultiValueMap<String, Object>> request = new HttpEntity<>(body, headers);

        return request;
    }

    public HttpHeaders createJsonPartHeader() {
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        return headers;
    }

    public HttpHeaders createFilePartHeader(String contentType, String filename) {
        String name = "";

        if (contentType.contains("pdf")) {
            name = "pdf";
        }

        HttpHeaders headers = new HttpHeaders();
        headers.setContentDispositionFormData(name, filename);
        return headers;
    }
}
```

Classe que implementa o método presente no arquivo tipo Interface HearingService, sendo função desse método: Construir um request em JSON das informações na criação da audiência que será enviado para o backend armazenar.

#### RoleServiceImpl:

```
@Service
@Slf4j
public class RoleServiceImpl implements RoleService {

    @Value("${keycloak.realm}")
    private String realm;
    private final Keycloak keycloak;

    @Autowired
    public RoleServiceImpl(Keycloak keycloak) {
        this.keycloak = keycloak;
    }

    @Override
    public RoleResource getRoleResource(String role) {
        return keycloak.realm(realm).roles().get(role);
    }

    @Override
    public RoleRepresentation getRoleRepresentation(String role) {
        RoleResource roleResource = getRoleResource(role);
        return roleResource.toRepresentation();
    }

    @Override
    public void assignRole(String role, String userEmail) {
        RoleRepresentation roleRepresentation = getRoleRepresentation(role);

        UsersResource users = keycloak.realm(realm).users();

        String userId = users.searchByEmail(userEmail, true).get(0).getId();

        UserResource user = users.get(userId);

        user.roles().realmLevel().add(List.of(roleRepresentation));

    }
}
```

Classe que implementa os métodos presentes no arquivo tipo Interface RoleService, sendo função desses métodos: Construir um request em JSON das roles do usuário definidas pelo keycloak ou atribuir uma role do keycloak ao usuário.

#### UserServiceImpl:

```
@Service
@Slf4j
public class UserServiceImpl implements UserService {

    @Value("${keycloak.realm}")
    private String realm;
    private final Keycloak keycloak;

    public RoleService roleService;


    public UserServiceImpl(Keycloak keycloak, RoleService roleService){
        this.roleService = roleService;
        this.keycloak = keycloak;
    }

    @Override
    public void registerKeycloakUser(InterpreteRequest interprete){
        KeycloakUser user = new KeycloakUser(interprete.email(), interprete.senha(), interprete.confirmar_senha(), interprete.nome(), interprete.sobrenome(), "INTERPRETE", interprete.cpf());
        createUser(user);
    }

    @Override
    public void registerKeycloakUser(ServidorRequest servidor) {
        KeycloakUser user = new KeycloakUser(servidor.email(), servidor.senha(), servidor.confirmar_senha(), servidor.email(), servidor.email(), "SERVIDOR", null);
        createUser(user);
    }

    @Override
    public void createUser(KeycloakUser user) {

        if (!Objects.equals(user.confirmar_senha(), user.senha())){
            throw new RuntimeException("As senhas não estão iguais");
        }
        UserRepresentation userRepresentation = new UserRepresentation();
        userRepresentation.setEnabled(true);
        userRepresentation.setEmail(user.email());
        userRepresentation.setFirstName(user.nome());
        userRepresentation.setLastName(user.sobrenome());
        userRepresentation.setUsername(user.email());
        userRepresentation.setEmailVerified(false);

        if (user.cpf() != null){
            if (!ehUmCpfValido(user.cpf())){
                throw new RuntimeException("Cpf inválido.");
            }

            Map<String, List<String>> attributes = new LinkedHashMap<>();
            attributes.put("cpf", List.of(user.cpf()));
            userRepresentation.setAttributes(attributes);
        }

        CredentialRepresentation credentialRepresentation = new CredentialRepresentation();
        credentialRepresentation.setValue(user.senha());
        credentialRepresentation.setType(CredentialRepresentation.PASSWORD);

        userRepresentation.setCredentials(List.of(credentialRepresentation));

        UsersResource usersResource = getUserResource();

        Response response = usersResource.create(userRepresentation);
        roleService.assignRole(user.role(), userRepresentation.getEmail());

        log.info("Response Status Code :" + response.getStatus());

        if(!Objects.equals(201, response.getStatus())) {
            throw new RuntimeException("Status code: " + response.getStatus());
        }

        log.info("Usuário criado no keycloak.");

//        List<UserRepresentation> userRepresentations = usersResource.searchByUsername(user.email(), true);
//        UserRepresentation userRepresentation1 = userRepresentations.get(0);

//        sendVerificationEmail(userRepresentation1.getId());

    }

    @Override
    public void sendVerificationEmail(String userId) {
        UsersResource usersResource = getUserResource();
        usersResource.get(userId).sendVerifyEmail();
    }

    public UsersResource getUserResource() {
        return keycloak.realm(realm).users();
    }


    public HttpEntity<MultiValueMap<String, Object>> createRequestFormData(InterpreteRequest user, MultipartFile foto, MultipartFile pdf) throws JsonProcessingException {

        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.MULTIPART_FORM_DATA);

        MultiValueMap<String, Object> body = new LinkedMultiValueMap<>();
        ObjectMapper mapper = new ObjectMapper();

        body.add("user", new HttpEntity<>(mapper.writeValueAsString(user), createJsonPartHeader()));

        body.add("foto", new HttpEntity<>(foto.getResource(), createFilePartHeader(foto.getContentType() ,foto.getOriginalFilename())));

        body.add("pdf", new HttpEntity<>(pdf.getResource(), createFilePartHeader(pdf.getContentType(), pdf.getOriginalFilename())));


        HttpEntity<MultiValueMap<String, Object>> request = new HttpEntity<>(body, headers);

        return request;
    }

    public HttpEntity<String> createCookieHeader(String cookie){
        HttpHeaders header = new HttpHeaders();

        header.setAccept(Arrays.asList(MediaType.APPLICATION_JSON));
        header.setContentType(MediaType.APPLICATION_JSON);
        header.set("Cookie", cookie);

        HttpEntity<String> cookieHeader = new HttpEntity<String>("parameters", header);

        return cookieHeader;
    }

    public HttpHeaders createJsonPartHeader() {
        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.APPLICATION_JSON);
        return headers;
    }

    public HttpHeaders createFilePartHeader(String contentType,String filename) {
        String name;

        if (contentType.contains("image")){
            name = "foto";
        }
        else {
            name = "pdf";
        }

        HttpHeaders headers = new HttpHeaders();
        headers.setContentType(MediaType.valueOf(contentType));
        headers.setContentDispositionFormData(name, filename);
        return headers;
    }

    public Boolean ehUmCpfValido(String cpf){
        String[] caracteresCpf = cpf.split("");

        if (!cpfPossuiTamanhoCerto(cpf)){
            return false;
        }

        if (!cpfContemNumeros(caracteresCpf)){
            return false;
        }

        Integer[] numerosCpf = Arrays.stream(caracteresCpf).map(Integer::parseInt).toArray(Integer[]::new);

        if (ehTodosIguais(numerosCpf)){
            return false;
        }
        if (!calculoCpfValido(numerosCpf)){
            return false;
        }

        return true;
    }

    private Boolean ehTodosIguais(Integer[] cpf){
        Boolean todosIguais = true;

        Integer numero = cpf[0];
        for (int i = 1; i < cpf.length; i++){
            if (!numero.equals(cpf[i])){
                todosIguais = false;
            }
        }
        return todosIguais;
    }

    private Boolean calculoCpfValido(Integer[] cpf){
        int verificadorUm;
        int soma = 0;

        int j = 0;
        for (int i = 10; i > 1; i--){
            soma+= i * cpf[j];
            j++;
        }

        verificadorUm = 11 - (soma % 11);

        if (verificadorUm >= 10){
            verificadorUm = 0;
        }

        soma = 0;

        j = 0;
        for (int i = 11; i > 1; i--){
            soma+= i * cpf[j];
            j++;
        }

        int verficadorDois = 11 - (soma%11);

        if (verficadorDois >= 10){
            verficadorDois = 0;
        }

        if (!(cpf[9] == verificadorUm && cpf[10] == verficadorDois)){
            return false;
        }

        return true;
    }

    private Boolean cpfPossuiTamanhoCerto(String cpf){
        return cpf.length() == 11;
    }

    private Boolean cpfContemNumeros(String[] caracteres){
        Boolean contemNumeros = true;

        for (int i = 0; i < caracteres.length; i++){
            if (!caracteres[i].matches("[0-9]")){
                contemNumeros = false;
            }
        }
        return contemNumeros;
    }

    public void verifyBackendError(ResponseEntity<String> backendResponse, InterpreteRequest interprete) {
        if (!hasBackendResponseError(backendResponse)){
            return;
        }
        deleteUserKeycloakByEmail(interprete.email());

    }

    private void deleteUserKeycloakByEmail(String email){
        if (email == null || email.equals("")){
            throw new RuntimeException("O email está nulo ou vazio.");
        }
        UserRepresentation userRepresentation = getUserResource().searchByEmail(email, true).get(0);

        if (userRepresentation == null){
            throw new RuntimeException("O usuário não foi registrado no keycloak.");
        }

        Response delete = getUserResource().delete(userRepresentation.getId());

        if (delete.getStatus() >= 400){
            throw new RuntimeException("Erro ao excluir usuário no keycloak.");
        }
    }

    private Boolean hasBackendResponseError(ResponseEntity<String> backendResponse){
        return backendResponse.getStatusCode().value() >= 400;
    }
}
```

Classe que implementa os métodos presentes no arquivo tipo Interface UserService, sendo função desses métodos: Registrar o usuário ao Keycloak com seus tipos de role, criar o usuário no keycloak, enviar um email de verificação ao usuário, verificar se o CPF é valido, deletar o usuário do Keycloak e construir um request em JSON das informações na criação do usuário que será enviado para o backend armazenar

# Vídeos e referências 📽️

Durante o desenvolvimento do BFF, diversos videos, documentações e sites foram utilizados para compreender melhor.

#### <a href="https://youtu.be/zGL8kxCEolE?si=ch0Y7eyRuR3L-jlY">Mastering Spring Boot & Keycloak: Comprehensive Tutorial for User Management & Security</a>

__Conteúdo do video:__ Neste video, é ensinado o desenvolvimento da parte de segurança usado no projeto do BFF e na criação de usuário para envio ao backend. Neste tutorial também é ensinado a configurar o Keycloak e desenvolver a segurança por endpoint, protegida pelo spring security.

#### <a href="https://www.youtube.com/watch?v=kkkQhR_9Be8&list=PLC8TqXFuvRUQt9fX5qeqjuGxuo_dM9Wvv">Projeto Web API Java Spring Boot</a>

__Conteúdo do video:__ Esta playlist apresenta todas as etapas no desenvolvimento do frontend e backend usando o java spring boot (Apesar de não ensinar sobre o BFF, auxilia na compreensão geral nas etapas de desenvolvimento e na ferramenta java Spring).

#### <a href="https://www.youtube.com/watch?v=h-9vhFeM3MY">Spring Security Architecture Explained</a>

__Conteúdo do video:__ Neste vídeo, o foco é explicar a arquitetura de segurança utilizada pelo Spring Security para entender o micro das ações tomadas pelo BFF já que o Spring Security torna cada etapa extremamente abstraído.

#### <a href="https://www.youtube.com/watch?v=UBUNrFtufWo">Session vs Token Authentication in 100 Seconds</a>

__Conteúdo do video:__ Este vídeo busca, em um tempo de 100 segundos, explicar como o token de atuenticação e a sessão interagem para a autenticação de usuário também explicando para que serve a sessão e o token.