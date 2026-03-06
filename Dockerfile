# Estágio 1: Compilação com Maven e JDK 21 (Eclipse Temurin)
# Usamos um "apelido" 'builder' para este estágio
FROM maven:3.9-eclipse-temurin-21 AS builder

# Define o diretório de trabalho dentro do contêiner
WORKDIR /app

# Copia o pom.xml para o contêiner e baixa as dependências
# Isso cria uma camada de cache para as dependências no Docker
COPY pom.xml .
RUN mvn dependency:go-offline

# Copia o restante do código-fonte da aplicação
COPY src ./src

# Compila a aplicação e gera o arquivo .jar, pulando os testes
RUN mvn clean install -DskipTests


# Estágio 2: Execução com JRE 21 mínimo (Alpine)
# Esta será a nossa imagem final, muito menor que a de compilação
FROM eclipse-temurin:21-jre-alpine

# Define o diretório de trabalho
WORKDIR /app

# Cria um usuário e grupo 'appuser' para não executar como root (boa prática de segurança)
RUN addgroup -S appgroup && adduser -S appuser -G appgroup
USER appuser

# -------------------------------------------------------------------------------------
# ATENÇÃO: Altere 'seu-projeto-*.jar' para o nome do JAR gerado pelo seu projeto!
# O nome geralmente está no formato 'artifactid-version.jar'
# O '*' ajuda a capturar a versão automaticamente.
# Copia o .jar do estágio 'builder' para a imagem final e renomeia para 'app.jar'
# -------------------------------------------------------------------------------------
COPY --from=builder /app/target/interpret-bff*.jar app.jar

# Comando para iniciar a aplicação quando o contêiner for executado
ENTRYPOINT ["java", "-jar", "app.jar"]