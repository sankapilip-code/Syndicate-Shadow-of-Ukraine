# Сервер-посередник для спільної гри. Збирається з Relay.java, працює без прав root
FROM eclipse-temurin:21-jdk-alpine AS build
WORKDIR /src
COPY Relay.java .
RUN javac -d out Relay.java && printf 'Main-Class: Relay\n' > m.txt && jar cfm relay.jar m.txt -C out .

FROM eclipse-temurin:21-jre-alpine
COPY --from=build /src/relay.jar /app/relay.jar
USER 65534:65534
EXPOSE 24566/udp
ENTRYPOINT ["java", "-Xmx32m", "-jar", "/app/relay.jar", "24566"]
