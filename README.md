# DEPLOYING CLICKHOUSE-SINK-CONNECTOR

## Step 1: Making Changes in the Dockerfile

1. Add unzip in the list of installations.

2. Add the following line with other version controls: 
```Dockerfile
ARG CLICKHOUSE_CONNECTOR_VERSION=1.3.3
```

3. Add the following line while installing other dependencies, to install clickhouse-sink-connector v1.3.3: 
```Dockerfile
curl -L "https://repo1.maven.org/maven2/com/clickhouse/kafka/clickhouse-kafka-connect/${CLICKHOUSE_CONNECTOR_VERSION}/clickhouse-kafka-connect-${CLICKHOUSE_CONNECTOR_VERSION}.jar" \ 

-o ${KAFKA_HOME}/plugins/clickhouse-kafka-connect-${CLICKHOUSE_CONNECTOR_VERSION}.jar && \
```

This will pull the clickhouse-sink-connect v1.3.3 JAR file from Maven, and installs it inside the Kafka Connect container. It in /opt/kafka/plugins/clickhouse-sink-connect-1.3.3.jar

4. The final Dockerfile will look like the following:

```Dockerfile
# Use Red Hat Enterprise Linux minimal as the base image
FROM registry.access.redhat.com/ubi8/ubi-minimal:latest

#Set Kafka Connect environment variables
ENV CONNECT_KEY_CONVERTER="org.apache.kafka.connect.json.JsonConverter" \
    CONNECT_VALUE_CONVERTER="org.apache.kafka.connect.json.JsonConverter" \
    CONNECT_KEY_CONVERTER_SCHEMAS_ENABLE="false" \
    CONNECT_VALUE_CONVERTER_SCHEMAS_ENABLE="false"\
    CONNECT_CONFIG_STORAGE_REPLICATION_FACTOR="-1"\
    CONNECT_OFFSET_STORAGE_REPLICATION_FACTOR="-1"\
    CONNECT_STATUS_STORAGE_REPLICATION_FACTOR="-1"\
    KAFKA_CONNECT_PLUGINS_DIR="/opt/kafka/plugins"

#Version arguments
ARG JOLOKIA_VERSION="1.6.2"
ARG JOLOKIA_VERSION=${JOLOKIA_VERSION}
ARG JOLOKIA_SOURCE_JAR=jolokia-jvm-${JOLOKIA_VERSION}-agent.jar
ARG JOLOKIA_TARGET_JAR=jolokia-jvm-agent.jar
ARG KAFKA_VERSION=3.4.1
ARG SCALA_VERSION=2.13
ARG DEBEZIUM_VERSION=2.7.4.Final
ARG CLICKHOUSE_CONNECTOR_VERSION=1.3.3

#Kafka Paths
ENV KAFKA_HOME=/opt/kafka
ENV PATH=$PATH:$KAFKA_HOME/bin

# Install dependencies
RUN microdnf update -y && \
    microdnf install -y java-11-openjdk-headless tar curl gzip gettext shadow-utils jq && \
    # Adding appuser \
    groupadd -r appuser && useradd -r -g appuser -d /home/appuser -s /bin/bash appuser && \
    mkdir /home/appuser && mkdir /home/appuser/jolokia && chown -R appuser:appuser /home/appuser && \
    # Kafka binaries \
    curl -L "https://archive.apache.org/dist/kafka/${KAFKA_VERSION}/kafka_${SCALA_VERSION}-${KAFKA_VERSION}.tgz" | tar -xz -C /opt && \
    mv /opt/kafka_${SCALA_VERSION}-${KAFKA_VERSION} ${KAFKA_HOME} && \
    # Remove .sh from all binaries (compatibility with confluent version) \
    for file in /opt/kafka/bin/*.sh; do \
    if [ "$(basename "$file")" != "kafka-run-class.sh" ]; then \
        mv "$file" "${file%.sh}"; \
    fi; \
    done && \
    mkdir -p /opt/kafka/config /opt/kafka/plugins && \
    # Debezium \
    curl -L "https://repo1.maven.org/maven2/io/debezium/debezium-connector-postgres/${DEBEZIUM_VERSION}/debezium-connector-postgres-${DEBEZIUM_VERSION}-plugin.tar.gz" | tar -xz -C /opt/kafka/plugins/ && \
    #Replace Debezium Vulnerable jars
    curl -Lo ${KAFKA_HOME}/plugins/debezium-connector-postgres/postgresql-42.7.2.jar https://repo1.maven.org/maven2/org/postgresql/postgresql/42.7.2/postgresql-42.7.2.jar && \
    curl -Lo ${KAFKA_HOME}/plugins/debezium-connector-postgres/protobuf-java-3.21.12.jar https://repo1.maven.org/maven2/com/google/protobuf/protobuf-java/3.21.12/protobuf-java-3.21.12.jar && \
    rm -f ${KAFKA_HOME}/plugins/debezium-connector-postgres/postgresql-42.5.1.jar ${KAFKA_HOME}/plugins/debezium-connector-postgres/protobuf-java-3.19.6.jar && \

    #Replace vulnerable kafka jars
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

    # Jolokia \
    curl -L -o /home/appuser/jolokia/jolokia-jvm-agent.jar "https://repo1.maven.org/maven2/org/jolokia/jolokia-jvm/${JOLOKIA_VERSION}/jolokia-jvm-${JOLOKIA_VERSION}-agent.jar" && \
    \
    # ClickHouse Sink Connector v1.3.3 \
    curl -L "https://repo1.maven.org/maven2/com/clickhouse/kafka/clickhouse-kafka-connect/${CLICKHOUSE_CONNECTOR_VERSION}/clickhouse-kafka-connect-${CLICKHOUSE_CONNECTOR_VERSION}.jar" \
        -o ${KAFKA_HOME}/plugins/clickhouse-kafka-connect-${CLICKHOUSE_CONNECTOR_VERSION}.jar && \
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


# Expose Kafka Connect REST API port
EXPOSE 8083
EXPOSE 8778
# JMX
EXPOSE 9101
EXPOSE 9082

# config to be run present in /tmp dir
ENTRYPOINT envsubst < /opt/kafka/config/connect-distributed.properties.template > /tmp/connect-distributed.properties && \ 
           exec /opt/kafka/bin/connect-distributed /tmp/connect-distributed.properties

## Start Kafka Connect
#CMD ["/opt/kafka/bin/connect-distributed.sh", "/opt/kafka/config/connect-distributed.properties"]
```

