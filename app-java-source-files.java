// ============================================
// File: app/src/main/java/com/fsdi/redshift/RedshiftApiApplication.java
// ============================================

package com.fsdi.redshift;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;

@SpringBootApplication
public class RedshiftApiApplication {
    public static void main(String[] args) {
        SpringApplication.run(RedshiftApiApplication.class, args);
    }
}

// ============================================
// File: app/src/main/java/com/fsdi/redshift/config/RedshiftConfig.java
// ============================================

package com.fsdi.redshift.config;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import software.amazon.awssdk.regions.Region;
import software.amazon.awssdk.services.secretsmanager.SecretsManagerClient;
import software.amazon.awssdk.services.secretsmanager.model.GetSecretValueRequest;
import software.amazon.awssdk.services.secretsmanager.model.GetSecretValueResponse;

import javax.sql.DataSource;

@Slf4j
@Configuration
public class RedshiftConfig {

    @Value("${aws.region}")
    private String awsRegion;

    @Value("${aws.secrets.redshift}")
    private String secretName;

    @Bean
    public SecretsManagerClient secretsManagerClient() {
        return SecretsManagerClient.builder()
                .region(Region.of(awsRegion))
                .build();
    }

    @Bean
    public DataSource dataSource(SecretsManagerClient secretsManagerClient) {
        try {
            log.info("Fetching Redshift credentials from Secrets Manager: {}", secretName);
            
            GetSecretValueRequest getSecretValueRequest = GetSecretValueRequest.builder()
                    .secretId(secretName)
                    .build();

            GetSecretValueResponse getSecretValueResponse = secretsManagerClient.getSecretValue(getSecretValueRequest);
            String secret = getSecretValueResponse.secretString();

            ObjectMapper objectMapper = new ObjectMapper();
            JsonNode secretJson = objectMapper.readTree(secret);

            String endpoint = secretJson.get("endpoint").asText();
            String database = secretJson.get("database").asText();
            String username = secretJson.get("username").asText();
            String password = secretJson.get("password").asText();
            int port = secretJson.has("port") ? secretJson.get("port").asInt() : 5439;

            String host = endpoint;
            if (endpoint.contains(":")) {
                String[] parts = endpoint.split(":");
                host = parts[0];
                port = Integer.parseInt(parts[1]);
            }

            String jdbcUrl = String.format("jdbc:redshift://%s:%d/%s", host, port, database);
            
            log.info("Connecting to Redshift at: {}", jdbcUrl);

            DriverManagerDataSource dataSource = new DriverManagerDataSource();
            dataSource.setDriverClassName("com.amazon.redshift.jdbc42.Driver");
            dataSource.setUrl(jdbcUrl);
            dataSource.setUsername(username);
            dataSource.setPassword(password);

            log.info("Redshift DataSource configured successfully");
            return dataSource;

        } catch (Exception e) {
            log.error("Failed to configure Redshift DataSource", e);
            throw new RuntimeException("Failed to configure Redshift DataSource", e);
        }
    }
}

// ============================================
// File: app/src/main/java/com/fsdi/redshift/service/RedshiftService.java
// ============================================

package com.fsdi.redshift.service;

import lombok.extern.slf4j.Slf4j;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Map;

@Slf4j
@Service
public class RedshiftService {

    private final JdbcTemplate jdbcTemplate;

    public RedshiftService(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    public boolean testConnection() {
        try {
            String result = jdbcTemplate.queryForObject("SELECT 1", String.class);
            log.info("Redshift connection test successful: {}", result);
            return true;
        } catch (Exception e) {
            log.error("Redshift connection test failed", e);
            return false;
        }
    }

    public String getDatabaseVersion() {
        try {
            return jdbcTemplate.queryForObject("SELECT version()", String.class);
        } catch (Exception e) {
            log.error("Failed to get database version", e);
            throw new RuntimeException("Failed to get database version", e);
        }
    }

    public String getCurrentDatabase() {
        try {
            return jdbcTemplate.queryForObject("SELECT current_database()", String.class);
        } catch (Exception e) {
            log.error("Failed to get current database", e);
            throw new RuntimeException("Failed to get current database", e);
        }
    }

    public List<Map<String, Object>> listSchemas() {
        try {
            String sql = "SELECT schema_name FROM information_schema.schemata ORDER BY schema_name";
            return jdbcTemplate.queryForList(sql);
        } catch (Exception e) {
            log.error("Failed to list schemas", e);
            throw new RuntimeException("Failed to list schemas", e);
        }
    }

    public List<Map<String, Object>> listTables(String schemaName) {
        try {
            String sql = "SELECT table_name FROM information_schema.tables WHERE table_schema = ? ORDER BY table_name";
            return jdbcTemplate.queryForList(sql, schemaName);
        } catch (Exception e) {
            log.error("Failed to list tables for schema: {}", schemaName, e);
            throw new RuntimeException("Failed to list tables", e);
        }
    }

    public List<Map<String, Object>> executeQuery(String query) {
        try {
            log.info("Executing query: {}", query);
            return jdbcTemplate.queryForList(query);
        } catch (Exception e) {
            log.error("Failed to execute query: {}", query, e);
            throw new RuntimeException("Failed to execute query", e);
        }
    }

    public Long getTableRowCount(String schemaName, String tableName) {
        try {
            String sql = String.format("SELECT COUNT(*) FROM %s.%s", schemaName, tableName);
            return jdbcTemplate.queryForObject(sql, Long.class);
        } catch (Exception e) {
            log.error("Failed to get row count for table: {}.{}", schemaName, tableName, e);
            throw new RuntimeException("Failed to get table row count", e);
        }
    }
}

// ============================================
// File: app/src/main/java/com/fsdi/redshift/controller/RedshiftController.java
// ============================================

package com.fsdi.redshift.controller;

import com.fsdi.redshift.service.RedshiftService;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

@Slf4j
@RestController
@RequestMapping("/api/v1")
public class RedshiftController {

