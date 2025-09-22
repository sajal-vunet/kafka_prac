# Use Red Hat Enterprise Linux minimal as the base image
FROM registry.access.redhat.com/ubi8/ubi-minimal:latest

# Set Kafka Connect environment variables
ENV CONNECT_KEY_CONVERTER="org.apache.kafka.connect.json.JsonConverter" \
    CONNECT_VALUE_CONVERTER="org.apache.kafka.connect.json.JsonConverter" \
    CONNECT_KEY_CONVERTER_SCHEMAS_ENABLE="false" \
    CONNECT_VALUE_CONVERTER_SCHEMAS_ENABLE="false" \
    CONNECT_CONFIG_STORAGE_REPLICATION_FACTOR="-1" \
    CONNECT_OFFSET_STORAGE_REPLICATION_FACTOR="-1" \
    CONNECT_STATUS_STORAGE_REPLICATION_FACTOR="-1" \
    KAFKA_CONNECT_PLUGINS_DIR="/opt/kafka/plugins"

# Version arguments
ARG JOLOKIA_VERSION="1.6.2"
ARG JOLOKIA_SOURCE_JAR=jolokia-jvm-${JOLOKIA_VERSION}-agent.jar
ARG JOLOKIA_TARGET_JAR=jolokia-jvm-agent.jar
ARG KAFKA_VERSION=3.4.1
ARG SCALA_VERSION=2.13
ARG DEBEZIUM_VERSION=2.7.4.Final

# Kafka paths
ENV KAFKA_HOME=/opt/kafka
ENV PATH=$PATH:$KAFKA_HOME/bin

