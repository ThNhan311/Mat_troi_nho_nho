FROM eclipse-temurin:21-jdk AS build
WORKDIR /app

COPY backend/.mvn backend/.mvn
COPY backend/mvnw backend/pom.xml backend/
COPY database database/
RUN chmod +x backend/mvnw && cd backend && ./mvnw -B dependency:go-offline

COPY backend/src backend/src
RUN cd backend && ./mvnw -B package -DskipTests

FROM eclipse-temurin:21-jre
WORKDIR /app
COPY --from=build /app/backend/target/fitcenter-0.0.1-SNAPSHOT.jar app.jar

EXPOSE 18086
ENTRYPOINT ["java", "-jar", "app.jar"]