    private final RedshiftService redshiftService;

    public RedshiftController(RedshiftService redshiftService) {
        this.redshiftService = redshiftService;
    }

    @GetMapping("/health")
    public ResponseEntity<Map<String, Object>> health() {
        Map<String, Object> response = new HashMap<>();
        response.put("status", "UP");
        response.put("service", "redshift-api");
        response.put("timestamp", System.currentTimeMillis());
        
        boolean connected = redshiftService.testConnection();
        response.put("redshift_connected", connected);
        
        if (connected) {
            return ResponseEntity.ok(response);
        } else {
            response.put("status", "DOWN");
            return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(response);
        }
    }

    @GetMapping("/test-connection")
    public ResponseEntity<Map<String, Object>> testConnection() {
        Map<String, Object> response = new HashMap<>();
        try {
            boolean connected = redshiftService.testConnection();
            response.put("connected", connected);
            
            if (connected) {
                response.put("database", redshiftService.getCurrentDatabase());
                response.put("version", redshiftService.getDatabaseVersion());
                return ResponseEntity.ok(response);
            } else {
                response.put("error", "Failed to connect to Redshift");
                return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body(response);
            }
        } catch (Exception e) {
            log.error("Error testing connection", e);
            response.put("error", e.getMessage());
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body(response);
        }
    }

    @GetMapping("/database/info")
    public ResponseEntity<Map<String, Object>> getDatabaseInfo() {
        Map<String, Object> response = new HashMap<>();
        try {
            response.put("database", redshiftService.getCurrentDatabase());
            response.put("version", redshiftService.getDatabaseVersion());
            return ResponseEntity.ok(response);
        } catch (Exception e) {
            log.error("Error getting database info", e);
            response.put("error", e.getMessage());
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body(response);
        }
    }

    @GetMapping("/schemas")
    public ResponseEntity<List<Map<String, Object>>> listSchemas() {
        try {
            return ResponseEntity.ok(redshiftService.listSchemas());
        } catch (Exception e) {
            log.error("Error listing schemas", e);
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).build();
        }
    }

    @GetMapping("/schemas/{schemaName}/tables")
    public ResponseEntity<List<Map<String, Object>>> listTables(@PathVariable String schemaName) {
        try {
            return ResponseEntity.ok(redshiftService.listTables(schemaName));
        } catch (Exception e) {
            log.error("Error listing tables", e);
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).build();
        }
    }

    @GetMapping("/schemas/{schemaName}/tables/{tableName}/count")
    public ResponseEntity<Map<String, Object>> getTableRowCount(
            @PathVariable String schemaName,
            @PathVariable String tableName) {
        Map<String, Object> response = new HashMap<>();
        try {
            Long count = redshiftService.getTableRowCount(schemaName, tableName);
            response.put("schema", schemaName);
            response.put("table", tableName);
            response.put("row_count", count);
            return ResponseEntity.ok(response);
        } catch (Exception e) {
            log.error("Error getting row count", e);
            response.put("error", e.getMessage());
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR).body(response);
        }
    }

    @PostMapping("/query")
    public ResponseEntity<?> executeQuery(@RequestBody Map<String, String> request) {
        try {
            String query = request.get("query");
            if (query == null || query.trim().isEmpty()) {
                return ResponseEntity.badRequest().body(Map.of("error", "Query cannot be empty"));
            }
            
            if (!query.trim().toUpperCase().startsWith("SELECT")) {
                return ResponseEntity.badRequest().body(Map.of("error", "Only SELECT queries allowed"));
            }
            
            List<Map<String, Object>> results = redshiftService.executeQuery(query);
            return ResponseEntity.ok(Map.of(
                    "query", query,
                    "row_count", results.size(),
                    "results", results
            ));
        } catch (Exception e) {
            log.error("Error executing query", e);
            return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                    .body(Map.of("error", e.getMessage()));
        }
    }
}