# Install dependencies and set up directories
RUN microdnf update -y && \
    microdnf install -y java-11-openjdk-headless tar curl gzip gettext shadow-utils jq unzip && \
    \
    # Add appuser \
    groupadd -r appuser && useradd -r -g appuser -d /home/appuser -s /bin/bash appuser && \
    mkdir /home/appuser && mkdir /home/appuser/jolokia && chown -R appuser:appuser /home/appuser && \
    \
    # Kafka binaries \
    curl -L "https://archive.apache.org/dist/kafka/${KAFKA_VERSION}/kafka_${SCALA_VERSION}-${KAFKA_VERSION}.tgz" | tar -xz -C /opt && \
    mv /opt/kafka_${SCALA_VERSION}-${KAFKA_VERSION} ${KAFKA_HOME} && \
    \
    # Remove .sh from all binaries except kafka-run-class.sh \
    for file in /opt/kafka/bin/*.sh; do \
    if [ "$(basename "$file")" != "kafka-run-class.sh" ]; then \
        mv "$file" "${file%.sh}"; \
    fi; \
    done && \
    \
    mkdir -p /opt/kafka/config /opt/kafka/plugins && \
    \
    # Debezium plugin \
    curl -L "https://repo1.maven.org/maven2/io/debezium/debezium-connector-postgres/${DEBEZIUM_VERSION}/debezium-connector-postgres-${DEBEZIUM_VERSION}-plugin.tar.gz" | tar -xz -C /opt/kafka/plugins/ && \
    \
    # Replace Debezium vulnerable jars \
    curl -Lo ${KAFKA_HOME}/plugins/debezium-connector-postgres/postgresql-42.7.2.jar https://repo1.maven.org/maven2/org/postgresql/postgresql/42.7.2/postgresql-42.7.2.jar && \
    curl -Lo ${KAFKA_HOME}/plugins/debezium-connector-postgres/protobuf-java-3.21.12.jar https://repo1.maven.org/maven2/com/google/protobuf/protobuf-java/3.21.12/protobuf-java-3.21.12.jar && \
    rm -f ${KAFKA_HOME}/plugins/debezium-connector-postgres/postgresql-42.5.1.jar ${KAFKA_HOME}/plugins/debezium-connector-postgres/protobuf-java-3.19.6.jar && \
    \
    # Replace vulnerable Kafka jars \
    curl -Lo ${KAFKA_HOME}/libs/jackson-core-2.15.0.jar https://repo1.maven.org/maven2/com/fasterxml/jackson/core/jackson-core/2.15.0/jackson-core-2.15.0.jar && \
    curl -Lo ${KAFKA_HOME}/libs/zookeeper-3.8.4.jar https://repo1.maven.org/maven2/org/apache/zookeeper/zookeeper/3.8.4/zookeeper-3.8.4.jar && \
    curl -Lo ${KAFKA_HOME}/libs/zookeeper-jute-3.8.4.jar https://repo1.maven.org/maven2/org/apache/zookeeper/zookeeper-jute/3.8.4/zookeeper-jute-3.8.4.jar && \
    curl -Lo ${KAFKA_HOME}/libs/jose4j-0.9.3.jar https://repo1.maven.org/maven2/org/bitbucket/b_c/jose4j/0.9.3/jose4j-0.9.3.jar && \
    curl -Lo ${KAFKA_HOME}/libs/jetty-server-9.4.57.v20241219.jar https://repo1.maven.org/maven2/org/eclipse/jetty/jetty-server/9.4.57.v20241219/jetty-server-9.4.57.v20241219.jar && \
    curl -Lo ${KAFKA_HOME}/libs/scala-library-2.13.9.jar https://repo1.maven.org/maven2/org/scala-lang/scala-library/2.13.9/scala-library-2.13.9.jar && \
    curl -Lo ${KAFKA_HOME}/libs/snappy-java-1.1.10.4.jar https://repo1.maven.org/maven2/org/xerial/snappy/snappy-java/1.1.10.4/snappy-java-1.1.10.4.jar && \
    rm -f ${KAFKA_HOME}/libs/jackson-core-2.13.4.jar \
          ${KAFKA_HOME}/libs/zookeeper-3.6.3.jar \
          ${KAFKA_HOME}/libs/zookeeper-jute-3.6.3.jar \
          ${KAFKA_HOME}/libs/jose4j-0.7.9.jar \
          ${KAFKA_HOME}/libs/jetty-server-9.4.48.v20220622.jar \
          ${KAFKA_HOME}/libs/scala-library-2.13.8.jar \
          ${KAFKA_HOME}/libs/snappy-java-1.1.8.4.jar && \
    \
    # Jolokia \
    curl -L -o /home/appuser/jolokia/jolokia-jvm-agent.jar "https://repo1.maven.org/maven2/org/jolokia/jolokia-jvm/${JOLOKIA_VERSION}/jolokia-jvm-${JOLOKIA_VERSION}-agent.jar" && \
    \
    # ClickHouse Kafka Connector \
    curl -L -o /tmp/clickhouse-kafka-connect.zip "https://github.com/ClickHouse/clickhouse-kafka-connect/releases/download/v1.3.3/clickhouse-kafka-connect-v1.3.3.zip" && \
    mkdir -p ${KAFKA_HOME}/plugins/clickhouse && \
    unzip /tmp/clickhouse-kafka-connect.zip -d ${KAFKA_HOME}/plugins/clickhouse && \
    rm -f /tmp/clickhouse-kafka-connect.zip && \
    \
    # Directory permissions \
    mkdir -p ${KAFKA_HOME}/logs && \
    chown -R 1000:1000 ${KAFKA_HOME} && \
    chmod -R 755 ${KAFKA_HOME} && \
    chmod +x ${KAFKA_HOME}/bin/connect-distributed && \
    microdnf clean all

# Copy Kafka Connect properties file and modified log4j file
COPY connect-distributed.properties.template connect-log4j.properties /opt/kafka/config/

# Switch to non-root user
USER appuser
WORKDIR /home/appuser

# Expose Kafka Connect REST API and monitoring ports
EXPOSE 8083
EXPOSE 8778
EXPOSE 9101
EXPOSE 9082

# Entry point to run Kafka Connect with environment variable substitution
ENTRYPOINT envsubst < /opt/kafka/config/connect-distributed.properties.template > /tmp/connect-distributed.properties && \
           exec /opt/kafka/bin/connect-distributed /tmp/connect-distributed.properties
