# i2i-oracle

A Spring Boot project for Oracle integration providing a simple book API.

## Project structure

- `src/main/java/com/i2i/oracle` - application entry point and controllers
- `src/main/resources` - application config and Flyway migrations
- `Dockerfile`, `docker-compose.yml` - containerization setup

## Build

```bash
dotnet mvn package
```

## Run

```bash
java -jar target/rdbms-oracle-1.0.0.jar
```