## Step 2: Create docker-compose.yaml

Create a yaml file defining all the services to be started. It includes the following services: 
- zookeeper
- kafka
- kafka-connect
- clickhouse-server

```Dockerfile
version: '3.8'

services:

  zookeeper:
    image: confluentinc/cp-zookeeper:7.4.0
    container_name: zookeeper
    environment:
      ZOOKEEPER_CLIENT_PORT: 2181
      ZOOKEEPER_TICK_TIME: 2000
    ports:
      - "2181:2181"
    restart: unless-stopped

  kafka:
    image: confluentinc/cp-kafka:7.4.0
    container_name: kafka
    depends_on:
      - zookeeper
    environment:
      KAFKA_BROKER_ID: "1"
      KAFKA_ZOOKEEPER_CONNECT: "zookeeper:2181"
      KAFKA_ADVERTISED_LISTENERS: "PLAINTEXT://kafka:9092"
      KAFKA_OFFSETS_TOPIC_REPLICATION_FACTOR: "1"
    ports:
      - "9092:9092"
    restart: unless-stopped
    volumes:
      - kafka-data:/var/lib/kafka/data

  clickhouse-server:
    image: clickhouse/clickhouse-server:23
    container_name: clickhouse-server
    ports:
      - "8123:8123"  
      - "9000:9000" 
    volumes:
      - clickhouse-data:/var/lib/clickhouse
    restart: unless-stopped

  kafka-connect:
    build: .
    container_name: kafka-connect
    depends_on:
      - kafka
      - clickhouse-server
    environment:
      CONNECT_BOOTSTRAP_SERVERS: "kafka:9092"
      CONNECT_GROUP_ID: "connect-cluster"
      CONNECT_LISTENERS: "http://0.0.0.0:8083"
      CONNECT_REST_PORT: "8083"
      CONNECT_REST_ADVERTISED_HOST_NAME: "kafka-connect"
      CONNECT_KEY_CONVERTER: "org.apache.kafka.connect.json.JsonConverter"
      CONNECT_VALUE_CONVERTER: "org.apache.kafka.connect.json.JsonConverter"
      CONNECT_INTERNAL_KEY_CONVERTER: "org.apache.kafka.connect.json.JsonConverter"
      CONNECT_INTERNAL_VALUE_CONVERTER: "org.apache.kafka.connect.json.JsonConverter"
      CONNECT_KEY_CONVERTER_SCHEMAS_ENABLE: "false"
      CONNECT_VALUE_CONVERTER_SCHEMAS_ENABLE: "false"
      CONNECT_CONFIG_STORAGE_TOPIC: "connect-configs"
      CONNECT_OFFSET_STORAGE_TOPIC: "connect-offsets"
      CONNECT_STATUS_STORAGE_TOPIC: "connect-status"
      CONNECT_CONFIG_STORAGE_REPLICATION_FACTOR: "1"
      CONNECT_OFFSET_STORAGE_REPLICATION_FACTOR: "1"
      CONNECT_STATUS_STORAGE_REPLICATION_FACTOR: "1"
      KAFKA_CONNECT_PLUGINS_DIR: "/opt/kafka/plugins"
     
      CLICKHOUSE_HOSTNAME: "clickhouse-server"
      CLICKHOUSE_PORT: "8123"
    ports:
      - "8083:8083"
      - "8778:8778"
      - "9101:9101"
      - "9082:9082"
    volumes:
      - ./config:/opt/kafka/config
    restart: unless-stopped

volumes:
  kafka-data:
  clickhouse-data:
```
This will start a network named `kafka_prac_default`, because the project folder is named kafka_prac.


