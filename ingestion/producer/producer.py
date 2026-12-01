import polars as pl
import json
import argparse
import time
import os
import logging

from datetime import datetime, timezone
from confluent_kafka import Producer
from dotenv import load_dotenv

logger = logging.getLogger(__name__)
SUBSET = "FD001"

def load_dataset(path):
    df = pl.read_csv(path ,separator = ' ', has_header=False)
    df = df.select(df.columns[:26])
    names = (
        ["unit_number", "cycle"] 
        + [f"op{i}" for i in range(1, 4)] 
        + [f"s{i}" for i in range(1, 22)]
    )

    df.columns= names
    df = df.sort(["cycle", "unit_number"])
    return df

def row_to_event ( row ):
    event = {
    "machine_id": f"{SUBSET}-{row['unit_number']:04d}",
    "subset": SUBSET,
    "cycle": row['cycle'] ,
    "event_time":datetime.now(timezone.utc).isoformat() ,
    "settings":{f"op{i}": row[f"op{i}"] for i in range(1, 4)},
    "sensors": {f"s{i}": row[f"s{i}"] for i in range(1, 22)} }
    return( event )

def delivery_report(err, msg):
    if err is not None:
        logger.error(f"{msg.key()}- has failed- {err}")

def main():

    logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
    load_dotenv()
    topic = os.getenv("KAFKA_TOPIC", "sensor-readings")
    bootstrap_servers = os.getenv("KAFKA_BOOTSTRAP_SERVERS","localhost:19092")
    data_path = os.getenv("DATA_PATH", "data/cmapss/train_FD001.txt")
    rate = float(os.getenv("RATE","2.0"))

    logger.info(f"Sending to topic: {topic}")
    parser = argparse.ArgumentParser()
    parser.add_argument("--rate", type=float, default=rate, help="mps")
    parser.add_argument("--loop", action="store_true", help="...")
    args = parser.parse_args()
    producer = Producer({"bootstrap.servers": bootstrap_servers, "message.timeout.ms": 5000})
    df= load_dataset(data_path)
    sent = 0
    try:
        while True:
            for row in df.iter_rows(named=True):
                event = row_to_event(row)
                producer.produce(topic, key=event["machine_id"], value=json.dumps(event),callback=delivery_report)
                producer.poll(0)

                sent += 1
                if sent % 1000 == 0:
                    logger.info(f"Sent : {sent}")
                time.sleep(1 / args.rate)

            if not args.loop:
                break

    except KeyboardInterrupt:
        pass

    finally:
        producer.flush()
        logger.info(f"Sent : {sent}")
if __name__ == "__main__":
    main()