## Step 3: Build the image

Build this image using the following command from the project root folder:
```bash
docker build -t kafka-connect .
```
This will download the base image, install dependencies, download Kafka, Debezium and Clickhouse sink connectors and set permissions.


-t will give the image a name, ie, kafka-connect

. is the build context. It tells docker to search for the Dockerfile and the docker-compose.yaml in the current directory.

## Step 4: Run the services in detached mode

Run the services using the following command:
```bash
docker compose up -d
```

This will start 4 services: 
- zookeeper
- kafka
- kafka-connect
- clickhouse-server 

## Step 5: Check if the services are running:

```bash
docker ps
```

![alt text](docker_ps.png)

The 4 services should be running.

## Step 6: Create clickhouse-sink-connector.json

Create a JSON file containing the configurations for the sink connector.
It will have some important fields like:
- name: Name of the sink connector.
- connector.class: Specifies the Java class for the connector. This tells Kafka Connect to load the ClickHouse Sink Connector.
- topics.max: Sets the maximum number of tasks this connector can run. A task is a parallel processing unit. Here, it's set to 1, meaning it will run in a single thread.
- topics: Specifies the Kafka topic from which the connector will consume messages. It will listen for new messages on the topic named `fund_transfer_txns`.
- hostname: The hostname of the ClickHouse server. This points to a service named `clickhouse-server` within the Docker network.
- port: The port number for the ClickHouse server's HTTP/HTTPS interface. The default ClickHouse port is 8123.
- "clickhouse.server.url": The full URL to connect to the ClickHouse server. It combines the hostname and port.
- "ssl": Disables SSL/TLS encryption for the connection to ClickHouse.
- "database": The name of the database in ClickHouse where the connector will write the data. The data is stored in `default` database.
- "clickhouse.table": The name of the table in the ClickHouse database where the data from Kafka will be inserted. Here, it is `fund_transfer_data`.
- "topic2TableMap": This is an explicit mapping that pairs the Kafka topic fund_transfer_txns with the ClickHouse table fund_transfer_data.
- "username": The username to authenticate with the ClickHouse server. Here, it is `default`.
- "password": The password for the specified username. Here, it's empty.
- "value.converter": It specifies the converter class for the message values and tells the connector to expect message values in JSON format.

> NOTE: If clickhouse.topic2table.map isnot specified, the connector will try to use the topic name as the table name.


```dockerfile
{
  "name": "fund-transfer-sink",
  "config": {
    "connector.class": "com.clickhouse.kafka.connect.ClickHouseSinkConnector",
    "tasks.max": "1",
    "topics": "fund_transfer_txns",

    "hostname": "clickhouse-server",
    "port": "8123",
    "clickhouse.server.url": "http://clickhouse-server:8123",
    "ssl": "false",
    "jdbcConnectionProperties": "",
    "database": "default",
    "clickhouse.table": "fund_transfer_data",
    "topic2TableMap": "fund_transfer_txns=fund_transfer_data",
    "username": "default",
    "password": "",

    "value.converter": "org.apache.kafka.connect.json.JsonConverter",
    "value.converter.schemas.enable": "false",
    "exactlyOnce": "false",

    "errors.tolerance": "all",
    "errors.deadletterqueue.topic.name": "dlq-fund-transfer",
    "errors.deadletterqueue.topic.replication.factor": "1",
    "errors.deadletterqueue.context.headers.enable": "true",
    "errors.log.enable": "true",
    "errors.log.include.messages": "true"
  }
}
```

## Step 7: Check the Kafka Topic:

To check whether the kafka topic exists, first get inside the docker terminal:

```bash
docker exec -it kafka bash
```

This will take the user to the terminal of kafka service.

Then, use this command to check if the topic exists:
```bash
kafka-topics --list --bootstrap-server kafka:9092
```
Assuming the topic, `fund_transfer_data` has been created already and has data in the form of JSON rows. 

![alt text](image-1.png)

A sample row from the table:

```JSON
{
  "transactionId": "30571a13-1b9d-46ea-948f-02437c1a3960" , 
  "timestamp": "2025-07-20T18:38:47Z" , 
  "custID": "CUST7804" , 
  "mobileNumber": "7762460096" , 
  "remAccNumber": "816478890648" , 
  "benAccNumber": "000180007430" , 
  "benIfsc": "DYQH0916777" , 
  "amount": 6932.0 , 
  "transferType": "NEFT" , 
  "status": "FAILURE" , 
  "txnType": "FundTransfer-RTGS" , 
  "txnCategory": "Financial" , 
  "traceId": "0565b764-97f5-4453-8def-02c849f34930"
}
```

## Step 8: Create Clickhouse Table

Get inside the docker terminal:
```bash
docker exec -it clickhouse-server clickhouse-client -m
```

Create a MergeTree engine table in clickhouse:
```sql
create or replace table fund_transfer_data (
  transactionId String,
  timestamp String,
  custID String,
  mobileNumber String,
  remAccNumber String,
  benAccNumber String,
  benIfsc String,
  amount Float64,
  transferType LowCardinality(String),
  status LowCardinality(String),
  txnType LowCardinality(String),
  txnCategory LowCardinality(String),
  traceId String
)
Engine = MergeTree
PRIMARY KEY(timestamp, txnType);
```

## Step 9: Post the connector

The following command sends a POST request to the Kafka Connect REST API to create a new connector instance:

```bash
curl -X POST -H "Content-Type: application/json" --data @clickhouse-sink-connector.json http://localhost:8083/connectors | jq
```

## Step 10: Check Status of the the connector

Check the status of the sink connector added, using the following command:
```bash
curl -s http://localhost:8083/connectors/fund-transfer-sink/status | jq
```

![alt text](image-2.png)

State for both connector and tasks is `RUNNING`, meaning the connector is running successfully and performing its task of ingesting data into the Clickhouse table successfully.

## Step 11: Check if the plugin is available

The clickhouse-sink-connector plugin will be available now. This can be checked by using the following command:

```bash
curl -s http://localhost:8083/connector-plugins | jq
```

This will output a list of all the available plugins, including clickhouse sink connector.

![alt text](image.png)

## Step 12: Check if the CH table has ingested the data successfully

From the terminal of clickhouse-server service, check if the fund_transfer_data table has ingested the data from the topic fund_transfer_txns.

![alt text](image-3.png)

Prior to sending the POST request containing configuration of clickhouse-sink-connector, the above query would return 0 rows,suggesting the table is empty. Now, there are 304 rows, suggesting that the ingestion task has worked successfully!!!